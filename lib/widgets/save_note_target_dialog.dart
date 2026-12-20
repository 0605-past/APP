import 'package:flutter/material.dart';

import '../models/course.dart';

/// 快速筆記要存放的位置；[course] / [chapter] 為 null 代表要新建。
class SaveNoteTarget {
  final Course? course;
  final String newCourseName;
  final CourseChapter? chapter;
  final String newChapterName;

  const SaveNoteTarget({
    this.course,
    this.newCourseName = '',
    this.chapter,
    this.newChapterName = '',
  });
}

class SaveNoteTargetDialog extends StatefulWidget {
  final List<Course> courses;

  const SaveNoteTargetDialog({super.key, required this.courses});

  static Future<SaveNoteTarget?> show(
    BuildContext context, {
    required List<Course> courses,
  }) {
    return showDialog<SaveNoteTarget>(
      context: context,
      builder: (_) => SaveNoteTargetDialog(courses: courses),
    );
  }

  @override
  State<SaveNoteTargetDialog> createState() => _SaveNoteTargetDialogState();
}

class _SaveNoteTargetDialogState extends State<SaveNoteTargetDialog> {
  static const _newId = '__new__';

  late String _courseId;
  String _chapterId = _newId;
  final _courseNameController = TextEditingController();
  late final TextEditingController _chapterNameController;

  @override
  void initState() {
    super.initState();
    _courseId = widget.courses.isNotEmpty ? widget.courses.first.id : _newId;
    final now = DateTime.now();
    String two(int v) => v.toString().padLeft(2, '0');
    _chapterNameController = TextEditingController(
      text: '筆記 ${now.month}/${now.day} ${two(now.hour)}:${two(now.minute)}',
    );
  }

  @override
  void dispose() {
    _courseNameController.dispose();
    _chapterNameController.dispose();
    super.dispose();
  }

  Course? get _selectedCourse {
    for (final course in widget.courses) {
      if (course.id == _courseId) return course;
    }
    return null;
  }

  bool get _canSubmit {
    if (_courseId == _newId && _courseNameController.text.trim().isEmpty) {
      return false;
    }
    if (_chapterId == _newId && _chapterNameController.text.trim().isEmpty) {
      return false;
    }
    return true;
  }

  void _submit() {
    if (!_canSubmit) return;
    final course = _selectedCourse;
    CourseChapter? chapter;
    if (course != null && _chapterId != _newId) {
      for (final c in course.chapters) {
        if (c.id == _chapterId) chapter = c;
      }
    }
    Navigator.pop(
      context,
      SaveNoteTarget(
        course: course,
        newCourseName: _courseNameController.text.trim(),
        chapter: chapter,
        newChapterName: _chapterNameController.text.trim(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final course = _selectedCourse;
    final chapters = course?.chapters ?? const <CourseChapter>[];
    final selectedChapterExists =
        _chapterId != _newId && chapters.any((c) => c.id == _chapterId);

    return AlertDialog(
      title: const Text('儲存筆記'),
      content: SizedBox(
        width: 420,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            DropdownButtonFormField<String>(
              initialValue: _courseId,
              isExpanded: true,
              decoration: const InputDecoration(
                labelText: '課程',
                border: OutlineInputBorder(),
              ),
              items: [
                for (final c in widget.courses)
                  DropdownMenuItem(value: c.id, child: Text(c.name)),
                const DropdownMenuItem(value: _newId, child: Text('＋ 新增課程')),
              ],
              onChanged: (value) => setState(() {
                _courseId = value ?? _newId;
                _chapterId = _newId;
              }),
            ),
            if (_courseId == _newId) ...[
              const SizedBox(height: 12),
              TextField(
                controller: _courseNameController,
                autofocus: true,
                decoration: const InputDecoration(
                  labelText: '新課程名稱',
                  border: OutlineInputBorder(),
                ),
                onChanged: (_) => setState(() {}),
              ),
            ],
            const SizedBox(height: 16),
            DropdownButtonFormField<String>(
              key: ValueKey('chapter_$_courseId'),
              initialValue: selectedChapterExists ? _chapterId : _newId,
              isExpanded: true,
              decoration: const InputDecoration(
                labelText: '章節',
                border: OutlineInputBorder(),
              ),
              items: [
                const DropdownMenuItem(value: _newId, child: Text('＋ 新增章節')),
                for (final c in chapters)
                  DropdownMenuItem(value: c.id, child: Text(c.name)),
              ],
              onChanged: (value) =>
                  setState(() => _chapterId = value ?? _newId),
            ),
            const SizedBox(height: 12),
            if (_chapterId == _newId)
              TextField(
                controller: _chapterNameController,
                decoration: const InputDecoration(
                  labelText: '新章節名稱',
                  border: OutlineInputBorder(),
                ),
                onChanged: (_) => setState(() {}),
                onSubmitted: (_) => _submit(),
              )
            else
              Text(
                '筆記會接在這個章節原有內容的後面。',
                style: Theme.of(context).textTheme.bodySmall,
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('取消'),
        ),
        FilledButton(
          onPressed: _canSubmit ? _submit : null,
          child: const Text('儲存'),
        ),
      ],
    );
  }
}
