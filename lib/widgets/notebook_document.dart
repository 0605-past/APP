import 'package:flutter/material.dart';
import '../models/note_block.dart';
import '../models/speech_segment.dart';

/// 依語音段落位置穿插區塊（圖片、連結）
class NotebookDocument {
  NotebookDocument._();

  static int _effectiveAnchor(NoteBlock block, int segmentCount) {
    if (block.insertAfterSegmentCount >= 0) {
      return block.insertAfterSegmentCount.clamp(0, segmentCount);
    }
    return segmentCount;
  }

  static List<NoteBlock> _sortedBlocks(List<NoteBlock> blocks, int segmentCount) {
    final copy = [...blocks];
    copy.sort((a, b) {
      final anchorA = _effectiveAnchor(a, segmentCount);
      final anchorB = _effectiveAnchor(b, segmentCount);
      if (anchorA != anchorB) return anchorA.compareTo(anchorB);
      if (a.order != b.order) return a.order.compareTo(b.order);
      return a.createdAt.compareTo(b.createdAt);
    });
    return copy;
  }

  static List<NoteBlock> blocksAfterSegment(
    List<NoteBlock> blocks,
    int segmentCount,
    int afterIndex,
  ) {
    return _sortedBlocks(blocks, segmentCount)
        .where((b) => _effectiveAnchor(b, segmentCount) == afterIndex)
        .toList();
  }

  /// 建立穿插版面：段落 → 圖片 → 段落 …
  static List<Widget> buildInterleaved({
    required List<SpeechSegment> segments,
    required List<NoteBlock> blocks,
    required Widget Function(int index, SpeechSegment segment) segmentBuilder,
    required Widget Function(NoteBlock block) blockBuilder,
    Widget Function(int anchorIndex, List<NoteBlock> anchorBlocks)?
        anchorBlocksBuilder,
  }) {
    final segmentCount = segments.length;
    final sorted = _sortedBlocks(blocks, segmentCount);
    final widgets = <Widget>[];

    void addAnchor(int anchor) {
      final atAnchor =
          sorted.where((b) => _effectiveAnchor(b, segmentCount) == anchor);
      if (atAnchor.isEmpty) return;
      if (anchorBlocksBuilder != null) {
        widgets.add(anchorBlocksBuilder(anchor, atAnchor.toList()));
      } else {
        for (final block in atAnchor) {
          widgets.add(blockBuilder(block));
        }
      }
    }

    addAnchor(0);

    for (var i = 0; i < segmentCount; i++) {
      widgets.add(segmentBuilder(i, segments[i]));
      addAnchor(i + 1);
    }

    return widgets;
  }
}
