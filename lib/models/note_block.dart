/// 筆記內容區塊類型
enum NoteBlockType {
  text,
  image,
  link,
  audio,
  video;

  static NoteBlockType fromString(String value) {
    return NoteBlockType.values.firstWhere(
      (t) => t.name == value,
      orElse: () => NoteBlockType.text,
    );
  }
}

/// 區塊處理狀態
enum NoteBlockStatus {
  pending,
  processing,
  ready,
  error;

  static NoteBlockStatus fromString(String value) {
    return NoteBlockStatus.values.firstWhere(
      (s) => s.name == value,
      orElse: () => NoteBlockStatus.pending,
    );
  }
}

/// 筆記中的單一內容區塊（文字、圖片、連結等）
class NoteBlock {
  final String id;
  final NoteBlockType type;
  final String content;
  final String? extractedText;
  final String? storageUrl;
  final String? name;
  final NoteBlockStatus status;
  final String? errorMessage;
  final DateTime createdAt;
  final int order;
  /// 插入在第幾段語音之後（0=最前面；3=前三段之後）
  final int insertAfterSegmentCount;

  NoteBlock({
    required this.id,
    required this.type,
    required this.content,
    this.extractedText,
    this.storageUrl,
    this.name,
    this.status = NoteBlockStatus.pending,
    this.errorMessage,
    required this.createdAt,
    this.order = 0,
    this.insertAfterSegmentCount = -1,
  });

  factory NoteBlock.fromJson(Map<String, dynamic> json) {
    return NoteBlock(
      id: json['id'] as String,
      type: NoteBlockType.fromString(json['type'] as String? ?? 'text'),
      content: json['content'] as String? ?? '',
      extractedText: json['extracted_text'] as String?,
      storageUrl: json['storage_url'] as String?,
      name: json['name'] as String?,
      status: NoteBlockStatus.fromString(json['status'] as String? ?? 'pending'),
      errorMessage: json['error_message'] as String?,
      createdAt: DateTime.parse(
        json['created_at'] as String? ?? DateTime.now().toIso8601String(),
      ),
      order: json['order'] as int? ?? 0,
      insertAfterSegmentCount:
          json['insert_after_segment_count'] as int? ?? -1,
    );
  }

  Map<String, dynamic> toJson({bool includeBinary = true}) {
    return {
      'id': id,
      'type': type.name,
      'content': includeBinary || type != NoteBlockType.image ? content : '',
      if (type == NoteBlockType.image && !includeBinary && content.isNotEmpty)
        'has_local_image': true,
      if (extractedText != null) 'extracted_text': extractedText,
      if (storageUrl != null) 'storage_url': storageUrl,
      if (name != null) 'name': name,
      'status': status.name,
      if (errorMessage != null) 'error_message': errorMessage,
      'created_at': createdAt.toIso8601String(),
      'order': order,
      'insert_after_segment_count': insertAfterSegmentCount,
    };
  }

  NoteBlock copyWith({
    String? id,
    NoteBlockType? type,
    String? content,
    String? extractedText,
    String? storageUrl,
    String? name,
    NoteBlockStatus? status,
    String? errorMessage,
    DateTime? createdAt,
    int? order,
    int? insertAfterSegmentCount,
  }) {
    return NoteBlock(
      id: id ?? this.id,
      type: type ?? this.type,
      content: content ?? this.content,
      extractedText: extractedText ?? this.extractedText,
      storageUrl: storageUrl ?? this.storageUrl,
      name: name ?? this.name,
      status: status ?? this.status,
      errorMessage: errorMessage ?? this.errorMessage,
      createdAt: createdAt ?? this.createdAt,
      order: order ?? this.order,
      insertAfterSegmentCount:
          insertAfterSegmentCount ?? this.insertAfterSegmentCount,
    );
  }

  String get displayLabel {
    switch (type) {
      case NoteBlockType.text:
        return '文字';
      case NoteBlockType.image:
        return name ?? '圖片';
      case NoteBlockType.link:
        return content;
      case NoteBlockType.audio:
        return name ?? '音訊';
      case NoteBlockType.video:
        return name ?? '影片';
    }
  }
}
