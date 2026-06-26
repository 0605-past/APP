import 'package:flutter/material.dart';
import '../models/course.dart';
import '../theme/app_theme.dart';

class ChapterDraft {
  final String name;
  final ChapterMode mode;

  const ChapterDraft({required this.name, this.mode = ChapterMode.liveLecture});
}

/// 新增章節：名稱 + 使用模式
class ChapterCreateWizard {
  static Future<ChapterDraft?> show(
    BuildContext context, {
    required String courseName,
  }) {
    return showModalBottomSheet<ChapterDraft>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surfaceElevated,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => _ChapterCreateSheet(courseName: courseName),
    );
  }
}

class _ChapterCreateSheet extends StatefulWidget {
  final String courseName;

  const _ChapterCreateSheet({required this.courseName});

  @override
  State<_ChapterCreateSheet> createState() => _ChapterCreateSheetState();
}

class _ChapterCreateSheetState extends State<_ChapterCreateSheet> {
  final _nameController = TextEditingController();
  ChapterMode _mode = ChapterMode.liveLecture;

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  void _submit() {
    final name = _nameController.text.trim();
    if (name.isEmpty) return;
    Navigator.pop(context, ChapterDraft(name: name, mode: _mode));
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.viewInsetsOf(context).bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 12, 20, 20 + bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.border,
                borderRadius: BorderRadius.circular(99),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            '新增章節 · ${widget.courseName}',
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            '選擇模式後，編輯器會自動調整預設分頁與提示',
            style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _nameController,
            autofocus: true,
            decoration: const InputDecoration(
              labelText: '章節名稱 *',
              hintText: '例：1-3 Process 與 Thread',
            ),
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _submit(),
          ),
          const SizedBox(height: 16),
          const Text(
            '章節模式',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 8),
          ...ChapterMode.values.map((mode) => _ModeTile(
                mode: mode,
                selected: _mode == mode,
                onTap: () => setState(() => _mode = mode),
              )),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: _submit,
            child: const Text('建立'),
          ),
        ],
      ),
    );
  }
}

class _ModeTile extends StatelessWidget {
  final ChapterMode mode;
  final bool selected;
  final VoidCallback onTap;

  const _ModeTile({
    required this.mode,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Material(
        color: selected
            ? AppColors.accent.withValues(alpha: 0.12)
            : AppColors.surfaceCenter,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(10),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: selected
                    ? AppColors.accent.withValues(alpha: 0.5)
                    : AppColors.border,
              ),
            ),
            child: Row(
              children: [
                Icon(
                  mode.icon,
                  size: 20,
                  color: selected ? AppColors.accent : AppColors.textMuted,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        mode.label,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: selected
                              ? AppColors.textPrimary
                              : AppColors.textSecondary,
                        ),
                      ),
                      Text(
                        mode.description,
                        style: const TextStyle(
                          fontSize: 11,
                          color: AppColors.textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
                if (selected)
                  const Icon(Icons.check_circle, size: 18, color: AppColors.accent),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
