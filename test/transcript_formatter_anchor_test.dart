import 'package:flutter_test/flutter_test.dart';
import 'package:intellect_archive_app/models/note_block.dart';
import 'package:intellect_archive_app/models/speech_segment.dart';
import 'package:intellect_archive_app/utils/transcript_formatter.dart';

SpeechSegment seg(String text) => SpeechSegment(
  id: text,
  content: text,
  status: 'speech',
  createdAt: DateTime(2026),
);

NoteBlock image(String id, int anchor) => NoteBlock(
  id: id,
  type: NoteBlockType.image,
  content: '',
  insertAfterSegmentCount: anchor,
  createdAt: DateTime(2026),
);

void main() {
  final segments = [
    seg('死結的四個必要條件是'),
    seg('一互斥二佔有並等待三非搶佔四循環等待'),
    seg('作業系統完全停擺'),
    seg('同一時間只能一個行程使用'),
  ];
  final blocks = [image('img', 2)];

  test('source marks the image between its paragraphs', () {
    final source = buildFormatSource(segments, blocks);
    expect(
      source,
      '[1] 死結的四個必要條件是\n'
      '[2] 一互斥二佔有並等待三非搶佔四循環等待\n'
      '[[IMG_1]]\n'
      '[3] 作業系統完全停擺\n'
      '[4] 同一時間只能一個行程使用',
    );
  });

  test('image stays between paragraphs even when AI expands the tail', () {
    const formatted =
        '死結的四個必要條件是：\n\n'
        '1. 互斥。\n\n2. 佔有並等待。\n\n3. 非搶佔。\n\n4. 循環等待。\n\n'
        '[[IMG_1]]\n\n'
        '作業系統發生完全的停擺，死結的發生必然同時滿足四個關鍵條件。'
        '首先是互斥，系統資源在同一時間點只能被單一行程獨佔使用；'
        '接著是佔有並等待，行程一邊持有資源不放，一邊還在等待搶別人手裡的資源；'
        '第三是不可搶佔；最後是循環等待，形成一個誰也動彈不得的封閉迴圈。';

    final applied = applyFormattedTranscript(
      oldSegments: segments,
      blocks: blocks,
      formattedText: formatted,
    );

    expect(applied.segments.length, 6);
    expect(applied.blocks.single.insertAfterSegmentCount, 5);
    expect(applied.segments.any((s) => s.content.contains('IMG')), isFalse);
  });

  test('missing marker falls back to proportional remap', () {
    final applied = applyFormattedTranscript(
      oldSegments: segments,
      blocks: blocks,
      formattedText: '甲。\n\n乙。\n\n丙。\n\n丁。',
    );
    expect(applied.segments.length, 4);
    expect(
      applied.blocks.single.insertAfterSegmentCount,
      inInclusiveRange(1, 4),
    );
  });

  test('missing marker relocates by unique surrounding text', () {
    final applied = applyFormattedTranscript(
      oldSegments: segments,
      blocks: blocks,
      formattedText:
          '死結的四個必要條件是。\n\n'
          '一互斥二佔有並等待三非搶佔四循環等待。\n\n'
          '作業系統完全停擺。\n\n'
          '同一時間只能一個行程使用。',
    );
    expect(applied.blocks.single.insertAfterSegmentCount, 2);
    expect(applied.segments[1].content, contains('循環等待'));
    expect(applied.segments[2].content, contains('停擺'));
  });

  test('marker kept in the wrong place is not trusted', () {
    final applied = applyFormattedTranscript(
      oldSegments: segments,
      blocks: blocks,
      formattedText:
          '作業系統完全停擺。\n\n'
          '同一時間只能一個行程使用。\n\n'
          '[[IMG_1]]\n\n'
          '死結的四個必要條件是。\n\n'
          '一互斥二佔有並等待三非搶佔四循環等待。',
    );
    final imageAt = applied.blocks.single.insertAfterSegmentCount;
    final before = applied.segments.take(imageAt).map((s) => s.content).join();
    final after = applied.segments.skip(imageAt).map((s) => s.content).join();
    expect(before, contains('循環等待'));
    expect(after, isNot(contains('循環等待')));
    expect(imageAt, isNot(3));
  });

  test('two images on the same anchor stay together', () {
    final two = [image('img-a', 2), image('img-b', 2)];
    final source = buildFormatSource(segments, two);
    expect(source, contains('[[IMG_1]]'));
    expect(source, isNot(contains('[[IMG_2]]')));
    final applied = applyFormattedTranscript(
      oldSegments: segments,
      blocks: two,
      formattedText:
          '死結的四個必要條件是。\n\n'
          '一互斥二佔有並等待三非搶佔四循環等待。\n\n'
          '[[IMG_1]]\n\n'
          '作業系統完全停擺。\n\n'
          '同一時間只能一個行程使用。',
    );
    expect(applied.blocks.map((b) => b.insertAfterSegmentCount).toList(), [
      2,
      2,
    ]);
  });

  test('formatted paragraphs keep the original segment times', () {
    final timed = [
      for (var i = 0; i < segments.length; i++)
        segments[i].copyWith(createdAt: DateTime(2026, 12, 10, 9, i * 10)),
    ];
    final applied = applyFormattedTranscript(
      oldSegments: timed,
      blocks: blocks,
      formattedText:
          '死結的四個必要條件是：\n\n循環等待。\n\n[[IMG_1]]\n\n'
          '作業系統完全停擺。\n\n同一時間只能一個行程使用。',
    );
    expect(applied.segments.map((s) => s.createdAt.minute), [0, 10, 20, 30]);
  });

  test('local fallback formats each side of the image separately', () {
    final local = formatTranscriptLocallyWithMarkers(segments, blocks);
    final applied = applyFormattedTranscript(
      oldSegments: segments,
      blocks: blocks,
      formattedText: local,
    );
    final before = applied.segments
        .take(applied.blocks.single.insertAfterSegmentCount)
        .map((s) => s.content)
        .join();
    expect(before, contains('循環等待'));
    expect(before, isNot(contains('停擺')));
  });
}
