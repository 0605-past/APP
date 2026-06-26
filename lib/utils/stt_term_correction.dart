import 'text_dedupe.dart';

/// 用課程專有名詞保守修正 Web STT 常見誤聽（例如「交作業系統」→「作業系統」）
String applySttTerminologyHints(
  String text, {
  List<String> terminology = const [],
  String? courseName,
}) {
  final hints = <String>{
    ...terminology.map((t) => t.trim()).where((t) => t.length >= 2),
    if (courseName != null && courseName.trim().length >= 2) courseName.trim(),
  }.toList()
    ..sort((a, b) => b.length.compareTo(a.length));

  if (hints.isEmpty || text.trim().isEmpty) return text;

  var result = text;
  for (final term in hints) {
    result = _replaceClosestSubstring(result, term);
  }
  return result;
}

String _replaceClosestSubstring(String text, String term) {
  if (text.contains(term)) return text;

  final isLatin = RegExp(r'^[A-Za-z0-9\s\-().]+$').hasMatch(term);
  final compareTerm = isLatin ? term.toLowerCase() : term;

  var bestStart = -1;
  var bestLength = 0;
  var bestScore = 0.0;

  final minWin = (term.length - 2).clamp(2, term.length);
  final maxWin = (term.length + 3).clamp(term.length, term.length + 4);

  for (var winLen = minWin; winLen <= maxWin; winLen++) {
    if (winLen > text.length) continue;
    for (var i = 0; i <= text.length - winLen; i++) {
      final slice = text.substring(i, i + winLen);
      final compareSlice = isLatin ? slice.toLowerCase() : slice;
      final score = textSimilarityRatio(compareSlice, compareTerm);
      final threshold = isLatin ? 0.78 : 0.74;
      if (score >= threshold && score > bestScore) {
        bestScore = score;
        bestStart = i;
        bestLength = winLen;
      }
    }
  }

  if (bestStart < 0) return text;
  return text.substring(0, bestStart) +
      term +
      text.substring(bestStart + bestLength);
}
