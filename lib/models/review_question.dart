/// 複習測驗題目類型
enum ReviewQuestionType {
  terminology('terminology', '專有名詞'),
  concept('concept', '觀念理解'),
  calculation('calculation', '計算推導'),
  shortAnswer('short_answer', '簡答');

  const ReviewQuestionType(this.apiValue, this.label);
  final String apiValue;
  final String label;

  static ReviewQuestionType fromApi(String? value) {
    return ReviewQuestionType.values.firstWhere(
      (t) => t.apiValue == value,
      orElse: () => ReviewQuestionType.shortAnswer,
    );
  }
}

class ReviewQuestion {
  final String id;
  final ReviewQuestionType type;
  final String typeLabel;
  final String prompt;
  final String? hint;

  const ReviewQuestion({
    required this.id,
    required this.type,
    required this.typeLabel,
    required this.prompt,
    this.hint,
  });

  factory ReviewQuestion.fromJson(Map<String, dynamic> json) {
    final type = ReviewQuestionType.fromApi(json['type'] as String?);
    return ReviewQuestion(
      id: (json['id'] as String?)?.trim().isNotEmpty == true
          ? json['id'] as String
          : DateTime.now().microsecondsSinceEpoch.toString(),
      type: type,
      typeLabel: (json['type_label'] as String?)?.trim().isNotEmpty == true
          ? json['type_label'] as String
          : type.label,
      prompt: (json['prompt'] as String? ?? '').trim(),
      hint: (json['hint'] as String?)?.trim(),
    );
  }
}

class ReviewCheckResult {
  final int score;
  final bool understood;
  final String feedback;
  final List<String> gaps;
  final String explanation;

  const ReviewCheckResult({
    required this.score,
    required this.understood,
    required this.feedback,
    this.gaps = const [],
    required this.explanation,
  });

  factory ReviewCheckResult.fromJson(Map<String, dynamic> json) {
    final rawGaps = json['gaps'];
    return ReviewCheckResult(
      score: _readInt(json['score']) ?? 0,
      understood: json['understood'] == true,
      feedback: (json['feedback'] as String? ?? '').trim(),
      gaps: rawGaps is List
          ? rawGaps.map((e) => e.toString()).where((s) => s.isNotEmpty).toList()
          : const [],
      explanation: (json['explanation'] as String? ?? '').trim(),
    );
  }

  static int? _readInt(dynamic value) {
    if (value is int) return value;
    if (value is double) return value.round();
    if (value is String) return int.tryParse(value);
    return null;
  }
}
