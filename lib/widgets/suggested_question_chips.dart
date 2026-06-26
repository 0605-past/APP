import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

/// 建議提問 chips（點擊填入或送出）
class SuggestedQuestionChips extends StatelessWidget {
  final List<String> questions;
  final ValueChanged<String> onSelected;
  final bool enabled;

  const SuggestedQuestionChips({
    super.key,
    required this.questions,
    required this.onSelected,
    this.enabled = true,
  });

  @override
  Widget build(BuildContext context) {
    if (questions.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '建議提問',
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: AppColors.textMuted.withValues(alpha: 0.95),
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: questions.map((q) {
            return ActionChip(
              label: Text(
                q,
                style: const TextStyle(fontSize: 11, height: 1.3),
              ),
              onPressed: enabled ? () => onSelected(q) : null,
              backgroundColor: AppColors.surfaceElevated,
              side: BorderSide(color: AppColors.accentTeal.withValues(alpha: 0.35)),
              labelStyle: const TextStyle(color: AppColors.textSecondary),
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 0),
            );
          }).toList(),
        ),
      ],
    );
  }
}
