/// AI 回答引用的出處（逐字稿段次或投影片）
class ChatSource {
  final String type;
  final String label;
  final String? snippet;
  final int? segmentIndex;
  final String? blockId;

  const ChatSource({
    required this.type,
    required this.label,
    this.snippet,
    this.segmentIndex,
    this.blockId,
  });

  factory ChatSource.fromJson(Map<String, dynamic> json) {
    return ChatSource(
      type: (json['type'] as String? ?? 'unknown').trim(),
      label: (json['label'] as String? ?? json['name'] as String? ?? '')
          .trim(),
      snippet: (json['snippet'] as String?)?.trim(),
      segmentIndex: _readInt(json['segment_index'] ?? json['segmentIndex']),
      blockId: (json['block_id'] ?? json['blockId'])?.toString(),
    );
  }

  ChatSource copyWith({
    String? type,
    String? label,
    String? snippet,
    int? segmentIndex,
    String? blockId,
  }) {
    return ChatSource(
      type: type ?? this.type,
      label: label ?? this.label,
      snippet: snippet ?? this.snippet,
      segmentIndex: segmentIndex ?? this.segmentIndex,
      blockId: blockId ?? this.blockId,
    );
  }

  bool get isValid => label.isNotEmpty;

  static int? _readInt(dynamic value) {
    if (value is int) return value;
    if (value is String) return int.tryParse(value);
    return null;
  }
}
