/// 表示一個語音片段
class SpeechSegment {
  final String id;
  final String content;
  final String status; // "uploading", "indexed", "error", "ai_fixed"
  final DateTime createdAt;

  SpeechSegment({
    required this.id,
    required this.content,
    this.status = "uploading",
    required this.createdAt,
  });

  /// 從 Map 轉換為 SpeechSegment 物件
  factory SpeechSegment.fromJson(Map<String, dynamic> json) {
    return SpeechSegment(
      id: json['id'] as String,
      content: json['content'] as String,
      status: json['status'] as String? ?? 'uploading',
      createdAt: DateTime.parse(
        json['createdAt'] as String? ?? DateTime.now().toIso8601String(),
      ),
    );
  }

  /// 轉換為 Map (用於 API 請求)
  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'content': content,
      'status': status,
      'createdAt': createdAt.toIso8601String(),
    };
  }

  /// 複製並修改屬性
  SpeechSegment copyWith({
    String? id,
    String? content,
    String? status,
    DateTime? createdAt,
  }) {
    return SpeechSegment(
      id: id ?? this.id,
      content: content ?? this.content,
      status: status ?? this.status,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  @override
  String toString() =>
      'SpeechSegment(id: $id, content: $content, status: $status)';
}
