import 'chat_source.dart';

/// chat-with-chapter webhook 結構化回應
class ChapterQuestionResult {
  final String answer;
  final List<ChatSource> sources;

  const ChapterQuestionResult({
    required this.answer,
    this.sources = const [],
  });
}
