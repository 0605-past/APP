import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:speech_to_text/speech_to_text.dart';
import '../utils/text_dedupe.dart';
import '../utils/stt_term_correction.dart';

/// Chrome Web 語音辨識服務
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
  Timer? _watchdog;
  Timer? _pauseCommitTimer;
  DateTime _lastResultAt = DateTime.now();

  static const Duration _webRestartDelay = Duration(milliseconds: 200);
  static const Duration _webWatchdogInterval = Duration(seconds: 2);
  static const Duration _webSilenceTimeout = Duration(seconds: 10);
  static const Duration _webPauseCommitDelay = Duration(milliseconds: 2400);

  int get _autoCommitThreshold => kIsWeb ? 32 : 40;

  List<String> _terminology = const [];
  String? _courseName;
  String _localeId = 'zh-TW';

  final Function(String tempText) onTextUpdated;
  final Function(String content, String fullContext, {bool replaceLast})
      onSegmentCommitted;
  final Function(bool isRecording) onStatusChanged;
  final ValueNotifier<String> sttStatus = ValueNotifier('idle');

  void _setSttStatus(String status) {
    if (sttStatus.value != status) sttStatus.value = status;
  }

  SpeechRecordingService({
    required this.onTextUpdated,
    required this.onSegmentCommitted,
    required this.onStatusChanged,
    List<String> terminology = const [],
    String? courseName,
    String localeId = 'zh-TW',
  })  : _terminology = terminology,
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
    if (!_isRecording) {
      _startListening();
    } else {
      _stopListening();
    }
  }

  Future<void> _startListening() async {
    final available = await _speechToText.initialize(
      options: kIsWeb
          ? [SpeechConfigOption('web', 'aggregate', false)]
          : null,
      onError: (error) {
        debugPrint('STT 錯誤: $error');
        if (_isRecording && !_isManuallyStopped) {
          _flushSessionBeforeRestart();
          _scheduleRestart(force: true);
        }
      },
      onStatus: (status) {
        debugPrint('STT 狀態: $status');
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
    _activeListenSession = 1;
    _lastResultAt = DateTime.now();
    onStatusChanged(_isRecording);
    onTextUpdated(_currentTempText);
    _setSttStatus('listening');
    _startWatchdog();
    await _executeListen();
  }

  Future<void> _executeListen() async {
    if (!_isRecording || _isManuallyStopped) return;
    if (_speechToText.isListening) return;

    final session = _activeListenSession;

    await _speechToText.listen(
      localeId: _localeId.replaceAll('_', '-'),
      listenFor: kIsWeb ? null : const Duration(minutes: 30),
      pauseFor: kIsWeb ? null : const Duration(seconds: 5),
      listenOptions: SpeechListenOptions(
        listenMode: ListenMode.dictation,
        partialResults: true,
        cancelOnError: false,
      ),
      onResult: (result) {
        if (!_isRecording || session != _activeListenSession) return;

        _lastResultAt = DateTime.now();
        final raw = result.recognizedWords.trim();
        if (raw.isEmpty) return;

        final words = _stripLeadingCommittedEcho(raw);
        if (words.isEmpty) {
          return;
        }

        final previous = _currentTempText.trim();
        // Web STT 會反覆修正同一句，勿誤判為新句
        if (previous.isNotEmpty && !_isSameUtterance(previous, words)) {
          _commitCurrentSegment(previous);
        }

        _currentTempText = words;
        onTextUpdated(_currentTempText);
        _schedulePauseCommit();

        final hitLengthLimit = words.length >= _autoCommitThreshold;
        final isFinal = result.finalResult;

        if (isFinal || hitLengthLimit) {
          _commitCurrentSegment(words);
          if (_isRecording && hitLengthLimit) {
            _scheduleRestart(force: true);
          }
        }
      },
    );
  }

  void _flushSessionBeforeRestart() {
    _pauseCommitTimer?.cancel();
    final words = _currentTempText.trim();
    if (words.isEmpty) return;
    _commitCurrentSegment(words);
  }

  void _commitCurrentSegment(String words) {
    final trimmed = applySttTerminologyHints(
      words.trim(),
      terminology: _terminology,
      courseName: _courseName,
    );
    if (trimmed.isEmpty) return;
    if (trimmed == _lastCommittedText) {
      _clearLiveText();
      return;
    }
    if (_lastCommittedText != null) {
      if (isNearDuplicateText(_lastCommittedText!, trimmed)) {
        _clearLiveText();
        return;
      }
      // STT 修正版：更新上一段，不要新增
      if (isLikelySttRevision(_lastCommittedText!, trimmed)) {
        _pauseCommitTimer?.cancel();
        final preferred =
            pickPreferredSttHypothesis(_lastCommittedText!, trimmed);
        final changed = preferred != _lastCommittedText;
        _lastCommittedText = preferred;
        if (changed) {
          onSegmentCommitted(preferred, preferred, replaceLast: true);
        }
        _clearLiveText();
        return;
      }
    }

    _pauseCommitTimer?.cancel();
    _lastCommittedText = trimmed;
    onSegmentCommitted(trimmed, trimmed);
    _clearLiveText();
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

    final minLen = text.length < committed.length ? text.length : committed.length;
    if (minLen < 4) return text;

    var sharedPrefix = 0;
    while (sharedPrefix < minLen &&
        text[sharedPrefix] == committed[sharedPrefix]) {
      sharedPrefix++;
    }

    if (sharedPrefix >= committed.length * 0.85 && text.length > committed.length) {
      return text.substring(committed.length).trim();
    }

    // 僅在長度相近時視為 STT 重送舊句；明顯更長則保留後段新內容
    if (sharedPrefix >= 5 && isLikelySttRevision(committed, text)) {
      if (text.length > committed.length + 2) {
        return text.substring(committed.length).trim();
      }
      return '';
    }

    return text;
  }

  /// 判斷新辨識結果是否仍在修正同一句（而非開始下一句）
  bool _isSameUtterance(String previous, String next) {
    if (previous == next) return true;
    if (next.startsWith(previous) || previous.startsWith(next)) return true;
    if (isNearDuplicateText(previous, next)) return true;
    if (isLikelySttRevision(previous, next)) return true;

    final minLen = previous.length < next.length ? previous.length : next.length;
    if (minLen < 2) return false;

    var prefix = 0;
    while (prefix < minLen && previous[prefix] == next[prefix]) {
      prefix++;
    }
    return prefix >= minLen * 0.55;
  }

  /// 句間停頓後自動存檔（Web 上 finalResult 恆為 false）
  void _schedulePauseCommit() {
    _pauseCommitTimer?.cancel();
    if (!kIsWeb) return;

    _pauseCommitTimer = Timer(_webPauseCommitDelay, () {
      if (!_isRecording || _isManuallyStopped) return;
      _flushSessionBeforeRestart();
      _scheduleRestart(force: true);
    });
  }

  void _scheduleRestart({bool force = false}) {
    if (!_isRecording || _isManuallyStopped || _isRestarting) return;
    if (!force && _speechToText.isListening) return;

    _isRestarting = true;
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
          await _speechToText.stop();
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
        final timeout = kIsWeb ? _webSilenceTimeout : const Duration(seconds: 15);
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
    _watchdog?.cancel();
    _watchdog = null;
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

  void dispose() {
    _watchdog?.cancel();
    _pauseCommitTimer?.cancel();
    _speechToText.stop();
    sttStatus.dispose();
  }
}
