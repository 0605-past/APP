/// Whisper／Chrome 定稿後的保守清理：去掉幻覺「謝謝」、純標點、亂碼與句內重複。
/// 不在這裡刪除「不同事件、同一句話」的刻意重複，那一層仍由事件寫入決策處理。

final _punctOnly = RegExp(r'^[\s。．，、！？!?；;：:…·.\-—_~～（）()]+$');
final _thanksOnly = RegExp(
  r'^(?:謝謝大家|感謝大家|謝謝收看|謝謝觀看|感謝觀看|多謝|謝謝|感謝)'
  r'(?:[。．.!！…\s]*(?:謝謝大家|感謝大家|謝謝收看|謝謝觀看|感謝觀看|多謝|謝謝|感謝))*'
  r'[。．.!！…\s]*$',
);
final _kanaOnly = RegExp(r'^[\u3040-\u30ffー。．.!！\s]+$');
final _cjk = RegExp(r'[\u3400-\u9fff]');

String sanitizeSttTranscript(String text, {String? courseName}) {
  var result = text.replaceAll('\uFFFD', '').trim();
  final course = courseName?.trim() ?? '';
  if (course.isNotEmpty) {
    result = result.replaceAll('（$course）', '');
    result = result.replaceAll('($course)', '');
    result = result.replaceAll('（$course', '');
    result = result.replaceAll('($course', '');
    result = result.replaceAllMapped(
      RegExp('^(.{1,4})[，,、\\s]+${RegExp.escape(course)}[。．.!！…\\s]*\$'),
      (m) => '${m.group(1)}。',
    );
    if (RegExp('^${RegExp.escape(course)}[。．.!！…\\s]*\$').hasMatch(result)) {
      return '';
    }
  }
  if (result.isEmpty) return '';
  result = result.replaceAll(RegExp(r'[\u0000-\u0008\u000B\u000C\u000E-\u001F]'), '');
  for (final bad in [
    '謝謝觀看',
    '感謝觀看',
    '謝謝大家',
    '感謝大家',
    '謝謝收看',
    '請訂閱',
    '字幕由',
    '以下是繁體中文的大學課堂內容',
    '大學課堂內容',
    '這場課堂內容',
    '這堂課堂內容',
    '作詞・作曲・編曲',
    '作詞作曲編曲',
    '請多多指教',
  ]) {
    result = result.replaceAll(bad, '');
  }
  result = _collapseRepeats(result);
  result = _fullwidthPunct(result);
  result = _repairUnmatchedParens(result);
  result = result.replaceAll(RegExp(r'[。．]{2,}'), '。');
  result = result.replaceAll(RegExp(r'[，,]{2,}'), '，');
  result = result.replaceAll(RegExp(r'^[，,\s（(]+|[，,\s（(]+$'), '');
  const thanks =
      r'(?:謝謝大家|感謝大家|謝謝收看|謝謝觀看|感謝觀看|多謝|謝謝|感謝)(?![\u3400-\u9fffA-Za-z0-9])';
  result = result.replaceAll(RegExp('^(?:$thanks[。．.!！…\\s，,]*)+'), '');
  result = result.replaceAll(RegExp('(?:[。．.!！…\\s，,]+$thanks)+[。．.!！…\\s]*\$'), '');
  result = result.replaceAll(RegExp(r'^[，,\s（(]+|[，,\s（(]+$'), '');
  if (result.isEmpty || _punctOnly.hasMatch(result)) return '';
  if (_thanksOnly.hasMatch(result)) return '';
  if (_kanaOnly.hasMatch(result)) return '';
  if (RegExp(r'^[作詞作曲編曲・\s]+$').hasMatch(result)) return '';
  if (RegExp(r'^請多多[。．.!！…\s]*$').hasMatch(result)) return '';
  final compact = result.replaceAll(RegExp(r'\s+'), '');
  if (compact.isNotEmpty) {
    final kept = compact.runes.where((r) {
      final ch = String.fromCharCode(r);
      return _cjk.hasMatch(ch) || RegExp(r'[A-Za-z0-9]').hasMatch(ch);
    }).length;
    if (kept < (compact.length / 3).ceil().clamp(1, compact.length)) {
      return '';
    }
  }
  return result.trim();
}

String _collapseRepeats(String text) {
  var current = text;
  var previous = '';
  const gap = r'[\s。．，、！？!?；;：:…·.]*';
  while (previous != current) {
    previous = current;
    current = current.replaceAllMapped(
      RegExp('(.{2,40}?)(?:$gap\\1){2,}'),
      (m) => m.group(1)!,
    );
    current = current.replaceAllMapped(
      RegExp('(.{4,40}?)$gap\\1'),
      (m) => m.group(1)!,
    );
    current = current.replaceAll(RegExp(r'(謝謝)(?:[。．.!！\s]*謝謝)+'), '謝謝');
  }
  final maxUnit = current.length - 2 < 40 ? current.length - 2 : 40;
  for (var n = maxUnit; n >= 6; n--) {
    final unit = current.substring(0, n);
    var rest = current.substring(n);
    if (rest.isEmpty) continue;
    while (rest.startsWith(unit)) {
      rest = rest.substring(unit.length);
    }
    if (rest.isNotEmpty && unit.startsWith(rest)) {
      return unit;
    }
  }
  return current;
}

String _repairUnmatchedParens(String text) {
  var extra =
      RegExp(r'[（(]').allMatches(text).length -
      RegExp(r'[）)]').allMatches(text).length;
  if (extra <= 0) return text;
  final chars = text.split('');
  for (var i = chars.length - 1; i >= 0 && extra > 0; i--) {
    if (chars[i] == '（' || chars[i] == '(') {
      chars[i] = '，';
      extra--;
    }
  }
  return chars.join();
}

String _fullwidthPunct(String text) {
  return text.replaceAllMapped(
    RegExp(r'(?<=[\u3400-\u9fff])[,?!:;.]|[,?!:;.](?=\s*[\u3400-\u9fff])'),
    (m) {
      switch (m.group(0)) {
        case ',':
          return '，';
        case '?':
          return '？';
        case '!':
          return '！';
        case ':':
          return '：';
        case ';':
          return '；';
        case '.':
          return '。';
        default:
          return m.group(0)!;
      }
    },
  );
}
