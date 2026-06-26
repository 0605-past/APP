import '../models/chat_source.dart';
import '../models/note_anchor.dart';
import '../models/note_block.dart';
import '../models/speech_segment.dart';

/// 將 AI 回傳的出處解析為可跳轉錨點，並補齊缺少的 index / id
List<ChatSource> enrichChatSources(
  List<ChatSource> sources,
  List<SpeechSegment> segments,
  List<NoteBlock> blocks,
) {
  return sources
      .map((s) => s.withResolvedAnchor(segments, blocks))
      .where((s) => s.isValid)
      .toList();
}

NoteAnchorTarget? resolveChatSource(
  ChatSource source,
  List<SpeechSegment> segments,
  List<NoteBlock> blocks,
) {
  return source.resolveAnchor(segments, blocks);
}

extension ChatSourceAnchorX on ChatSource {
  ChatSource withResolvedAnchor(
    List<SpeechSegment> segments,
    List<NoteBlock> blocks,
  ) {
    final anchor = resolveAnchor(segments, blocks);
    if (anchor == null) return this;
    return copyWith(
      segmentIndex: anchor.kind == NoteAnchorKind.segment
          ? anchor.segmentIndex
          : segmentIndex,
      blockId:
          anchor.kind == NoteAnchorKind.block ? anchor.blockId : blockId,
    );
  }

  NoteAnchorTarget? resolveAnchor(
    List<SpeechSegment> segments,
    List<NoteBlock> blocks,
  ) {
    final normalizedIndex = _normalizedSegmentIndex(segments.length);
    if (normalizedIndex != null) {
      return NoteAnchorTarget.segment(normalizedIndex);
    }

    if (blockId != null && blocks.any((b) => b.id == blockId)) {
      return NoteAnchorTarget.block(blockId);
    }

    final typeLower = type.toLowerCase();
    if (typeLower.contains('image') ||
        typeLower.contains('slide') ||
        typeLower.contains('block')) {
      final slideIdx = _matchSlideIndex(blocks);
      if (slideIdx != null) {
        final block = _visualBlocks(blocks)[slideIdx];
        return NoteAnchorTarget.block(block.id);
      }
      final block = _matchBlock(blocks);
      if (block != null) return NoteAnchorTarget.block(block.id);
    }

    final segIdx = _matchSegmentIndexFromLabel(segments.length);
    if (segIdx != null) return NoteAnchorTarget.segment(segIdx);

    if (typeLower.contains('segment') ||
        typeLower.contains('transcript') ||
        typeLower.contains('speech')) {
      final idx = _matchSegmentIndexFromLabel(segments.length);
      if (idx != null) return NoteAnchorTarget.segment(idx);
    }

    final snippetIdx = _matchSegmentBySnippet(segments);
    if (snippetIdx != null) return NoteAnchorTarget.segment(snippetIdx);

    final block = _matchBlock(blocks);
    if (block != null) return NoteAnchorTarget.block(block.id);

    return null;
  }

  /// segment_index 可能為 0-based 或誤用 1-based；以 label「第 N 段」校正
  int? _normalizedSegmentIndex(int segmentCount) {
    if (segmentCount == 0 || segmentIndex == null) return null;

    final labelIdx = _matchSegmentIndexFromLabel(segmentCount);
    final raw = segmentIndex!;

    if (raw >= 0 && raw < segmentCount) {
      if (labelIdx == null || labelIdx == raw) return raw;
      // label 與 index 不一致時，以 label 為準（人類可讀的段次）
      return labelIdx;
    }

    // 常見誤用：第 3 段卻傳 segment_index: 3（1-based）
    if (raw >= 1 && raw <= segmentCount) {
      final zeroBased = raw - 1;
      if (labelIdx == null || labelIdx == zeroBased) return zeroBased;
      return labelIdx;
    }

    return labelIdx;
  }

  int? _matchSegmentIndexFromLabel(int segmentCount) {
    if (segmentCount == 0) return null;

    final patterns = [
      RegExp(r'第\s*(\d+)\s*段'),
      RegExp(r'段\s*(\d+)'),
      RegExp(r'segment\s*#?\s*(\d+)', caseSensitive: false),
    ];

    for (final pattern in patterns) {
      final match = pattern.firstMatch(label);
      if (match == null) continue;
      final n = int.tryParse(match.group(1)!);
      if (n == null) continue;
      final idx = n - 1;
      if (idx >= 0 && idx < segmentCount) return idx;
    }
    return null;
  }

  int? _matchSegmentBySnippet(List<SpeechSegment> segments) {
    final needle = snippet?.trim();
    if (needle == null || needle.length < 4) return null;

    for (var i = 0; i < segments.length; i++) {
      final content = segments[i].content;
      if (content.contains(needle) || needle.contains(content)) {
        return i;
      }
    }
    return null;
  }

  List<NoteBlock> _visualBlocks(List<NoteBlock> blocks) {
    final visual = blocks
        .where(
          (b) =>
              b.type == NoteBlockType.image || b.type == NoteBlockType.link,
        )
        .toList()
      ..sort((a, b) {
        if (a.order != b.order) return a.order.compareTo(b.order);
        return a.createdAt.compareTo(b.createdAt);
      });
    return visual;
  }

  int? _matchSlideIndex(List<NoteBlock> blocks) {
    final visual = _visualBlocks(blocks);
    final imageOnly =
        visual.where((b) => b.type == NoteBlockType.image).toList();
    if (imageOnly.isEmpty) return null;

    final patterns = [
      RegExp(r'第\s*(\d+)\s*張'),
      RegExp(r'投影片\s*(\d+)', caseSensitive: false),
      RegExp(r'slide\s*#?\s*(\d+)', caseSensitive: false),
      RegExp(r'圖\s*(\d+)'),
    ];

    for (final pattern in patterns) {
      final match = pattern.firstMatch(label);
      if (match == null) continue;
      final n = int.tryParse(match.group(1)!);
      if (n == null) continue;
      final idx = n - 1;
      if (idx >= 0 && idx < imageOnly.length) return idx;
    }
    return null;
  }

  NoteBlock? _matchBlock(List<NoteBlock> blocks) {
    final visual = _visualBlocks(blocks);
    if (visual.isEmpty) return null;

    for (final block in visual) {
      final name = block.name?.trim();
      if (name != null && name.isNotEmpty && label.contains(name)) {
        return block;
      }
    }

    for (final block in visual) {
      final ocr = block.extractedText?.trim();
      if (ocr == null || ocr.length < 6) continue;
      final head = ocr.substring(0, ocr.length < 24 ? ocr.length : 24);
      if (label.contains(head) || (snippet?.contains(head) ?? false)) {
        return block;
      }
    }

    return null;
  }
}
