import '../models/note_block.dart';
import '../models/speech_segment.dart';

/// 連續段落在編輯器中合併顯示時的分隔字串
const segmentRunSeparator = '\n\n';

final _blankLine = RegExp(r'\n[ \t]*\n');

String joinSegmentRun(Iterable<SpeechSegment> segments) =>
    segments.map((s) => s.content).join(segmentRunSeparator);

class SegmentRunEditResult {
  final List<SpeechSegment> segments;
  final List<NoteBlock> blocks;

  const SegmentRunEditResult(this.segments, this.blocks);

  int segmentDelta(int before) => segments.length - before;
}

/// 以 [text] 取代第 [start] 起的 [count] 個段落，依空行重新分段。
///
/// 位於這段文字之後的圖片／連結錨點會隨段落數增減位移；
/// [count] 為 0 時視為接在 [start] 位置圖片之後的尾端輸入。
SegmentRunEditResult replaceSegmentRun({
  required List<SpeechSegment> segments,
  required List<NoteBlock> blocks,
  required int start,
  required int count,
  required String text,
  DateTime? now,
}) {
  final n = segments.length;
  final end = start + count;
  final parts = text
      .split(_blankLine)
      .map((p) => p.trim())
      .where((p) => p.isNotEmpty)
      .toList();
  final delta = parts.length - count;
  final time = now ?? DateTime.now();

  final replaced = <SpeechSegment>[
    for (var i = 0; i < parts.length; i++)
      i < count
          ? segments[start + i].copyWith(
              content: parts[i],
              userEdited: parts[i] != segments[start + i].content
                  ? true
                  : segments[start + i].userEdited,
            )
          : SpeechSegment(
              id: '${time.microsecondsSinceEpoch}_$i',
              content: parts[i],
              status: 'manual',
              createdAt: time,
            ),
  ];

  final shiftedBlocks = blocks.map((b) {
    final anchor = b.insertAfterSegmentCount < 0
        ? n
        : b.insertAfterSegmentCount.clamp(0, n);
    final after = anchor > end || (anchor == end && count > 0);
    final next = after ? anchor + delta : anchor;
    return next == b.insertAfterSegmentCount
        ? b
        : b.copyWith(insertAfterSegmentCount: next);
  }).toList();

  return SegmentRunEditResult([
    ...segments.sublist(0, start),
    ...replaced,
    ...segments.sublist(end),
  ], shiftedBlocks);
}
