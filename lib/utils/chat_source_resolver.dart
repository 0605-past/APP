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
    if (segmentIndex != null &&
        segmentIndex! >= 0 &&
        segmentIndex! < segments.length) {
      return NoteAnchorTarget.segment(segmentIndex);
    }

    if (blockId != null && blocks.any((b) => b.id == blockId)) {
      return NoteAnchorTarget.block(blockId);
    }

    final typeLower = type.toLowerCase();
    if (typeLower.contains('image') ||
        typeLower.contains('slide') ||
        typeLower.contains('block')) {
      final block = _matchBlock(blocks);
      if (block != null) return NoteAnchorTarget.block(block.id);
    }

    final segIdx = _matchSegmentIndex(segments.length);
    if (segIdx != null) return NoteAnchorTarget.segment(segIdx);

    if (typeLower.contains('segment') ||
        typeLower.contains('transcript') ||
        typeLower.contains('speech')) {
      final idx = _matchSegmentIndex(segments.length);
      if (idx != null) return NoteAnchorTarget.segment(idx);
    }

    final snippetIdx = _matchSegmentBySnippet(segments);
    if (snippetIdx != null) return NoteAnchorTarget.segment(snippetIdx);

    final block = _matchBlock(blocks);
    if (block != null) return NoteAnchorTarget.block(block.id);

    return null;
  }

  int? _matchSegmentIndex(int segmentCount) {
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

  NoteBlock? _matchBlock(List<NoteBlock> blocks) {
    final visual = blocks.where(
      (b) =>
          b.type == NoteBlockType.image ||
          b.type == NoteBlockType.link,
    );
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
