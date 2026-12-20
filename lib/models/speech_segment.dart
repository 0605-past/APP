/// 表示一個語音片段
class SpeechSegment {
  final String id;
  final String content;
  final String status; // "uploading", "indexed", "error", "ai_fixed"
  final DateTime createdAt;
  final String? sessionId;
  final String? source;
  final String? eventId;
  final int? eventRevision;
  final double? audioStart;
  final double? audioEnd;
  final bool userEdited;
  final String? asrText;

  SpeechSegment({
    required this.id,
    required this.content,
    this.status = "uploading",
    required this.createdAt,
    this.sessionId,
    this.source,
    this.eventId,
    this.eventRevision,
    this.audioStart,
    this.audioEnd,
    this.userEdited = false,
    this.asrText,
  });

  /// 從 Map 轉換為 SpeechSegment 物件。舊資料缺少事件欄位時仍可讀取。
  factory SpeechSegment.fromJson(Map<String, dynamic> json) {
    return SpeechSegment(
      id: json['id'] as String,
      content: json['content'] as String,
      status: json['status'] as String? ?? 'uploading',
      createdAt: DateTime.parse(
        json['createdAt'] as String? ?? DateTime.now().toIso8601String(),
      ),
      sessionId: json['sessionId'] as String?,
      source: json['source'] as String?,
      eventId: json['eventId'] as String?,
      eventRevision: (json['eventRevision'] as num?)?.toInt(),
      audioStart: (json['audioStart'] as num?)?.toDouble(),
      audioEnd: (json['audioEnd'] as num?)?.toDouble(),
      userEdited: json['userEdited'] as bool? ?? false,
      asrText: json['asrText'] as String?,
    );
  }

  /// 轉換為 Map。沒有事件資料的舊欄位組合維持可讀。
  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'content': content,
      'status': status,
      'createdAt': createdAt.toIso8601String(),
      if (sessionId != null) 'sessionId': sessionId,
      if (source != null) 'source': source,
      if (eventId != null) 'eventId': eventId,
      if (eventRevision != null) 'eventRevision': eventRevision,
      if (audioStart != null) 'audioStart': audioStart,
      if (audioEnd != null) 'audioEnd': audioEnd,
      if (userEdited) 'userEdited': true,
      if (asrText != null) 'asrText': asrText,
    };
  }

  /// 複製並修改屬性
  SpeechSegment copyWith({
    String? id,
    String? content,
    String? status,
    DateTime? createdAt,
    String? sessionId,
    String? source,
    String? eventId,
    int? eventRevision,
    double? audioStart,
    double? audioEnd,
    bool? userEdited,
    String? asrText,
  }) {
    return SpeechSegment(
      id: id ?? this.id,
      content: content ?? this.content,
      status: status ?? this.status,
      createdAt: createdAt ?? this.createdAt,
      sessionId: sessionId ?? this.sessionId,
      source: source ?? this.source,
      eventId: eventId ?? this.eventId,
      eventRevision: eventRevision ?? this.eventRevision,
      audioStart: audioStart ?? this.audioStart,
      audioEnd: audioEnd ?? this.audioEnd,
      userEdited: userEdited ?? this.userEdited,
      asrText: asrText ?? this.asrText,
    );
  }

  @override
  String toString() =>
      'SpeechSegment(id: $id, content: $content, status: $status)';
}
