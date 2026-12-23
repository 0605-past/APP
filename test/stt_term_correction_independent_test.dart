import 'package:flutter_test/flutter_test.dart';
import 'package:intellect_archive_app/utils/stt_term_correction.dart';

/// 獨立樣本：不重用 175/110 實驗句型，也不把答案寫進校正規則。
void main() {
  const osTerms = ['死結', '互斥', '銀行家演算法', 'Semaphore', '臨界區間'];
  const dataTerms = ['DataFrame', '清洗', '特徵值', '缺失值'];

  test('獨立：作業系統長詞錯一字仍可校正', () {
    final fixed = applySttTerminologyHints(
      '這題會考銀行家演算髮',
      terminology: osTerms,
      courseName: '作業系統',
    );
    expect(fixed, '這題會考銀行家演算法');
  });

  test('獨立：長詞校正不可留下原本錯字', () {
    final fixed = applySttTerminologyHints(
      '老師說臨界區見是這一章的重點',
      terminology: osTerms,
      courseName: '作業系統',
    );
    expect(fixed, '老師說臨界區間是這一章的重點');
  });

  test('獨立：作業系統正確長詞不被改寫', () {
    const raw = '臨界區間同一時間只能有一個行程進入';
    final fixed = applySttTerminologyHints(
      raw,
      terminology: [...osTerms, '行程'],
      courseName: '作業系統',
    );
    expect(fixed, raw);
  });

  test('獨立：巨量資料課可修自己的英文名詞', () {
    final fixed = applySttTerminologyHints(
      '先把資料讀成 DataFram',
      terminology: dataTerms,
      courseName: '巨量資料分析',
    );
    expect(fixed, contains('DataFrame'));
  });

  test('獨立：巨量資料課正確句子保持不動', () {
    const raw = '缺失值太多時先不要急著刪列';
    final fixed = applySttTerminologyHints(
      raw,
      terminology: dataTerms,
      courseName: '巨量資料分析',
    );
    expect(fixed, raw);
  });

  test('獨立：不確定的近音詞保留原文', () {
    const raw = '請把 beta frame 印出來';
    final fixed = applySttTerminologyHints(
      raw,
      terminology: dataTerms,
      courseName: '巨量資料分析',
    );
    expect(fixed.toLowerCase(), contains('beta frame'));
    expect(fixed, isNot(contains('DataFrame')));
  });
}
