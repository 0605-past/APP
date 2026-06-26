import 'package:flutter/material.dart';

import '../models/course.dart';
import '../theme/app_theme.dart';

class ChapterEditDraft {
  final String name;
  final ChapterMode mode;

  const ChapterEditDraft({required this.name, required this.mode});
}

/// 編輯章節名稱與模式
class ChapterEditSheet {
  static Future<ChapterEditDraft?> show(
    BuildContext context, {
    required CourseChapter chapter,
  }) {
    return showModalBottomSheet<ChapterEditDraft>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surfaceElevated,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => _ChapterEditSheet(chapter: chapter),
    );
  }
}

class _ChapterEditSheet extends StatefulWidget {
  final CourseChapter chapter;

  const _ChapterEditSheet({required this.chapter});

  @override
  State<_ChapterEditSheet> createState() => _ChapterEditSheetState();
}

class _ChapterEditSheetState extends State<_ChapterEditSheet> {
  late final TextEditingController _nameController;
  late ChapterMode _mode;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.chapter.name);
    _mode = widget.chapter.mode;
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  void _submit() {
    final name = _nameController.text.trim();
    if (name.isEmpty) return;
    Navigator.pop(context, ChapterEditDraft(name: name, mode: _mode));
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
          const Text(
            '編輯章節',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _nameController,
            autofocus: true,
            decoration: const InputDecoration(labelText: '章節名稱'),
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _submit(),
          ),
          const SizedBox(height: 16),
          const Text(
            '章節模式',
            style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
          ),
          const SizedBox(height: 8),
          ...ChapterMode.values.map(
            (mode) => RadioListTile<ChapterMode>(
              value: mode,
              groupValue: _mode,
              onChanged: (v) => setState(() => _mode = v!),
              title: Text(mode.label, style: const TextStyle(fontSize: 14)),
              subtitle: Text(
                mode.description,
                style: const TextStyle(fontSize: 11),
              ),
              dense: true,
              contentPadding: EdgeInsets.zero,
            ),
          ),
          const SizedBox(height: 12),
          FilledButton(onPressed: _submit, child: const Text('儲存')),
        ],
      ),
    );
  }
}
