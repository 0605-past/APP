import 'text_dedupe.dart';

/// 作業系統課常見誤聽。只在課程名稱顯示為作業系統，或該正確名詞已在課程術語表時使用。
const Map<String, List<String>> _osConfusions = {
  '死結': ['使結石', '使結', '四結', '思結', '士結', '死節', '市結'],
  '互斥': ['護士系', '護斥', '戶斥', '互赤', '護赤'],
  '必要條件': ['不要條件', '標條件', '必要調件', '必要跳件'],
  '持有並等待': ['持有病等待', '持有兵等待', '持有冰等待', '持有並等得'],
  '循環等待': ['循環等得', '巡環等待', '循環登待'],
  '不可搶占': ['不可挑戰', '不可搶佔', '不可槍占'],
  '搶占': ['搶佔', '槍占', '搶站'],
  '行程': ['行成', '先行程'],
  '迴圈': ['回圈', '匯圈'],
  '臨界區': ['臨屆區', '林界區', '臨界趨'],
  '臨界區間': ['林界區間', '臨屆區間'],
  '信號量': ['訊號量', '信號糧'],
  '作業系統': ['交作業系統', '做業系統', '作業系通'],
  'Semaphore': ['semaphor', 'semaphone', 'semapore'],
  'Mutex': ['mutax', 'mutix'],
  'Deadlock': ['dead lock', 'deadlok', 'dedlock'],
};

/// 其他課程若之後整理出自己的誤聽表，加在這裡；不要把作業系統詞套過去。
const Map<String, Map<String, List<String>>> _courseConfusionTables = {};

const double _latinThreshold = 0.78;
const double _chineseThreshold = 0.74;
const double _competeGap = 0.06;

/// 用課程專有名詞保守修正 Web STT 常見誤聽。
/// 中文門檻維持 0.74、英文 0.78；不確定就保留原文。
String applySttTerminologyHints(
  String text, {
  List<String> terminology = const [],
  String? courseName,
}) {
  if (text.trim().isEmpty) return text;

  final courseHints = <String>{
    ...terminology.map((t) => t.trim()).where((t) => t.length >= 2),
    if (courseName != null && courseName.trim().length >= 2) courseName.trim(),
  };

  final confusions = _confusionTable(courseName, courseHints);
  final terms = <String>{...courseHints, ...confusions.keys}.toList()
    ..sort((a, b) => b.length.compareTo(a.length));

  if (terms.isEmpty) return text;

  var result = _applyKnownConfusions(text, terms, confusions, courseHints);
  result = _protectAndFuzzyReplace(result, terms);
  return result;
}

bool _isOsCourse(String? courseName) {
  final name = courseName?.trim() ?? '';
  if (name.isEmpty) return false;
  return name.contains('作業系統') || name.toLowerCase().contains('operating');
}

Map<String, List<String>> _confusionTable(
  String? courseName,
  Set<String> courseHints,
) {
  final table = <String, List<String>>{};
  if (_isOsCourse(courseName)) {
    table.addAll(_osConfusions);
  }
  final extra = _courseConfusionTables[courseName?.trim() ?? ''];
  if (extra != null) table.addAll(extra);

  // 課程術語表裡已有的作業系統名詞，可使用該詞自己的誤聽對照。
  for (final term in courseHints) {
    final known = _osConfusions[term];
    if (known != null) table.putIfAbsent(term, () => known);
  }
  return table;
}

String _applyKnownConfusions(
  String text,
  List<String> terms,
  Map<String, List<String>> confusions,
  Set<String> courseHints,
) {
  var result = text;
  for (final term in terms) {
    final wrongs = confusions[term];
    if (wrongs == null) continue;
    final ordered = [...wrongs]..sort((a, b) => b.length.compareTo(a.length));
    for (final wrong in ordered) {
      if (wrong.isEmpty || wrong == term) continue;
      // 過短且語意寬的誤聽，只有課程術語表明確收了正確名詞才替換。
      if (wrong.length < 3 && !courseHints.contains(term) && !_isOsSafeShort(term)) {
        continue;
      }
      result = _replaceExact(result, wrong, term);
    }
  }
  return result;
}

bool _isOsSafeShort(String term) =>
    term == '互斥' || term == '死結' || term == '迴圈' || term == '信號量' || term == '臨界區';

String _replaceExact(String text, String wrong, String term) {
  if (wrong.isEmpty || !text.contains(wrong)) return text;
  final isLatin = _isLatinTerm(term) || _isLatinTerm(wrong);
  if (!isLatin) return text.replaceAll(wrong, term);

  final buffer = StringBuffer();
  var i = 0;
  final lowerText = text.toLowerCase();
  final lowerWrong = wrong.toLowerCase();
  while (i < text.length) {
    final hit = lowerText.indexOf(lowerWrong, i);
    if (hit < 0) {
      buffer.write(text.substring(i));
      break;
    }
    if (_latinBoundaryOk(text, hit, wrong.length)) {
      buffer.write(text.substring(i, hit));
      buffer.write(term);
      i = hit + wrong.length;
    } else {
      buffer.write(text.substring(i, hit + 1));
      i = hit + 1;
    }
  }
  return buffer.toString();
}

String _protectAndFuzzyReplace(String text, List<String> terms) {
  final protected = _protectedSpans(text, terms);
  final candidates = <_Candidate>[];
  for (final term in terms) {
    candidates.addAll(_fuzzyCandidates(text, term, protected));
  }
  if (candidates.isEmpty) return text;

  candidates.sort((a, b) {
    final byScore = b.score.compareTo(a.score);
    if (byScore != 0) return byScore;
    final aGap = (a.length - a.term.length).abs();
    final bGap = (b.length - b.term.length).abs();
    if (aGap != bGap) return aGap.compareTo(bGap);
    return b.term.length.compareTo(a.term.length);
  });

  final chosen = <_Candidate>[];
  for (final cand in candidates) {
    if (chosen.any((other) => other.overlaps(cand))) continue;
    final rivals = candidates.where(
      (other) =>
          other.term != cand.term &&
          other.overlaps(cand) &&
          (cand.score - other.score).abs() < _competeGap,
    );
    if (rivals.isNotEmpty) continue;
    chosen.add(cand);
  }

  chosen.sort((a, b) => b.start.compareTo(a.start));
  var result = text;
  for (final cand in chosen) {
    result = result.substring(0, cand.start) +
        cand.term +
        result.substring(cand.start + cand.length);
  }
  return result;
}

List<_Span> _protectedSpans(String text, List<String> terms) {
  final spans = <_Span>[];
  for (final term in terms) {
    if (term.isEmpty) continue;
    final isLatin = _isLatinTerm(term);
    final hay = isLatin ? text.toLowerCase() : text;
    final needle = isLatin ? term.toLowerCase() : term;
    var from = 0;
    while (from <= hay.length - needle.length) {
      final hit = hay.indexOf(needle, from);
      if (hit < 0) break;
      if (!isLatin || _latinBoundaryOk(text, hit, term.length)) {
        spans.add(_Span(hit, hit + term.length, term.length));
      }
      from = hit + 1;
    }
  }
  return spans;
}

List<_Candidate> _fuzzyCandidates(
  String text,
  String term,
  List<_Span> protected,
) {
  if (term.length < 2) return const [];
  if (_isLatinTerm(term)
      ? text.toLowerCase().contains(term.toLowerCase())
      : text.contains(term)) {
    return const [];
  }
  final isLatin = _isLatinTerm(term);
  final compareTerm = isLatin ? _normalizeLatin(term) : term;
  final threshold = isLatin ? _latinThreshold : _chineseThreshold;
  final found = <_Candidate>[];

  final minWin = (term.length - 2).clamp(2, term.length);
  final maxWin = (term.length + 3).clamp(term.length, term.length + 4);

  for (var winLen = minWin; winLen <= maxWin; winLen++) {
    if (winLen > text.length) continue;
    for (var i = 0; i <= text.length - winLen; i++) {
      if (protected.any(
        (span) =>
            span.termLength >= term.length && span.overlaps(i, i + winLen),
      )) {
        continue;
      }
      if (isLatin && !_latinBoundaryOk(text, i, winLen)) continue;
      final slice = text.substring(i, i + winLen);
      if (slice.trim().isEmpty) continue;
      if (_isLatinTerm(slice) != isLatin && isLatin) continue;
      final compareSlice = isLatin ? _normalizeLatin(slice) : slice;
      if (compareSlice.isEmpty) continue;
      if (compareSlice == compareTerm) continue;
      final score = textSimilarityRatio(compareSlice, compareTerm);
      if (score >= threshold) {
        found.add(_Candidate(term: term, start: i, length: winLen, score: score));
      }
    }
  }
  return found;
}

bool _isLatinTerm(String term) =>
    RegExp(r'^[A-Za-z0-9\s\-().]+$').hasMatch(term);

String _normalizeLatin(String value) =>
    value.toLowerCase().replaceAll(RegExp(r'[\s\-]+'), '');

bool _latinBoundaryOk(String text, int start, int length) {
  bool isWordChar(int index) {
    if (index < 0 || index >= text.length) return false;
    final code = text.codeUnitAt(index);
    return (code >= 65 && code <= 90) ||
        (code >= 97 && code <= 122) ||
        (code >= 48 && code <= 57);
  }

  return !isWordChar(start - 1) && !isWordChar(start + length);
}

class _Span {
  final int start;
  final int end;
  final int termLength;
  const _Span(this.start, this.end, this.termLength);
  bool overlaps(int otherStart, int otherEnd) =>
      start < otherEnd && otherStart < end;
}

class _Candidate {
  final String term;
  final int start;
  final int length;
  final double score;
  const _Candidate({
    required this.term,
    required this.start,
    required this.length,
    required this.score,
  });
  bool overlaps(_Candidate other) =>
      start < other.start + other.length && other.start < start + length;
}
