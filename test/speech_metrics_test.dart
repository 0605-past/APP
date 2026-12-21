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

  test('一句參考稿可對應多個辨識段落', () {
    final matched = matchSentencesSequentially(
      ['死結有四個條件'],
      ['死結有', '四個條件'],
    );
    expect(matched.single.status, 'splitCorrect');
  });

  test('多句參考稿併成一段時後句記為合併遺漏', () {
    final matched = matchSentencesSequentially(
      ['先看互斥', '再看循環等待'],
      ['先看互斥再看循環等待'],
    );
    expect(matched[0].status, 'partial');
    expect(matched[1].status, 'mergedMiss');
  });

  test('否定詞錯誤計入替換', () {
    final counts = editCounts('死結可以預防', '死結不可以預防');
    expect(counts.insertions, 1);
    expect(counts.distance, 1);
  });

  test('數字錯誤計入替換', () {
    final counts = editCounts('存貨週轉率是三次', '存貨週轉率是五次');
    expect(counts.substitutions, 1);
  });

  test('完全漏句與部分遺漏分開記錄', () {
    final missed = matchSentencesSequentially(
      ['先看互斥', '再看循環等待'],
      ['先看互斥'],
    );
    expect(missed[1].status, 'miss');
    final partial = matchSentencesSequentially(
      ['死結有四個必要條件'],
      ['死結有四個'],
    );
    expect(partial.single.status, 'partial');
  });

  test('空白輸出全部漏句且保留原文', () {
    final scored = scoreRecord({
      'reference': '死結有四個條件。',
      'hypothesis': '',
      'hypothesisSegments': <String>[],
    });
    expect(scored['status'], 'scored');
    expect(scored['rawHypothesis'], '');
    expect(scored['completeMissRate'], 1);
    expect(scored['deletions'], greaterThan(0));
  });

  test('未轉換的簡繁差異不會被當成相同', () {
    final counts = editCounts('軟體工程', '软件工程');
    expect(counts.distance, greaterThan(0));
  });

  test('朗讀與原稿不同且未修正參考稿時不計分', () {
    final scored = scoreRecord({
      'reference': '死結有四個條件。',
      'hypothesis': '死結有五個條件。',
      'spokenDiffersFromScript': true,
      'spokenNote': '實際讀成五個',
    });
    expect(scored['status'], 'needsHumanReferenceReview');
  });
}
