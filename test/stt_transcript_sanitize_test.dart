import 'package:flutter_test/flutter_test.dart';
import 'package:intellect_archive_app/utils/stt_transcript_sanitize.dart';

void main() {
  test('沒講謝謝時，單獨的謝謝幻覺會被拿掉', () {
    expect(sanitizeSttTranscript('謝謝。'), '');
    expect(sanitizeSttTranscript('謝謝謝謝謝謝'), '');
    expect(sanitizeSttTranscript('謝謝。謝謝。謝謝。'), '');
    expect(sanitizeSttTranscript('那就掰掰了謝謝觀看感謝觀看'), '那就掰掰了');
    expect(sanitizeSttTranscript('請多多'), '');
    expect(sanitizeSttTranscript('我都會想到這場課堂內容。'), '我都會想到。');
    expect(
      sanitizeSttTranscript('對，巨量資料分析。', courseName: '巨量資料分析'),
      '對。',
    );
    expect(sanitizeSttTranscript('作詞・作曲・編曲'), '');
    expect(sanitizeSttTranscript('編曲'), '');
  });

  test('句子裡真正出現的謝謝要保留', () {
    expect(sanitizeSttTranscript('謝謝老師，我們先看這頁'), '謝謝老師，我們先看這頁');
  });

  test('句尾幻覺謝謝會拿掉，前面的內容保留', () {
    expect(sanitizeSttTranscript('好，謝謝，謝謝。'), '好');
  });

  test('純句號或逗號不會寫進筆記', () {
    expect(sanitizeSttTranscript('。'), '');
    expect(sanitizeSttTranscript('，'), '');
    expect(sanitizeSttTranscript('...'), '');
  });

  test('亂碼與日文短幻覺會被拿掉', () {
    expect(sanitizeSttTranscript('競賽有拿槍\uFFFD'), '競賽有拿槍');
    expect(sanitizeSttTranscript('はい。'), '');
    expect(sanitizeSttTranscript('インカインシー'), '');
    expect(
      sanitizeSttTranscript('還是把它踢下來（趕快把它踢下來（等一下就放掉（'),
      '還是把它踢下來，趕快把它踢下來，等一下就放掉',
    );
    expect(sanitizeSttTranscript('（（（'), '');
  });

  test('同一句重複多次會收成一次', () {
    expect(
      sanitizeSttTranscript('你會不會有任何東西你會不會有任何東西你會不會有任何東西'),
      '你會不會有任何東西',
    );
    expect(
      sanitizeSttTranscript('你會不會有任何東西你會不會有'),
      '你會不會有任何東西',
    );
    expect(
      sanitizeSttTranscript('MapReduce by KingKey MapReduce by KingKey'),
      'MapReduce by KingKey',
    );
  });

  test('一般課堂句子維持原樣', () {
    expect(sanitizeSttTranscript('死結有四個條件'), '死結有四個條件');
    expect(sanitizeSttTranscript('好。'), '好。');
  });
}
