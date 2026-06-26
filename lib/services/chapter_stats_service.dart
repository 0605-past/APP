import '../models/chapter.dart';
import '../models/note_block.dart';

/// 章節內容統計（供主頁 / 章節列表顯示）
enum ChapterDisplayStatus {
  draft('草稿', 0xFF6B7280),
  recorded('已錄音', 0xFF8AB4F8),
  formatted('已排版', 0xFF6BCBAA),
  summarized('已摘要', 0xFF81C995);

  const ChapterDisplayStatus(this.label, this.colorValue);
  final String label;
  final int colorValue;
}

class ChapterStats {
  final int segmentCount;
  final int imageCount;
  final bool hasSummary;
  final bool hasFormatted;
  final DateTime? lastUpdated;
  final ChapterDisplayStatus status;

  const ChapterStats({
    this.segmentCount = 0,
    this.imageCount = 0,
    this.hasSummary = false,
    this.hasFormatted = false,
    this.lastUpdated,
    this.status = ChapterDisplayStatus.draft,
  });

  bool get hasContent =>
      segmentCount > 0 || imageCount > 0 || hasSummary;

  static ChapterStats fromCachedChapter(Chapter? chapter) {
    if (chapter == null || !chapter.hasNoteContent) {
      return const ChapterStats();
    }

    final segments = chapter.segments;
    final imageCount =
        chapter.blocks.where((b) => b.type == NoteBlockType.image).length;
    final hasSummary = chapter.generatedOutput?.trim().isNotEmpty ?? false;
    final hasFormatted = segments.any((s) => s.status == 'formatted');

    ChapterDisplayStatus status;
    if (hasSummary) {
      status = ChapterDisplayStatus.summarized;
    } else if (hasFormatted) {
      status = ChapterDisplayStatus.formatted;
    } else if (segments.isNotEmpty || chapter.blocks.isNotEmpty) {
      status = ChapterDisplayStatus.recorded;
    } else {
      status = ChapterDisplayStatus.draft;
    }

    return ChapterStats(
      segmentCount: segments.length,
      imageCount: imageCount,
      hasSummary: hasSummary,
      hasFormatted: hasFormatted,
      lastUpdated: chapter.lastUpdated,
      status: status,
    );
  }
}
