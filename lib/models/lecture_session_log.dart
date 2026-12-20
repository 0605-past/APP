/// 錄音期間每段逐字稿的時間戳記錄（相對於錄音開始）
///
/// Web Speech API 沒有字詞級時間戳，所以這裡用 App 看到文字的時間近似：
/// - [startMs]：這句話第一次出現即時預覽文字的時間（接近開口時間）
/// - [committedMs]：這句話被存成段落的時間（通常晚 1～3 秒）
/// 離線比對聲紋時請以 [startMs, committedMs] 當作搜尋範圍，並預留前後緩衝。
class LectureLogEntry {
  final int startMs;
  int committedMs;
  String text;
  int revisions;

  LectureLogEntry({
    required this.startMs,
    required this.committedMs,
    required this.text,
    this.revisions = 0,
  });

  Map<String, dynamic> toJson(int index) => {
    'index': index,
    'startMs': startMs,
    'committedMs': committedMs,
    'text': text,
    'revisions': revisions,
  };
}

class LectureSessionLog {
  final List<LectureLogEntry> entries = [];
  DateTime? _startedAt;
  int? _pendingStartMs;

  DateTime? get startedAt => _startedAt;
  bool get isEmpty => entries.isEmpty;

  /// 把相對錄音開始的毫秒換回牆上時間
  DateTime wallTime(int ms) =>
      (_startedAt ?? DateTime.now()).add(Duration(milliseconds: ms));

  int _nowMs() => _startedAt == null
      ? 0
      : DateTime.now().difference(_startedAt!).inMilliseconds;

  /// 除錯用事件軌跡（原始辨識結果、狀態、重啟、被丟棄的文字），用來找出漏字發生在哪一步
  final List<Map<String, Object>> trace = [];
  static const int _maxTrace = 6000;

  void addTrace(String kind, String detail) {
    if (_startedAt == null || trace.length >= _maxTrace) return;
    trace.add({'t': _nowMs(), 'k': kind, 'd': detail});
  }

  void begin() {
    entries.clear();
    trace.clear();
    _startedAt = DateTime.now();
    _pendingStartMs = null;
  }

  /// 即時預覽文字更新：記下這句話第一次出現的時間
  void onLiveText(String text) {
    if (_startedAt == null) return;
    if (text.trim().isEmpty) {
      return;
    }
    _pendingStartMs ??= _nowMs();
  }

  void onCommit(
    String content, {
    bool replaceLast = false,
    int dropBefore = 0,
  }) {
    if (_startedAt == null) return;
    final now = _nowMs();
    if (replaceLast && entries.isNotEmpty) {
      if (dropBefore > 0 && entries.length > dropBefore) {
        entries.removeRange(entries.length - 1 - dropBefore, entries.length - 1);
      }
      final last = entries.last;
      last.text = content;
      last.committedMs = now;
      last.revisions++;
      return;
    }
    final start = (_pendingStartMs ?? now).clamp(0, now);
    entries.add(
      LectureLogEntry(startMs: start, committedMs: now, text: content),
    );
    _pendingStartMs = null;
  }

  Map<String, dynamic> toJson({
    required String courseName,
    required String chapterName,
    String? audioFile,
    String? audioMime,
    int? audioDurationMs,
    String? note,
  }) => {
    'version': 1,
    'course': courseName,
    'chapter': chapterName,
    'startedAt': _startedAt?.toIso8601String(),
    'audioFile': audioFile,
    'audioMime': audioMime,
    'audioDurationMs': audioDurationMs,
    'timestampNote':
        note ??
        'startMs = 即時預覽文字首次出現；committedMs = 存成段落的時間。皆為相對錄音開始的毫秒數，Web Speech API 無字詞級時間戳，僅為近似值。',
    'entries': [
      for (var i = 0; i < entries.length; i++) entries[i].toJson(i),
    ],
    'trace': trace,
  };
}
