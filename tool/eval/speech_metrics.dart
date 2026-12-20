// 語音實驗指標計算。不錄音、不上傳。
// 用法：
//   dart run tool/eval/speech_metrics.dart --record path/to/record.json
//   dart run tool/eval/speech_metrics.dart --self-check
//
// record.json 最少需要：
//   reference: 參考稿
//   hypothesis: 實際逐字稿
//   referenceSentences: 參考句陣列（可省略，則依句號切開）
//   hypothesisSegments: 實際段落陣列（可省略，則整份當一段）

import 'dart:convert';
import 'dart:io';

class EditCounts {
  final int substitutions;
  final int deletions;
  final int insertions;
  final int distance;
  final int refLength;

  const EditCounts({
    required this.substitutions,
    required this.deletions,
    required this.insertions,
    required this.distance,
    required this.refLength,
  });

  double get cer => refLength == 0 ? 0 : distance / refLength;
}

String normalizeSpeechText(String input) {
  final noSpace = input.replaceAll(RegExp(r'\s+'), '');
  final noPunct = noSpace.replaceAll(
    RegExp(r'[，。；、！？!?：:「」『』（）()\[\]【】《》…—\-_,.]'),
    '',
  );
  return noPunct.toLowerCase();
}

EditCounts editCounts(String reference, String hypothesis) {
  final a = normalizeSpeechText(reference);
  final b = normalizeSpeechText(hypothesis);
  final n = a.length;
  final m = b.length;
  final dp = List.generate(n + 1, (_) => List<int>.filled(m + 1, 0));
  final op = List.generate(n + 1, (_) => List<String>.filled(m + 1, ''));
  for (var i = 1; i <= n; i++) {
    dp[i][0] = i;
    op[i][0] = 'D';
  }
  for (var j = 1; j <= m; j++) {
    dp[0][j] = j;
    op[0][j] = 'I';
  }
  for (var i = 1; i <= n; i++) {
    for (var j = 1; j <= m; j++) {
      final same = a[i - 1] == b[j - 1];
      final sub = dp[i - 1][j - 1] + (same ? 0 : 1);
      final del = dp[i - 1][j] + 1;
      final ins = dp[i][j - 1] + 1;
      if (sub <= del && sub <= ins) {
        dp[i][j] = sub;
        op[i][j] = same ? 'M' : 'S';
      } else if (del <= ins) {
        dp[i][j] = del;
        op[i][j] = 'D';
      } else {
        dp[i][j] = ins;
        op[i][j] = 'I';
      }
    }
  }
  var i = n;
  var j = m;
  var substitutions = 0;
  var deletions = 0;
  var insertions = 0;
  while (i > 0 || j > 0) {
    final step = op[i][j];
    if (step == 'M' || step == 'S') {
      if (step == 'S') substitutions++;
      i--;
      j--;
    } else if (step == 'D') {
      deletions++;
      i--;
    } else {
      insertions++;
      j--;
    }
  }
  return EditCounts(
    substitutions: substitutions,
    deletions: deletions,
    insertions: insertions,
    distance: dp[n][m],
    refLength: n,
  );
}

List<String> splitSentences(String text) {
  return text
      .split(RegExp(r'[。！？!?]'))
      .map((s) => s.trim())
      .where((s) => s.isNotEmpty)
      .toList();
}

class SentenceMatch {
  final String reference;
  final String? hypothesis;
  final String status;

  const SentenceMatch({
    required this.reference,
    required this.hypothesis,
    required this.status,
  });
}

/// 依序匹配。同一段假設文字只能配給一句參考句。
List<SentenceMatch> matchSentencesSequentially(
  List<String> references,
  List<String> hypotheses,
) {
  final used = List<bool>.filled(hypotheses.length, false);
  final matches = <SentenceMatch>[];
  var cursor = 0;
  for (final reference in references) {
    final refNorm = normalizeSpeechText(reference);
    var found = -1;
    var partial = -1;
    for (var i = cursor; i < hypotheses.length; i++) {
      if (used[i]) continue;
      final hypNorm = normalizeSpeechText(hypotheses[i]);
      if (hypNorm.isEmpty) continue;
      if (hypNorm == refNorm || hypNorm.contains(refNorm)) {
        found = i;
        break;
      }
      if (refNorm.contains(hypNorm) && hypNorm.length >= (refNorm.length * 0.5)) {
        partial = i;
        break;
      }
    }
    if (found >= 0) {
      used[found] = true;
      cursor = found + 1;
      final exact = normalizeSpeechText(hypotheses[found]) == refNorm;
      matches.add(
        SentenceMatch(
          reference: reference,
          hypothesis: hypotheses[found],
          status: exact ? 'correct' : 'partial',
        ),
      );
    } else if (partial >= 0) {
      used[partial] = true;
      cursor = partial + 1;
      matches.add(
        SentenceMatch(
          reference: reference,
          hypothesis: hypotheses[partial],
          status: 'partial',
        ),
      );
    } else {
      matches.add(
        SentenceMatch(reference: reference, hypothesis: null, status: 'miss'),
      );
    }
  }
  return matches;
}

Map<String, Object?> scoreRecord(Map<String, dynamic> record) {
  final reference = '${record['reference'] ?? ''}';
  final hypothesis = '${record['hypothesis'] ?? ''}';
  final refs = (record['referenceSentences'] as List?)
          ?.map((e) => '$e')
          .where((e) => e.trim().isNotEmpty)
          .toList() ??
      splitSentences(reference);
  final hyps = (record['hypothesisSegments'] as List?)
          ?.map((e) => '$e')
          .where((e) => e.trim().isNotEmpty)
          .toList() ??
      (hypothesis.trim().isEmpty ? <String>[] : [hypothesis]);
  final counts = editCounts(reference, hypothesis);
  final sentences = matchSentencesSequentially(refs, hyps);
  final miss = sentences.where((s) => s.status == 'miss').length;
  final partial = sentences.where((s) => s.status == 'partial').length;
  final correct = sentences.where((s) => s.status == 'correct').length;
  final spoken = '${record['spokenNote'] ?? ''}'.trim();
  return {
    'cer': counts.cer,
    'substitutions': counts.substitutions,
    'deletions': counts.deletions,
    'insertions': counts.insertions,
    'distance': counts.distance,
    'referenceChars': counts.refLength,
    'sentenceCount': sentences.length,
    'completeMissRate': sentences.isEmpty ? 0 : miss / sentences.length,
    'partialMissRate': sentences.isEmpty ? 0 : partial / sentences.length,
    'sentenceCorrectRate': sentences.isEmpty ? 0 : correct / sentences.length,
    'previewLatencyMs': record['previewLatencyMs'],
    'segmentFinalLatencyMs': record['segmentFinalLatencyMs'],
    'endFinalLatencyMs': record['endFinalLatencyMs'],
    'spokenDeviation': spoken.isEmpty ? null : spoken,
    'sentences': [
      for (final item in sentences)
        {
          'reference': item.reference,
          'hypothesis': item.hypothesis,
          'status': item.status,
        },
    ],
  };
}

void _selfCheck() {
  final same = editCounts('死結有四個條件。', '死結有四個條件');
  if (same.distance != 0) {
    throw StateError('相同句子 CER 應為 0');
  }
  final changed = editCounts('死結有四個條件', '死結有五個條件');
  if (changed.substitutions != 1 || changed.distance != 1) {
    throw StateError('單字替換應記 1 次替換');
  }
  final matched = matchSentencesSequentially(
    ['我們先看第一個例子', '我們先看第二個例子'],
    ['我們先看第一個例子', '我們先看第二個例子'],
  );
  if (matched.any((item) => item.status != 'correct')) {
    throw StateError('依序匹配應讓兩句都正確');
  }
  final reused = matchSentencesSequentially(
    ['請記住互斥', '請記住互斥'],
    ['請記住互斥'],
  );
  if (reused[0].status != 'correct' || reused[1].status != 'miss') {
    throw StateError('同一段文字不可重複匹配兩句參考句');
  }
  stdout.writeln('self-check passed');
}

void main(List<String> args) {
  if (args.contains('--self-check')) {
    _selfCheck();
    return;
  }
  final recordIndex = args.indexOf('--record');
  if (recordIndex < 0 || recordIndex + 1 >= args.length) {
    stderr.writeln(
      '用法: dart run tool/eval/speech_metrics.dart --record record.json',
    );
    exitCode = 2;
    return;
  }
  final path = args[recordIndex + 1];
  final record = jsonDecode(File(path).readAsStringSync()) as Map<String, dynamic>;
  final scored = scoreRecord(record);
  stdout.writeln(const JsonEncoder.withIndent('  ').convert(scored));
}
