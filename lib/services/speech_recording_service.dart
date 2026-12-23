import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_to_text.dart';
import 'mic_level_monitor.dart';
import 'whisper_asr_client.dart';
import '../utils/text_dedupe.dart';
import '../utils/stt_term_correction.dart';
import '../utils/stt_transcript_sanitize.dart';

/// 本機 Whisper 伺服器的錄音場次（音訊已串流上去）
class AsrSession {
  final String baseUrl;
  final String sessionId;

  const AsrSession({required this.baseUrl, required this.sessionId});
}

/// 語音辨識服務：優先使用本機 Whisper（準確、不會中途卡住），
/// 伺服器沒開或載入失敗時退回 Chrome Web 語音辨識。
///
/// Web Speech API 限制：
/// - 每段辨識會自動結束，需自動重啟
/// - partialResults 的 finalResult 在 web 插件中恆為 false
/// - listenFor / pauseFor 在 web 上無效
class SpeechRecordingService {
  final SpeechToText _speechToText = SpeechToText();
  bool _isRecording = false;
  bool _isManuallyStopped = false;
  bool _isRestarting = false;
  int _activeListenSession = 0;
  String _currentTempText = '';
  String? _lastCommittedText;
  String? _lastRawChromeResult;
  Timer? _watchdog;
  Timer? _pauseCommitTimer;
  DateTime _lastResultAt = DateTime.now();
  DateTime _lastWordsAt = DateTime.fromMillisecondsSinceEpoch(0);

  /// 目前這個 Chrome 片語裡，已經提交（消化）掉的原始文字
  String _phraseCommitted = '';

  /// 停頓定稿後，下一句即使以已提交句子開頭，也不再剝掉那個前綴。
  bool _chromeUtteranceClosed = false;

  /// 最近提交成「獨立一行」的文字（由舊到新），用來偵測「碎片 → 整句重述」
  final List<({String text, DateTime at})> _recentLines = [];

  static const Duration _webRestartDelay = Duration(milliseconds: 200);
  static const Duration _webWatchdogInterval = Duration(seconds: 2);
  static const Duration _webSilenceTimeout = Duration(seconds: 10);
  static const Duration _webPauseCommitDelay = Duration(milliseconds: 2400);

  /// 斷尾合併條件：上一段至少這麼長、且在這段時間內剛提交
  static const int _minContinuationPreviousLength = 16;
  static const Duration _continuationWindow = Duration(milliseconds: 2000);

  /// 「字面很像但前綴不同」的改寫，只在剛提交這麼久之內才合併
  static const Duration _rewriteWindow = Duration(seconds: 8);
  DateTime _lastCommittedAt = DateTime.fromMillisecondsSinceEpoch(0);

  /// 軟上限：超過後優先在句讀處切段；硬上限才強制切，避免字中間斷開丟字
  int get _softCommitThreshold => kIsWeb ? 48 : 56;
  int get _hardCommitThreshold => kIsWeb ? 72 : 80;

  static final RegExp _phraseBoundary = RegExp(
    r'[，。；、！？!?]|首先|接著|然後|其次|第三|第四|最後|以及|所以|因此|但是|不過|接著是|首先是',
  );

  List<String> _terminology = const [];
  String? _courseName;
  String _localeId = 'zh-TW';

  final Function(String tempText) onTextUpdated;
  /// [dropBefore]：與 [replaceLast] 併用，先刪掉最後一行之前的 N 行（碎片折疊成整句）
  final Function(
    String content,
    String fullContext, {
    bool replaceLast,
    int dropBefore,
    double? audioStart,
    double? audioEnd,
    String? sessionId,
    String? source,
    String? eventId,
    int? eventRevision,
    bool isFinal,
  })
  onSegmentCommitted;
  final Function(bool isRecording) onStatusChanged;

  /// 提供本機 Whisper 辨識用的音訊場次（會開麥克風串流到伺服器）。
  /// 回傳 null 代表不可用，會自動退回 Chrome 內建辨識。
  final Future<AsrSession?> Function()? asrSessionProvider;

  /// 給使用者看的提示（例如「使用 Whisper」或退回 Chrome 的原因）
  final void Function(String message)? onNotice;
  final ValueNotifier<String> sttStatus = ValueNotifier('idle');

  /// 除錯事件（kind: result / status / restart / drop / commit …）
  final void Function(String kind, String detail)? onTrace;
  void _trace(String kind, [String detail = '']) => onTrace?.call(kind, detail);

  void _setSttStatus(String status) {
    if (sttStatus.value != status) sttStatus.value = status;
  }

  SpeechRecordingService({
    required this.onTextUpdated,
    required this.onSegmentCommitted,
    required this.onStatusChanged,
    this.onTrace,
    this.asrSessionProvider,
    this.onNotice,
    List<String> terminology = const [],
    String? courseName,
    String localeId = 'zh-TW',
  }) : _terminology = terminology,
       _courseName = courseName,
       _localeId = localeId;

  /// 更新 STT 語系與專有名詞（切換課程時呼叫）
  void updateSpeechHints({
    List<String>? terminology,
    String? courseName,
    String? localeId,
  }) {
    if (terminology != null) _terminology = terminology;
    if (courseName != null) _courseName = courseName;
    if (localeId != null) _localeId = localeId;
  }

  bool get isRecording => _isRecording;
  String get currentTempText => _currentTempText;

  void toggleRecording() {
    if (_stoppingWhisper) return; // 收尾辨識中，先等它完成
    if (!_isRecording) {
      _startListening();
    } else {
      _stopListening();
    }
  }

  // ───────── 本機 Whisper 模式 ─────────

  bool _whisperMode = false;
  bool _stoppingWhisper = false;
  bool _polling = false;
  WhisperAsrClient? _asr;

  /// 本機聽寫場次。這是 App 自己的場次編號，不是 Chrome 提供的辨識事件編號。
  String? _chromeSessionId;
  int _chromeListenRound = 0;
  int _chromePhraseSeq = 0;
  String? _chromePhraseEventId;
  int _chromePhraseRound = -1;
  Timer? _asrTimer;
  int _asrNext = 0;
  int _asrFailures = 0;

  bool get usingWhisper => _whisperMode;

  Future<bool> _tryStartWhisper() async {
    final provider = asrSessionProvider;
    if (provider == null || !kIsWeb) return false;
    final session = await provider();
    if (session == null) return false;
    final client = WhisperAsrClient(
      baseUrl: session.baseUrl,
      sessionId: session.sessionId,
    );
    final error = await client.start(
      course: _courseName ?? '',
      terms: _terminology,
    );
    if (error != null) {
      _trace('whisper-unavailable', error);
      onNotice?.call('$error，這次改用 Chrome 內建辨識');
      return false;
    }

    _asr = client;
    _asrNext = 0;
    _asrFailures = 0;
    _whisperMode = true;
    _stoppingWhisper = false;
    _isRecording = true;
    _isManuallyStopped = false;
    _currentTempText = '';
    _lastCommittedText = null;
    onStatusChanged(_isRecording);
    onTextUpdated(_currentTempText);
    _setSttStatus('listening');
    _trace('engine', 'whisper');
    onNotice?.call('使用本機 Whisper 辨識（文字會比 Chrome 慢約 1～2 秒，但不漏字）');
    _asrTimer = Timer.periodic(
      const Duration(milliseconds: 600),
      (_) => unawaited(_pollWhisper()),
    );
    return true;
  }

  Future<void> _pollWhisper() async {
    if (_polling || !_whisperMode || _stoppingWhisper) return;
    _polling = true;
    try {
      final r = await _asr?.poll(_asrNext);
      if (!_whisperMode || _stoppingWhisper) return;
      if (r == null) {
        _asrFailures++;
        if (_asrFailures == 10) {
          onNotice?.call('與 Whisper 伺服器失去連線，辨識暫停（請確認伺服器視窗還開著）');
          _setSttStatus('reconnecting');
        }
        return;
      }
      if (_asrFailures >= 10) _setSttStatus('listening');
      _asrFailures = 0;
      _applyWhisperResult(r);
    } finally {
      _polling = false;
    }
  }

  void _applyWhisperResult(AsrPollResult r) {
    for (final seg in r.segments) {
      _asrNext = seg.index + 1;
      _commitWhisperSegment(seg);
    }
    final partial = r.partial == null
        ? null
        : sanitizeSttTranscript(r.partial!, courseName: _courseName);
    if (partial != null && partial.isNotEmpty && partial != _currentTempText) {
      _currentTempText = partial;
      onTextUpdated(_currentTempText);
    } else if ((partial == null || partial.isEmpty) && r.segments.isNotEmpty) {
      _clearLiveText();
    }
  }

  void _commitWhisperSegment(AsrSegment seg) {
    final text = sanitizeSttTranscript(
      applySttTerminologyHints(
        seg.text,
        terminology: _terminology,
        courseName: _courseName,
      ),
      courseName: _courseName,
    );
    if (text.isEmpty) return;
    _trace('whisper-final', '${seg.start.toStringAsFixed(1)}-${seg.end.toStringAsFixed(1)} $text');
    _lastCommittedText = text;
    _lastCommittedAt = DateTime.now();
    final sessionId = _asr?.sessionId;
    onSegmentCommitted(
      text,
      text,
      audioStart: seg.start,
      audioEnd: seg.end,
      sessionId: sessionId,
      source: 'whisper',
      eventId: sessionId == null ? null : '$sessionId:${seg.index}',
      isFinal: true,
    );
    _clearLiveText();
  }

  /// 停止：先請伺服器把剩下的音訊辨識完，全部存進筆記後才真正結束
  Future<void> _stopWhisper() async {
    if (_stoppingWhisper) return;
    _stoppingWhisper = true;
    _asrTimer?.cancel();
    _asrTimer = null;
    _setSttStatus('finalizing');
    // 等進行中的輪詢結束，避免重複寫入
    for (var i = 0; i < 50 && _polling; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
    final r = await _asr?.flush(_asrNext);
    if (r != null) {
      _applyWhisperResult(r);
    } else {
      onNotice?.call('結尾辨識失敗，最後幾秒可能沒有收進筆記');
    }
    _clearLiveText();
    _whisperMode = false;
    _isRecording = false;
    _isManuallyStopped = true;
    _asr = null;
    onStatusChanged(_isRecording);
    _setSttStatus('idle');
    _stoppingWhisper = false;
  }

  bool _starting = false;

  Future<void> _startListening() async {
    if (_isRecording || _starting) return;
    _chromeSessionId ??= 'chrome-${DateTime.now().microsecondsSinceEpoch}';
    _starting = true;
    try {
      if (await _tryStartWhisper()) return;
    } finally {
      _starting = false;
    }
    if (asrSessionProvider != null) onNotice?.call('使用 Chrome 內建辨識');

    final available = await _speechToText.initialize(
      options: kIsWeb ? [SpeechConfigOption('web', 'aggregate', false)] : null,
      onError: (error) {
        debugPrint('STT 錯誤: $error');
        if (_isRecording && !_isManuallyStopped) {
          _flushSessionBeforeRestart();
          _scheduleRestart(force: true);
        }
      },
      onStatus: (status) {
        debugPrint('STT 狀態: $status');
        _trace('status', status);
        if (!_isRecording || _isManuallyStopped) return;

        if (status == 'listening') {
          _lastResultAt = DateTime.now();
          return;
        }

        if (status == 'done' ||
            status == 'notListening' ||
            status == 'doneNoResult') {
          // Web 每段結束時先存目前文字，再重啟下一段
          _flushSessionBeforeRestart();
          _scheduleRestart(force: true);
        }
      },
    );

    if (!available) return;

    _isRecording = true;
    _isManuallyStopped = false;
    _currentTempText = '';
    _lastCommittedText = null;
    _recentLines.clear();
    _phraseCommitted = '';
    _chromeUtteranceClosed = false;
    _lastRawChromeResult = null;
    _activeListenSession = 1;
    _lastResultAt = DateTime.now();
    onStatusChanged(_isRecording);
    onTextUpdated(_currentTempText);
    _setSttStatus('listening');
    _startWatchdog();
    _startStallDetector();
    await _executeListen();
  }

  Future<void> _executeListen() async {
    if (!_isRecording || _isManuallyStopped) return;
    if (_speechToText.isListening) return;

    final session = _activeListenSession;
    _chromeSessionId ??= 'chrome-${DateTime.now().microsecondsSinceEpoch}';
    _chromeListenRound++;
    _chromePhraseEventId = null;
    _lastCommittedText = null;
    _chromeUtteranceClosed = false;
    _lastRawChromeResult = null;

    await _speechToText.listen(
      localeId: _localeId.replaceAll('_', '-'),
      listenFor: kIsWeb ? null : const Duration(minutes: 30),
      pauseFor: kIsWeb ? null : const Duration(seconds: 5),
      listenOptions: SpeechListenOptions(
        listenMode: ListenMode.dictation,
        partialResults: true,
        cancelOnError: false,
      ),
      onResult: (result) => _onChromeResult(result, session),
    );
  }

  void _onChromeResult(SpeechRecognitionResult result, int session) {
    if (!_isRecording || session != _activeListenSession) return;

    final now = DateTime.now();
    final gap = now.difference(_lastWordsAt);
    _lastResultAt = now;
    final raw = result.recognizedWords.trim();
    if (raw.isEmpty) return;
    _lastWordsAt = now;
    _trace('result', raw);
    // 同一次聽寫裡，Chrome 會把同一段結果重送。文字沒變就不必再走提交。
    if (raw == _lastRawChromeResult) {
      _trace('drop-echo', raw);
      return;
    }
    _lastRawChromeResult = raw;

    var words = raw;
    var newPhrase = false;
    // 只剝除完全相同的已提交前綴。相似度不能當成同一片語仍在延伸的證據。
    // 停頓定稿後，前一句可能剛好是下一句的開頭，這時保留原文。
    final consumed = _phraseCommitted.trim();
    final exactTail = !_chromeUtteranceClosed &&
            consumed.isNotEmpty &&
            raw.startsWith(consumed)
        ? raw.substring(consumed.length).trim()
        : null;
    if (_chromeUtteranceClosed) {
      final committed = _lastCommittedText?.trim() ?? '';
      if (committed.isNotEmpty && raw == committed) {
        _trace('drop-echo', raw);
        return;
      }
      newPhrase = consumed.isNotEmpty;
      words = raw;
      _chromeUtteranceClosed = false;
    } else if (exactTail != null) {
      words = exactTail;
    } else {
      newPhrase = consumed.isNotEmpty;
      words = _stripLeadingCommittedEcho(raw);
    }
    if (words.isEmpty) {
      _trace('drop-echo', raw);
      return;
    }
    if (words != raw) _trace('strip', '$raw => $words');

    final previous = _currentTempText.trim();
    if (previous.isNotEmpty && !_isSameUtterance(previous, words, gap)) {
      _commitCurrentSegment(previous);
    }
    if (newPhrase) _phraseCommitted = '';

    _currentTempText = words;
    onTextUpdated(_currentTempText);
    _schedulePauseCommit();

    if (result.finalResult) {
      _commitCurrentSegment(words);
      return;
    }

    if (words.length >= _softCommitThreshold) {
      final splitAt = _findSoftSplitIndex(words);
      if (splitAt != null) {
        final head = words.substring(0, splitAt).trim();
        final rest = words.substring(splitAt).trim();
        if (head.isNotEmpty) {
          _commitCurrentSegment(head);
          _currentTempText = rest;
          onTextUpdated(_currentTempText);
          if (rest.isNotEmpty) _schedulePauseCommit();
        }
      } else if (words.length >= _hardCommitThreshold) {
        final keep = words.length > 4 ? 4 : 0;
        final head = words.substring(0, words.length - keep).trim();
        final rest = keep > 0 ? words.substring(words.length - keep) : '';
        if (head.isNotEmpty) {
          _commitCurrentSegment(head);
          _currentTempText = rest;
          onTextUpdated(_currentTempText);
          if (rest.isNotEmpty) _schedulePauseCommit();
        }
      }
    }
  }

  /// 在後半段找最適合切段的位置；找不到則回傳 null
  int? _findSoftSplitIndex(String text) {
    if (text.length < 12) return null;
    final searchFrom = (text.length * 0.4).floor().clamp(8, text.length - 4);
    var best = -1;
    for (final match in _phraseBoundary.allMatches(text)) {
      final end = match.end;
      if (end >= searchFrom && end < text.length - 2) {
        best = end;
      }
    }
    return best > 0 ? best : null;
  }

  void _flushSessionBeforeRestart() {
    _pauseCommitTimer?.cancel();
    final words = _currentTempText.trim();
    if (words.isNotEmpty) {
      _commitCurrentSegment(words);
    }
    _chromeUtteranceClosed = true;
  }

  void _commitCurrentSegment(String words) {
    final trimmed = sanitizeSttTranscript(
      applySttTerminologyHints(
        words.trim(),
        terminology: _terminology,
        courseName: _courseName,
      ),
      courseName: _courseName,
    );
    if (trimmed.isEmpty) return;
    // 這段原始辨識文字已被消化（不論最後是新增、合併或判為重複），
    // 之後同一片語送回來時要先剝掉。用未經術語修正的原文，才對得上 Chrome 的輸出。
    _phraseCommitted += words.trim();
    _trace('commit', trimmed);
    final sameListenPhrase =
        _chromePhraseEventId != null && _chromePhraseRound == _chromeListenRound;
    if (_lastCommittedText != null && sameListenPhrase) {
      // 同一輪聽寫裡，只有完全相同的重送才沿用原事件。
      // 前後綴延伸、相似度與 App 流水號都不是可靠更新證據。
      if (trimmed == _lastCommittedText) {
        _pauseCommitTimer?.cancel();
        _emitChromeCommit(trimmed, eventId: _chromePhraseEventId);
        _clearLiveText();
        return;
      }

      final collapse = findRecentCollapseCount(_freshLineTexts(), trimmed);
      final merged = _mergeContinuation(_lastCommittedText!, trimmed);
      if (collapse > 0 || merged != null) {
        _trace(
          collapse > 0 ? 'collapse-preserve' : 'merge-preserve',
          trimmed,
        );
      }
    }

    _pauseCommitTimer?.cancel();
    _lastCommittedText = trimmed;
    _lastCommittedAt = DateTime.now();
    _recentLines.add((text: trimmed, at: _lastCommittedAt));
    if (_recentLines.length > 6) _recentLines.removeAt(0);
    _chromePhraseSeq++;
    _chromePhraseEventId =
        '${_chromeSessionId ?? 'chrome'}:$_chromeListenRound:$_chromePhraseSeq';
    _chromePhraseRound = _chromeListenRound;
    _emitChromeCommit(trimmed, eventId: _chromePhraseEventId);
    _clearLiveText();
  }

  void _emitChromeCommit(String text, {String? eventId}) {
    onSegmentCommitted(
      text,
      text,
      sessionId: _chromeSessionId,
      source: 'chrome',
      eventId: eventId,
      isFinal: true,
    );
  }

  /// 取出「剛提交不久」的最近行文字（由舊到新）；太舊的不參與折疊
  List<String> _freshLineTexts() {
    final now = DateTime.now();
    final fresh = <String>[];
    for (final line in _recentLines.reversed) {
      if (now.difference(line.at) > _rewriteWindow) break;
      fresh.insert(0, line.text);
    }
    return fresh;
  }

  /// 若新片段像是上一段被切斷的尾巴，合併後回傳；否則 null
  String? _mergeContinuation(String previous, String next) {
    if (next.length > 18) return null;
    if (previous.isEmpty) return null;
    // 只有「長句被硬切／重啟」才可能產生斷尾：上一段夠長、而且剛提交不久。
    // 否則使用者自己講的短句（如「為什麼會這樣」）會被誤併進上一行，造成不換行。
    if (previous.length < _minContinuationPreviousLength) return null;
    if (DateTime.now().difference(_lastCommittedAt) > _continuationWindow) {
      return null;
    }
    // 上一段已是完整句讀結尾，不併
    if (RegExp(r'[。！？!?；]$').hasMatch(previous)) return null;

    final overlap = _suffixPrefixOverlap(previous, next);
    if (overlap >= 1) {
      return previous + next.substring(overlap);
    }
    // 很短的碎片（≤6 字）且上一段不是標點結尾 → 多半是切斷造成的尾巴
    if (next.length <= 6) {
      return previous + next;
    }
    return null;
  }

  int _suffixPrefixOverlap(String previous, String next) {
    final max = previous.length < next.length ? previous.length : next.length;
    final limit = max > 8 ? 8 : max;
    for (var n = limit; n >= 1; n--) {
      if (previous.endsWith(next.substring(0, n))) return n;
    }
    return 0;
  }

  void _clearLiveText() {
    _currentTempText = '';
    onTextUpdated(_currentTempText);
  }

  /// Web STT 重啟後常把上一句已提交的內容接在新句前面，需剝掉避免重複顯示
  String _stripLeadingCommittedEcho(String raw) {
    final text = raw.trim();
    final committed = _lastCommittedText?.trim();
    if (text.isEmpty || committed == null || committed.isEmpty) return text;

    if (text == committed) return '';

    if (text.startsWith(committed)) {
      return text.substring(committed.length).trim();
    }

    final minLen = text.length < committed.length
        ? text.length
        : committed.length;
    if (minLen < 4) return text;

    var sharedPrefix = 0;
    while (sharedPrefix < minLen &&
        text[sharedPrefix] == committed[sharedPrefix]) {
      sharedPrefix++;
    }

    // 用實際共同前綴長度剝除，避免上一段被硬切後差幾個字就把新內容整段吃掉
    if (sharedPrefix >= committed.length * 0.85 && text.length > sharedPrefix) {
      return text.substring(sharedPrefix).trim();
    }

    // 相似但不是已提交前綴時，保留原文，交給後續事件決策。
    return text;
  }

  /// 判斷新辨識結果是否仍在修正同一句（而非開始下一句）
  bool _isSameUtterance(String previous, String next, Duration gap) {
    // gap 保留給呼叫端。停頓後的相似句仍由呼叫端先提交，不走這裡。
    if (previous == next) return true;
    // 同一句的前後綴延伸，仍當成還在修正。
    if (next.startsWith(previous) || previous.startsWith(next)) return true;
    if (previous.length >= 2 && next.contains(previous)) return true;
    // Chrome 會在同一句裡改掉後面幾個字，例如「世界時」改成「時節時節」。
    // 共同前綴要夠長，才不會把「第一個例子」和「第二個例子」併成一句。
    return _isLiveHypothesisRevision(previous, next);
  }

  bool _isLiveHypothesisRevision(String previous, String next) {
    final minLen = previous.length < next.length ? previous.length : next.length;
    if (minLen < 8) return false;
    var prefix = 0;
    while (prefix < minLen && previous[prefix] == next[prefix]) {
      prefix++;
    }
    if (prefix < 8 || prefix < minLen * 0.5) return false;
    return textSimilarityRatio(previous, next) >= 0.75;
  }

  /// 句間停頓後自動存檔（Web 上 finalResult 恆為 false）
  void _schedulePauseCommit() {
    _pauseCommitTimer?.cancel();
    if (!kIsWeb) return;

    _pauseCommitTimer = Timer(_webPauseCommitDelay, () {
      if (!_isRecording || _isManuallyStopped) return;
      // 只存檔換行，不重啟辨識：重啟約有 0.5 秒空窗，老師停頓後馬上接著講的開頭會被吃掉。
      // Chrome 連續辨識會把已提交的前綴帶回來，由 _stripLeadingCommittedEcho 剝除。
      _flushSessionBeforeRestart();
    });
  }

  void _scheduleRestart({bool force = false, bool abort = false}) {
    if (!_isRecording || _isManuallyStopped || _isRestarting) return;
    if (!force && _speechToText.isListening) return;

    _isRestarting = true;
    _trace('restart', force ? 'forced' : 'auto');
    _phraseCommitted = ''; // 新的辨識連線會從頭開始一個新片語
    _setSttStatus('reconnecting');
    _activeListenSession++;
    Future<void>(() async {
      await Future<void>.delayed(
        kIsWeb ? _webRestartDelay : const Duration(milliseconds: 350),
      );
      if (!_isRecording || _isManuallyStopped) {
        _isRestarting = false;
        return;
      }

      try {
        if (_speechToText.isListening) {
          // 卡住時 stop() 要等伺服器回應（實測可能拖 1 秒以上），改用 abort 立即中止
          if (abort) {
            await _speechToText.cancel();
          } else {
            await _speechToText.stop();
          }
          await Future<void>.delayed(
            kIsWeb
                ? const Duration(milliseconds: 80)
                : const Duration(milliseconds: 150),
          );
        }
      } catch (e) {
        debugPrint('STT stop 錯誤: $e');
      }

      _isRestarting = false;
      if (_isRecording && !_isManuallyStopped) {
        _setSttStatus('listening');
        await _executeListen();
      }
    });
  }

  // ───────── 辨識卡住偵測 ─────────
  // Chrome 語音辨識會偶爾「卡住」：人一直在講，但長達 20 秒沒有任何結果。
  // 用即時麥克風音量判斷：最近幾秒大多有人聲、卻沒有新結果 → 立刻中止並重啟。

  final MicLevelMonitor _mic = MicLevelMonitor();
  Timer? _levelTimer;
  final List<bool> _speechSamples = [];
  DateTime _lastStallRestart = DateTime.fromMillisecondsSinceEpoch(0);

  static const Duration _levelTick = Duration(milliseconds: 500);
  static const int _levelWindow = 8; // 8 × 0.5s = 最近 4 秒
  static const double _speechLevel = 0.015;
  static const Duration _stallAfter = Duration(milliseconds: 4500);
  static const Duration _stallCooldown = Duration(seconds: 6);

  void _startStallDetector() {
    if (!kIsWeb) return;
    _levelTimer?.cancel();
    _speechSamples.clear();
    unawaited(_mic.start());
    _levelTimer = Timer.periodic(_levelTick, (_) => _onLevelTick());
  }

  void _stopStallDetector() {
    _levelTimer?.cancel();
    _levelTimer = null;
    _speechSamples.clear();
    unawaited(_mic.stop());
  }

  void _onLevelTick() {
    if (!_isRecording || _isManuallyStopped || _isRestarting) return;
    _speechSamples.add(_mic.level >= _speechLevel);
    if (_speechSamples.length > _levelWindow) _speechSamples.removeAt(0);
    if (_speechSamples.length < _levelWindow) return;

    final speaking = _speechSamples.where((s) => s).length / _levelWindow;
    if (speaking < 0.6) return;

    final now = DateTime.now();
    final silentFor = now.difference(_lastResultAt);
    if (silentFor < _stallAfter) return;
    if (now.difference(_lastStallRestart) < _stallCooldown) return;

    _lastStallRestart = now;
    _trace(
      'stall',
      'speaking=${(speaking * 100).round()}% silentFor=${silentFor.inMilliseconds}ms',
    );
    _lastResultAt = now;
    _flushSessionBeforeRestart();
    _scheduleRestart(force: true, abort: true);
  }

  void _startWatchdog() {
    _watchdog?.cancel();
    _watchdog = Timer.periodic(
      kIsWeb ? _webWatchdogInterval : const Duration(seconds: 3),
      (_) {
        if (!_isRecording || _isManuallyStopped) return;

        if (!_speechToText.isListening && !_isRestarting) {
          debugPrint('STT watchdog: 重新啟動聆聽');
          _flushSessionBeforeRestart();
          _scheduleRestart(force: true);
          return;
        }

        final silentFor = DateTime.now().difference(_lastResultAt);
        final timeout = kIsWeb
            ? _webSilenceTimeout
            : const Duration(seconds: 15);
        if (silentFor > timeout) {
          debugPrint('STT watchdog: 長時間無辨識結果，重新啟動');
          _lastResultAt = DateTime.now();
          _flushSessionBeforeRestart();
          _scheduleRestart(force: true);
        }
      },
    );
  }

  Future<void> _stopListening() async {
    if (_whisperMode) {
      await _stopWhisper();
      return;
    }
    _watchdog?.cancel();
    _watchdog = null;
    _stopStallDetector();
    _pauseCommitTimer?.cancel();
    _pauseCommitTimer = null;

    _flushSessionBeforeRestart();

    _isRecording = false;
    _isManuallyStopped = true;
    _isRestarting = false;
    _currentTempText = '';
    _lastCommittedText = null;

    onStatusChanged(_isRecording);
    onTextUpdated(_currentTempText);
    _setSttStatus('idle');

    if (_speechToText.isListening) {
      await _speechToText.stop();
    }
  }

  /// 測試入口：走正式 Whisper 定稿提交，不另寫一套演算法。
  void commitWhisperSegmentForTest(
    AsrSegment segment, {
    required String sessionId,
  }) {
    _asr = WhisperAsrClient(baseUrl: 'http://127.0.0.1:8765', sessionId: sessionId);
    _commitWhisperSegment(segment);
  }

  /// 測試入口：走正式 Chrome 提交。
  void commitChromeSegmentForTest(String words) {
    _chromeSessionId ??= 'chrome-test';
    if (_chromeListenRound == 0) _chromeListenRound = 1;
    _commitCurrentSegment(words);
  }

  /// 測試入口：開始一輪可注入回呼的 Chrome 聽寫，不開麥克風。
  void beginChromeSessionForTest() {
    _isRecording = true;
    _isManuallyStopped = false;
    _activeListenSession = 1;
    _chromeSessionId = 'chrome-test';
    _chromeListenRound = 1;
    _chromePhraseEventId = null;
    _currentTempText = '';
    _lastCommittedText = null;
    _phraseCommitted = '';
    _chromeUtteranceClosed = false;
    _lastRawChromeResult = null;
    _recentLines.clear();
  }

  /// 測試入口：走正式 Chrome 回呼處理。
  void handleChromeResultForTest(String words, {bool finalResult = false}) {
    _onChromeResult(
      SpeechRecognitionResult(
        [SpeechRecognitionWords(words, SpeechRecognitionWords.missingConfidence)],
        finalResult,
      ),
      _activeListenSession,
    );
  }

  /// 測試入口：走正式停頓定稿。
  void flushChromePauseForTest() => _flushSessionBeforeRestart();

  /// 測試入口：模擬聽寫重啟後的新輪次。
  void restartChromeListenForTest() {
    _flushSessionBeforeRestart();
    _chromeListenRound++;
    _chromePhraseEventId = null;
    _lastCommittedText = null;
    _phraseCommitted = '';
    _chromeUtteranceClosed = false;
    _lastRawChromeResult = null;
    _activeListenSession++;
  }

  /// 測試入口：停止前先提交尚未寫入的預覽。
  void stopChromeForTest() {
    _flushSessionBeforeRestart();
    _isRecording = false;
    _isManuallyStopped = true;
    _currentTempText = '';
    _lastRawChromeResult = null;
  }

  String? get chromePhraseEventIdForTest => _chromePhraseEventId;
  int get chromeListenRoundForTest => _chromeListenRound;

  void dispose() {
    _asrTimer?.cancel();
    _levelTimer?.cancel();
    _watchdog?.cancel();
    _pauseCommitTimer?.cancel();
    _speechToText.stop();
    sttStatus.dispose();
  }
}
