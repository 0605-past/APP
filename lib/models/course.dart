import 'package:flutter/material.dart';

/// 課程授課語言（影響 STT / AI 排版提示）
enum CourseLanguage {
  zhTW('中文為主', 'zh-TW'),
  bilingual('中英混合', 'zh-TW');

  const CourseLanguage(this.label, this.sttLocaleHint);
  final String label;
  final String sttLocaleHint;
}

/// 章節筆記模式
enum ChapterMode {
  liveLecture('即時上課', '錄音＋插入投影片', Icons.mic_none_rounded),
  postClass('課後整理', '貼文字或匯入逐字稿', Icons.edit_note_outlined),
  review('複習瀏覽', '查看摘要與問答', Icons.menu_book_outlined);

  const ChapterMode(this.label, this.description, this.icon);
  final String label;
  final String description;
  final IconData icon;
}

class CourseChapter {
  final String id;
  final String name;
  final ChapterMode mode;
  final DateTime createdAt;
  DateTime lastEditedAt;
  String content;

  CourseChapter({
    required this.id,
    required this.name,
    this.mode = ChapterMode.liveLecture,
    DateTime? createdAt,
    DateTime? lastEditedAt,
    this.content = '',
  })  : createdAt = createdAt ?? DateTime.now(),
        lastEditedAt = lastEditedAt ?? DateTime.now();

  CourseChapter copyWith({
    String? id,
    String? name,
    ChapterMode? mode,
    DateTime? createdAt,
    DateTime? lastEditedAt,
    String? content,
  }) {
    return CourseChapter(
      id: id ?? this.id,
      name: name ?? this.name,
      mode: mode ?? this.mode,
      createdAt: createdAt ?? this.createdAt,
      lastEditedAt: lastEditedAt ?? this.lastEditedAt,
      content: content ?? this.content,
    );
  }

  factory CourseChapter.fromJson(Map<String, dynamic> json) {
    return CourseChapter(
      id: json['id'] as String,
      name: json['name'] as String? ?? '',
      mode: ChapterMode.values.firstWhere(
        (m) => m.name == json['mode'],
        orElse: () => ChapterMode.liveLecture,
      ),
      createdAt: DateTime.tryParse(json['created_at'] as String? ?? '') ??
          DateTime.now(),
      lastEditedAt: DateTime.tryParse(json['last_edited_at'] as String? ?? '') ??
          DateTime.now(),
      content: json['content'] as String? ?? '',
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'mode': mode.name,
        'created_at': createdAt.toIso8601String(),
        'last_edited_at': lastEditedAt.toIso8601String(),
        'content': content,
      };
}

class Course {
  final String id;
  final String name;
  final String description;
  final String semester;
  final CourseLanguage language;
  final List<String> terminology;
  final List<CourseChapter> chapters;
  final DateTime updatedAt;

  Course({
    required this.id,
    required this.name,
    this.description = '',
    this.semester = '',
    this.language = CourseLanguage.zhTW,
    this.terminology = const [],
    List<CourseChapter>? chapters,
    DateTime? updatedAt,
  })  : chapters = chapters ?? [],
        updatedAt = updatedAt ?? DateTime.now();

  Course copyWith({
    String? id,
    String? name,
    String? description,
    String? semester,
    CourseLanguage? language,
    List<String>? terminology,
    List<CourseChapter>? chapters,
    DateTime? updatedAt,
  }) {
    return Course(
      id: id ?? this.id,
      name: name ?? this.name,
      description: description ?? this.description,
      semester: semester ?? this.semester,
      language: language ?? this.language,
      terminology: terminology ?? this.terminology,
      chapters: chapters ?? this.chapters,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  factory Course.fromJson(Map<String, dynamic> json) {
    return Course(
      id: json['id'] as String,
      name: json['name'] as String? ?? '',
      description: json['description'] as String? ?? '',
      semester: json['semester'] as String? ?? '',
      language: CourseLanguage.values.firstWhere(
        (l) => l.name == json['language'],
        orElse: () => CourseLanguage.zhTW,
      ),
      terminology: (json['terminology'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          const [],
      chapters: (json['chapters'] as List<dynamic>?)
              ?.map((e) => CourseChapter.fromJson(e as Map<String, dynamic>))
              .toList() ??
          [],
      updatedAt: DateTime.tryParse(json['updated_at'] as String? ?? '') ??
          DateTime.now(),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'description': description,
        'semester': semester,
        'language': language.name,
        'terminology': terminology,
        'chapters': chapters.map((c) => c.toJson()).toList(),
        'updated_at': updatedAt.toIso8601String(),
      };
}
