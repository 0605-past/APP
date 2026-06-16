/// 筆記本內可跳轉的定位目標（逐字稿段次或區塊）
enum NoteAnchorKind { segment, block }

class NoteAnchorTarget {
  final NoteAnchorKind kind;
  final int? segmentIndex;
  final String? blockId;

  const NoteAnchorTarget.segment(this.segmentIndex)
      : kind = NoteAnchorKind.segment,
        blockId = null;

  const NoteAnchorTarget.block(this.blockId)
      : kind = NoteAnchorKind.block,
        segmentIndex = null;

  String get cacheKey => switch (kind) {
        NoteAnchorKind.segment => 'segment_$segmentIndex',
        NoteAnchorKind.block => 'block_$blockId',
      };

  @override
  bool operator ==(Object other) =>
      other is NoteAnchorTarget &&
      kind == other.kind &&
      segmentIndex == other.segmentIndex &&
      blockId == other.blockId;

  @override
  int get hashCode => Object.hash(kind, segmentIndex, blockId);
}
