/// 筆記中插入的圖片（投影片、白板等）
class NoteImage {
  final String id;
  final String name;
  final String base64Data;
  final DateTime createdAt;

  NoteImage({
    required this.id,
    required this.name,
    required this.base64Data,
    required this.createdAt,
  });

  factory NoteImage.fromJson(Map<String, dynamic> json) {
    return NoteImage(
      id: json['id'] as String,
      name: json['name'] as String? ?? 'image',
      base64Data: json['base64_data'] as String,
      createdAt: DateTime.parse(
        json['created_at'] as String? ?? DateTime.now().toIso8601String(),
      ),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'base64_data': base64Data,
      'created_at': createdAt.toIso8601String(),
    };
  }
}
