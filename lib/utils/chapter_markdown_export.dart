import '../models/chapter.dart';
import '../models/note_block.dart';

/// 將章節匯出為 Markdown（逐字稿 + 投影片索引 + 摘要）
String exportChapterMarkdown(
  Chapter chapter, {
  String? chapterTitle,
}) {
  final buffer = StringBuffer();
  final title = chapterTitle?.trim();
  if (title != null && title.isNotEmpty) {
    buffer.writeln('# $title');
    buffer.writeln();
    buffer.writeln('**課程**：${chapter.courseName}');
    buffer.writeln('**匯出時間**：${DateTime.now().toIso8601String()}');
    buffer.writeln();
  }

  if (chapter.segments.isNotEmpty) {
    buffer.writeln('## 課堂逐字稿');
    buffer.writeln();
    for (var i = 0; i < chapter.segments.length; i++) {
      final segment = chapter.segments[i];
      buffer.writeln('### 第 ${i + 1} 段');
      buffer.writeln();
      buffer.writeln(segment.content.trim());
      buffer.writeln();

      final anchored = chapter.blocks
          .where((b) => b.insertAfterSegmentCount == i + 1)
          .toList()
        ..sort((a, b) => a.order.compareTo(b.order));
      for (final block in anchored) {
        _writeBlockIndex(buffer, block);
      }
    }

    final trailing = chapter.blocks
        .where((b) => b.insertAfterSegmentCount >= chapter.segments.length)
        .toList()
      ..sort((a, b) => a.order.compareTo(b.order));
    for (final block in trailing) {
      _writeBlockIndex(buffer, block);
    }
  } else if (chapter.blocks.isNotEmpty) {
    buffer.writeln('## 多媒體筆記');
    buffer.writeln();
    final sorted = [...chapter.blocks]..sort((a, b) => a.order.compareTo(b.order));
    for (final block in sorted) {
      _writeBlockIndex(buffer, block);
    }
  }

  final summary = chapter.generatedOutput?.trim();
  if (summary != null && summary.isNotEmpty) {
    buffer.writeln('## 章節摘要');
    buffer.writeln();
    buffer.writeln(summary);
    buffer.writeln();
  }

  final imageBlocks = chapter.blocks
      .where((b) => b.type == NoteBlockType.image)
      .toList()
    ..sort((a, b) => a.order.compareTo(b.order));

  if (imageBlocks.isNotEmpty) {
    buffer.writeln('## 投影片 OCR 說明');
    buffer.writeln();
    for (var i = 0; i < imageBlocks.length; i++) {
      final block = imageBlocks[i];
      buffer.writeln('### 圖 ${i + 1}：${block.name ?? '未命名'}');
      buffer.writeln();
      buffer.writeln(
        block.extractedText?.trim().isNotEmpty == true
            ? block.extractedText!.trim()
            : '（尚未 OCR 分析）',
      );
      buffer.writeln();
    }
  }

  return buffer.toString().trim();
}

void _writeBlockIndex(StringBuffer buffer, NoteBlock block) {
  if (block.type != NoteBlockType.image) return;
  buffer.writeln(
    '- 📷 **${block.name ?? '圖片'}**'
    '${block.extractedText?.trim().isNotEmpty == true ? ' — ${block.extractedText!.trim().split('\n').first}' : ''}',
  );
}
