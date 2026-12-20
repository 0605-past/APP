import 'package:flutter_test/flutter_test.dart';

import '../tool/eval/speech_metrics.dart';

void main() {
  test('相同正規化文字 CER 為 0', () {
    final counts = editCounts('死結有四個條件。', '死結有四個條件');
    expect(counts.distance, 0);
    expect(counts.cer, 0);
  });

  test('單字替換會計入 substitutions', () {
    final counts = editCounts('死結有四個條件', '死結有五個條件');
    expect(counts.substitutions, 1);
    expect(counts.deletions, 0);
    expect(counts.insertions, 0);
  });

  test('同一段文字不可重複匹配兩句參考句', () {
    final matched = matchSentencesSequentially(
      ['請記住互斥', '請記住互斥'],
      ['請記住互斥'],
    );
    expect(matched[0].status, 'correct');
    expect(matched[1].status, 'miss');
  });
}
