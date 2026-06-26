/// 依章節狀態產生建議提問（不需額外 AI 呼叫）
List<String> buildSuggestedQuestions({
  required bool hasContent,
  String? courseName,
  String? summaryMarkdown,
}) {
  if (!hasContent) {
    final course = courseName?.trim();
    return [
      if (course != null && course.isNotEmpty) '「$course」這門課通常會教哪些主題？',
      '這個單元有哪些核心概念需要先了解？',
      '上課前我該準備什麼、注意哪些專有名詞？',
    ];
  }

  final fromSummary = _questionsFromSummary(summaryMarkdown);
  if (fromSummary.length >= 2) return fromSummary.take(3).toList();

  return const [
    '幫我整理本堂三個重點',
    '第 1 張投影片在講什麼？',
    '有哪些概念容易搞混？',
  ];
}

List<String> _questionsFromSummary(String? markdown) {
  final text = markdown?.trim();
  if (text == null || text.isEmpty) return const [];

  final lines = text.split('\n');
  final questions = <String>[];

  for (final line in lines) {
    final trimmed = line.trim();
    if (!trimmed.startsWith('-') && !trimmed.startsWith('•')) continue;
    final body = trimmed.replaceFirst(RegExp(r'^[-•]\s*'), '').trim();
    if (body.length < 6) continue;
    if (body.endsWith('？') || body.endsWith('?')) {
      questions.add(body);
    } else if (body.length <= 40) {
      questions.add('請說明：$body');
    }
    if (questions.length >= 3) break;
  }

  return questions;
}
