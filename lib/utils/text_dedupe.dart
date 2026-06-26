/// 判斷兩段文字是否實質重複（語音辨識修正 / 重複提交）
bool isNearDuplicateText(String a, String b) {
  final x = a.trim();
  final y = b.trim();
  if (x.isEmpty || y.isEmpty) return false;
  if (x == y) return true;

  if (x.contains(y) || y.contains(x)) {
    final shorter = x.length < y.length ? x.length : y.length;
    final longer = x.length > y.length ? x.length : y.length;
    if (longer > 0 && shorter / longer >= 0.65) return true;
  }

  final minLen = x.length < y.length ? x.length : y.length;
  if (minLen < 4) return false;

  var prefix = 0;
  while (prefix < minLen && x[prefix] == y[prefix]) {
    prefix++;
  }
  return prefix >= minLen * 0.82;
}

/// Web STT 對同一句的反覆修正（前段相同、中段用詞微調、長度相近）
bool isLikelySttRevision(String a, String b) {
  final x = a.trim();
  final y = b.trim();
  if (x.isEmpty || y.isEmpty) return false;
  if (x == y) return true;
  if (isNearDuplicateText(x, y)) return true;

  final minLen = x.length < y.length ? x.length : y.length;
  final maxLen = x.length > y.length ? x.length : y.length;
  if (minLen < 6) return false;
  if (maxLen > 0 && minLen / maxLen < 0.65) return false;

  var prefix = 0;
  while (prefix < minLen && x[prefix] == y[prefix]) {
    prefix++;
  }
  if (prefix < 5) return false;

  return textSimilarityRatio(x, y) >= 0.68;
}

/// 0.0 ~ 1.0，1.0 表示完全相同
double textSimilarityRatio(String a, String b) {
  if (a == b) return 1.0;
  final maxLen = a.length > b.length ? a.length : b.length;
  if (maxLen == 0) return 1.0;
  return 1.0 - _levenshteinDistance(a, b) / maxLen;
}

int _levenshteinDistance(String a, String b) {
  if (a == b) return 0;
  if (a.isEmpty) return b.length;
  if (b.isEmpty) return a.length;

  final m = a.length;
  final n = b.length;
  var previous = List<int>.generate(n + 1, (j) => j);
  var current = List<int>.filled(n + 1, 0);

  for (var i = 1; i <= m; i++) {
    current[0] = i;
    for (var j = 1; j <= n; j++) {
      final cost = a.codeUnitAt(i - 1) == b.codeUnitAt(j - 1) ? 0 : 1;
      current[j] = _min3(
        current[j - 1] + 1,
        previous[j] + 1,
        previous[j - 1] + cost,
      );
    }
    final swap = previous;
    previous = current;
    current = swap;
  }

  return previous[n];
}

int _min3(int a, int b, int c) {
  if (a <= b && a <= c) return a;
  if (b <= a && b <= c) return b;
  return c;
}

/// STT 修正時保留較完整的一版（避免較短的錯誤覆蓋較長的正確句）
String pickPreferredSttHypothesis(String earlier, String later) {
  final a = earlier.trim();
  final b = later.trim();
  if (a.isEmpty) return b;
  if (b.isEmpty) return a;
  if (b.length >= a.length + 3) return b;
  if (a.length >= b.length + 3) return a;
  return a.length >= b.length ? a : b;
}
