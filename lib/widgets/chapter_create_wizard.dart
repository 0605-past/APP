import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

class ChapterDraft {
  final String name;

  const ChapterDraft({required this.name});
}

/// 新增章節（僅名稱，直接進入筆記編輯介面）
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

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  void _submit() {
    final name = _nameController.text.trim();
    if (name.isEmpty) return;
    Navigator.pop(context, ChapterDraft(name: name));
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
            '建立後可在章節列表中點擊進入',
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
          FilledButton(
            onPressed: _submit,
            child: const Text('建立'),
          ),
        ],
      ),
    );
  }
}
