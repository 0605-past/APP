/// 從摘要 Markdown 擷取「複習建議」清單項目
List<String> parseReviewChecklist(String? markdown) {
  final text = markdown?.trim();
  if (text == null || text.isEmpty) return const [];

  final lower = text.toLowerCase();
  final markers = ['## 複習建議', '## 复习建议', '## Review'];
  var start = -1;
  for (final marker in markers) {
    final idx = lower.indexOf(marker.toLowerCase());
    if (idx >= 0) {
      start = idx + marker.length;
      break;
    }
  }
  if (start < 0) return const [];

  final rest = text.substring(start);
  final nextHeading = RegExp(r'\n##\s+').firstMatch(rest);
  final section = nextHeading == null
      ? rest
      : rest.substring(0, nextHeading.start);

  final items = <String>[];
  for (final line in section.split('\n')) {
    final trimmed = line.trim();
    if (trimmed.isEmpty) continue;
    if (!trimmed.startsWith('-') &&
        !trimmed.startsWith('•') &&
        !RegExp(r'^\d+\.').hasMatch(trimmed)) {
      continue;
    }
    final body = trimmed
        .replaceFirst(RegExp(r'^[-•]\s*'), '')
        .replaceFirst(RegExp(r'^\d+\.\s*'), '')
        .trim();
    if (body.length >= 4) items.add(body);
  }
  return items;
}
