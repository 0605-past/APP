/// 粗略判斷文字是否含 Markdown 語法（供筆記預覽切換）
bool looksLikeMarkdown(String text) {
  final t = text.trim();
  if (t.isEmpty) return false;

  // 標題、程式碼區塊、粗體等任一即視為 Markdown
  if (RegExp(r'^#{1,6}\s+\S', multiLine: true).hasMatch(t)) return true;
  if (t.contains('```')) return true;
  if (RegExp(r'\*\*[^*\n]{1,}\*\*').hasMatch(t)) return true;
  if (RegExp(r'^\s*[-*+]\s+\S', multiLine: true).hasMatch(t)) return true;
  if (RegExp(r'^\s*\d+\.\s+\S', multiLine: true).hasMatch(t)) return true;
  if (RegExp(r'`[^`\n]+`').hasMatch(t)) return true;

  return false;
}

bool notebookHasMarkdown({
  required String noteText,
  List<String> segmentTexts = const [],
}) {
  if (looksLikeMarkdown(noteText)) return true;
  for (final s in segmentTexts) {
    if (looksLikeMarkdown(s)) return true;
  }
  return false;
}
