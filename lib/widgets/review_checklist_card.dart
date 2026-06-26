import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

/// 從摘要「複習建議」解析的可勾選清單（本機狀態，不寫入雲端）
class ReviewChecklistCard extends StatefulWidget {
  final List<String> items;

  const ReviewChecklistCard({super.key, required this.items});

  @override
  State<ReviewChecklistCard> createState() => _ReviewChecklistCardState();
}

class _ReviewChecklistCardState extends State<ReviewChecklistCard> {
  final Set<int> _checked = {};

  @override
  Widget build(BuildContext context) {
    if (widget.items.isEmpty) return const SizedBox.shrink();

    final done = _checked.length;
    return Container(
      margin: const EdgeInsets.only(top: 20),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.accentTeal.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.accentTeal.withValues(alpha: 0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.checklist_rtl, size: 18, color: AppColors.accentTeal),
              const SizedBox(width: 8),
              const Text(
                '複習清單',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                ),
              ),
              const Spacer(),
              Text(
                '$done / ${widget.items.length}',
                style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ...List.generate(widget.items.length, (i) {
            return CheckboxListTile(
              value: _checked.contains(i),
              onChanged: (v) {
                setState(() {
                  if (v == true) {
                    _checked.add(i);
                  } else {
                    _checked.remove(i);
                  }
                });
              },
              dense: true,
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              title: Text(
                widget.items[i],
                style: const TextStyle(fontSize: 13, height: 1.4),
              ),
            );
          }),
        ],
      ),
    );
  }
}
