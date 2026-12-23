import 'package:flutter_test/flutter_test.dart';
import 'package:intellect_archive_app/utils/stt_term_correction.dart';

void main() {
  test('作業系統課可用誤聽對照修正短詞，且不靠降低門檻', () {
    String fix(String s) => applySttTerminologyHints(
          s,
          terminology: const ['死結', '互斥', '必要條件', '持有並等待', '不可搶占'],
          courseName: '作業系統',
        );
    expect(fix('首先第一個是護士系'), '首先第一個是互斥');
    expect(fix('是哪四個標條件呢'), contains('必要條件'));
    expect(fix('第二個是持有病等待'), '第二個是持有並等待');
    expect(fix('第三次不可挑戰除非持有者自願釋放'), contains('不可搶占'));
  });

  test('沒有課程名詞時，不把一般「挑戰」誤改成搶占', () {
    final fixed = applySttTerminologyHints(
      '這次挑戰很難',
      terminology: const [],
      courseName: '國文',
    );
    expect(fixed, contains('挑戰'));
    expect(fixed, isNot(contains('搶占')));
  });

  test('非作業系統課不套用作業系統誤聽表', () {
    final fixed = applySttTerminologyHints(
      '首先第一個是護士系',
      terminology: const ['DataFrame', '清洗'],
      courseName: '巨量資料分析',
    );
    expect(fixed, contains('護士系'));
    expect(fixed, isNot(contains('互斥')));
  });

  test('英文專有名詞小錯可校正', () {
    final fixed = applySttTerminologyHints(
      '使用 semaphor 控制',
      terminology: const ['Semaphore'],
      courseName: '作業系統',
    );
    expect(fixed, contains('Semaphore'));
  });

  test('已正確出現的術語保持不動', () {
    const raw = '排程演算法決定下一個要執行的是哪一個行程';
    final fixed = applySttTerminologyHints(
      raw,
      terminology: const ['行程', '執行緒', '排程演算法'],
    );
    expect(fixed, raw);
  });

  test('正確句子裡的分頁錯誤不可改成分頁表', () {
    const raw = '如果要存取的頁面不在記憶體裡就會發生分頁錯誤';
    final fixed = applySttTerminologyHints(
      raw,
      terminology: const ['分頁表', '虛擬記憶體'],
    );
    expect(fixed, raw);
  });

  test('英文比對要守單字邊界', () {
    final fixed = applySttTerminologyHints(
      '請先建立 DataFrame 再清理',
      terminology: const ['Frame'],
    );
    expect(fixed, contains('DataFrame'));
    expect(
      applySttTerminologyHints(
        'HTTP 狀態碼不是重點',
        terminology: const ['TCP'],
      ),
      'HTTP 狀態碼不是重點',
    );
  });

  test('兩個候選太接近時保留原文', () {
    const raw = '今天先看 alpho';
    final fixed = applySttTerminologyHints(
      raw,
      terminology: const ['alpha', 'alphi'],
    );
    expect(fixed, raw);
  });
}
