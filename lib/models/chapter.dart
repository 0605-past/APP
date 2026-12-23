import 'speech_segment.dart';
import 'note_image.dart';
import 'note_block.dart';

/// 中間面板模式
enum CenterPanelTab {
  notebook,
  timeline,
  summary,
}

/// 表示一個課堂章節
class Chapter {
  final String id;
  final String courseName;
  final List<SpeechSegment> segments;
  final List<NoteImage> images;
  final List<NoteBlock> blocks;
  final String? generatedOutput;
  final String? generatedOutputTool;
  final DateTime lastUpdated;

  Chapter({
    required this.id,
    required this.courseName,
    this.segments = const [],
    this.images = const [],
    this.blocks = const [],
    this.generatedOutput,
    this.generatedOutputTool,
    required this.lastUpdated,
  });

  factory Chapter.fromJson(Map<String, dynamic> json) {
    final segments =
        (json['segments'] as List<dynamic>?)
            ?.map((e) => SpeechSegment.fromJson(e as Map<String, dynamic>))
            .toList() ??
        [];

    final images =
        (json['images'] as List<dynamic>?)
            ?.map((e) => NoteImage.fromJson(e as Map<String, dynamic>))
            .toList() ??
        [];

    var blocks =
        (json['blocks'] as List<dynamic>?)
            ?.map((e) => NoteBlock.fromJson(e as Map<String, dynamic>))
            .toList() ??
        [];

    if (blocks.isEmpty && images.isNotEmpty) {
      blocks = _migrateImagesToBlocks(images);
    }

    return Chapter(
      id: (json['chapter_id'] ?? json['id']) as String,
      courseName: json['course_name'] as String? ?? 'Unknown Course',
      segments: segments,
      images: images,
      blocks: blocks,
      generatedOutput: json['generated_output'] as String?,
      generatedOutputTool: json['generated_output_tool'] as String?,
      lastUpdated: DateTime.parse(
        json['last_updated'] as String? ?? DateTime.now().toIso8601String(),
      ),
    );
  }

  static List<NoteBlock> _migrateImagesToBlocks(List<NoteImage> images) {
    return images.asMap().entries.map((entry) {
      final img = entry.value;
      return NoteBlock(
        id: img.id,
        type: NoteBlockType.image,
        content: img.base64Data,
        name: img.name,
        status: NoteBlockStatus.ready,
        createdAt: img.createdAt,
        order: entry.key + 1000,
      );
    }).toList();
  }

  /// 組合 AI 用的完整上下文（逐字稿 + 圖片 OCR + 連結摘要）
  String buildAiContext() {
    final parts = <String>[];

    if (segments.isNotEmpty) {
      final transcript = [
        for (var i = 0; i < segments.length; i++)
          '[segment_id=${segments[i].id}] 第${i + 1}段：${segments[i].content}',
      ].join('\n');
      parts.add('【課堂逐字稿】\n$transcript');
    }

    final sorted = [...blocks]..sort((a, b) => a.order.compareTo(b.order));
    for (final block in sorted) {
      final body = block.extractedText?.trim();
      switch (block.type) {
        case NoteBlockType.text:
          if (body != null && body.isNotEmpty) {
            parts.add('【文字筆記 — block_id=${block.id}】\n$body');
          } else if (block.content.trim().isNotEmpty) {
            parts.add('【文字筆記 — block_id=${block.id}】\n${block.content.trim()}');
          }
        case NoteBlockType.image:
          parts.add(
            '【投影片 / 白板 — block_id=${block.id} — ${block.name ?? '圖片'}】\n'
            '${body ?? '（圖片尚未 OCR 分析）'}',
          );
        case NoteBlockType.link:
          parts.add(
            '【參考連結 — block_id=${block.id} — ${block.content}】\n'
            '${body ?? block.content}',
          );
        case NoteBlockType.audio:
          parts.add(
            '【音訊 — block_id=${block.id} — ${block.name ?? '錄音'}】\n'
            '${body ?? '（尚未轉錄）'}',
          );
        case NoteBlockType.video:
          parts.add(
            '【影片 — block_id=${block.id} — ${block.name ?? block.content}】\n'
            '${body ?? '（尚未分析）'}',
          );
      }
    }

    return parts.join('\n\n');
  }

  Map<String, dynamic> toJson({bool includeImages = true, bool includeBinary = true}) {
    return {
      'id': id,
      'course_name': courseName,
      'segments': segments.map((e) => e.toJson()).toList(),
      if (includeImages) 'images': images.map((e) => e.toJson()).toList(),
      'blocks': blocks.map((e) => e.toJson(includeBinary: includeBinary)).toList(),
      if (generatedOutput != null) 'generated_output': generatedOutput,
      if (generatedOutputTool != null)
        'generated_output_tool': generatedOutputTool,
      'last_updated': lastUpdated.toIso8601String(),
    };
  }

  Chapter copyWith({
    String? id,
    String? courseName,
    List<SpeechSegment>? segments,
    List<NoteImage>? images,
    List<NoteBlock>? blocks,
    String? generatedOutput,
    String? generatedOutputTool,
    DateTime? lastUpdated,
  }) {
    return Chapter(
      id: id ?? this.id,
      courseName: courseName ?? this.courseName,
      segments: segments ?? this.segments,
      images: images ?? this.images,
      blocks: blocks ?? this.blocks,
      generatedOutput: generatedOutput ?? this.generatedOutput,
      generatedOutputTool: generatedOutputTool ?? this.generatedOutputTool,
      lastUpdated: lastUpdated ?? this.lastUpdated,
    );
  }

  bool get hasNoteContent =>
      segments.isNotEmpty ||
      blocks.isNotEmpty ||
      images.isNotEmpty;

  @override
  String toString() =>
      'Chapter(id: $id, segments: ${segments.length}, blocks: ${blocks.length})';
}
