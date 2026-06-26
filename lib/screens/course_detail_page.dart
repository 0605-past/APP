import 'package:flutter/material.dart';

import '../models/course.dart';
import '../services/chapter_content_store.dart';
import '../services/course_store.dart';
import '../theme/app_theme.dart';
import '../utils/course_navigation.dart';
import '../widgets/chapter_create_wizard.dart';
import '../widgets/chapter_edit_sheet.dart';
import '../widgets/chapter_status_chip.dart';

class CourseDetailPage extends StatefulWidget {
  final String courseId;

  const CourseDetailPage({super.key, required this.courseId});

  @override
  State<CourseDetailPage> createState() => _CourseDetailPageState();
}

class _CourseDetailPageState extends State<CourseDetailPage> {
  final CourseStore _store = CourseStore.instance;

  @override
  void initState() {
    super.initState();
    _store.addListener(_onStoreChanged);
  }

  @override
  void dispose() {
    _store.removeListener(_onStoreChanged);
    super.dispose();
  }

  void _onStoreChanged() => setState(() {});

  Course? get _course => _store.findCourseById(widget.courseId);

  Future<void> _createChapter() async {
    final course = _course;
    if (course == null) return;

    final draft = await ChapterCreateWizard.show(context, courseName: course.name);
    if (draft == null) return;

    final chapter = await _store.addChapter(
      courseId: course.id,
      name: draft.name,
      mode: draft.mode,
    );

    if (chapter == null || !mounted) return;
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('已建立章節「${chapter.name}」')),
      );
      setState(() {});
    }
  }

  Future<void> _deleteChapter(CourseChapter chapter) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('刪除章節'),
        content: Text('確定刪除「${chapter.name}」？本地筆記也會清除。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('刪除', style: TextStyle(color: AppColors.recording)),
          ),
        ],
      ),
    );

    if (confirmed != true) return;
    ChapterContentStore.instance.remove(chapter.id);
    await _store.removeChapter(widget.courseId, chapter.id);
  }

  Future<void> _editChapter(CourseChapter chapter) async {
    final draft = await ChapterEditSheet.show(context, chapter: chapter);
    if (draft == null) return;

    final ok = await _store.updateChapter(
      courseId: widget.courseId,
      chapterId: chapter.id,
      name: draft.name,
      mode: draft.mode,
    );

    if (!mounted) return;
    if (ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('章節已更新')),
      );
      setState(() {});
    }
  }

  Future<void> _handleChapterMenu(
    String action,
    Course course,
    CourseChapter chapter,
  ) async {
    switch (action) {
      case 'open':
        await openChapterEditor(context, course: course, chapter: chapter);
      case 'review':
        await openChapterReview(context, course: course, chapter: chapter);
      case 'edit':
        await _editChapter(chapter);
      case 'delete':
        await _deleteChapter(chapter);
        if (mounted) setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    final course = _course;
    if (course == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('課程不存在')),
        body: const Center(child: Text('找不到此課程')),
      );
    }

    final stats = aggregateCourseStats(course);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(course.name),
            if (course.semester.isNotEmpty)
              Text(
                course.semester,
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.textSecondary,
                ),
              ),
          ],
        ),
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.surfaceElevated,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  course.description.isNotEmpty ? course.description : '尚無課程描述',
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    height: 1.45,
                  ),
                ),
                if (course.terminology.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  const Text(
                    '專有名詞',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textMuted,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: course.terminology
                        .take(8)
                        .map(
                          (term) => Chip(
                            label: Text(term, style: const TextStyle(fontSize: 11)),
                            visualDensity: VisualDensity.compact,
                            backgroundColor: AppColors.surfaceCenter,
                            side: BorderSide.none,
                          ),
                        )
                        .toList(),
                  ),
                ],
                const SizedBox(height: 10),
                Text(
                  '${stats.chapterCount} 章 · ${course.language.label}',
                  style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 18, 16, 8),
            child: Row(
              children: const [
                Text(
                  '章節列表',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: course.chapters.isEmpty
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: const [
                        Icon(
                          Icons.note_add_outlined,
                          size: 42,
                          color: AppColors.textMuted,
                        ),
                        SizedBox(height: 12),
                        Text(
                          '建立第一個章節',
                          style: TextStyle(color: AppColors.textSecondary),
                        ),
                        SizedBox(height: 4),
                        Text(
                          '點下方按鈕建立章節',
                          style: TextStyle(color: AppColors.textMuted, fontSize: 12),
                        ),
                      ],
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 100),
                    itemCount: course.chapters.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (context, index) {
                      final chapter = course.chapters[index];
                      final chapterStats = chapterStatsFor(chapter.id);
                      final updated = chapterStats.lastUpdated ?? chapter.lastEditedAt;

                      return Material(
                        color: AppColors.surfaceElevated,
                        borderRadius: BorderRadius.circular(14),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(14),
                          onTap: () => openChapterEditor(
                            context,
                            course: course,
                            chapter: chapter,
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(14),
                            child: Row(
                              children: [
                                Container(
                                  width: 42,
                                  height: 42,
                                  decoration: BoxDecoration(
                                    color: AppColors.surfaceCenter,
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Icon(
                                    chapter.mode.icon,
                                    color: AppColors.accent,
                                    size: 22,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        chapter.name,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w600,
                                          color: AppColors.textPrimary,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        chapter.mode.label,
                                        style: const TextStyle(
                                          fontSize: 11,
                                          color: AppColors.textMuted,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      ChapterStatusChip(status: chapterStats.status),
                                      const SizedBox(height: 4),
                                      ChapterStatsRow(stats: chapterStats),
                                    ],
                                  ),
                                ),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    Text(
                                      formatRelativeTime(updated),
                                      style: const TextStyle(
                                        fontSize: 11,
                                        color: AppColors.textMuted,
                                      ),
                                    ),
                                    PopupMenuButton<String>(
                                      tooltip: '章節選項',
                                      icon: const Icon(
                                        Icons.more_vert,
                                        color: AppColors.textMuted,
                                      ),
                                      onSelected: (value) => _handleChapterMenu(
                                        value,
                                        course,
                                        chapter,
                                      ),
                                      itemBuilder: (context) => [
                                        const PopupMenuItem(
                                          value: 'open',
                                          child: ListTile(
                                            leading: Icon(Icons.edit_note_outlined, size: 20),
                                            title: Text('開啟筆記'),
                                            contentPadding: EdgeInsets.zero,
                                            visualDensity: VisualDensity.compact,
                                          ),
                                        ),
                                        const PopupMenuItem(
                                          value: 'review',
                                          child: ListTile(
                                            leading: Icon(Icons.quiz_outlined, size: 20),
                                            title: Text('複習測驗'),
                                            subtitle: Text(
                                              '依筆記出題並 AI 批改',
                                              style: TextStyle(fontSize: 11),
                                            ),
                                            contentPadding: EdgeInsets.zero,
                                            visualDensity: VisualDensity.compact,
                                          ),
                                        ),
                                        const PopupMenuDivider(),
                                        const PopupMenuItem(
                                          value: 'edit',
                                          child: ListTile(
                                            leading: Icon(Icons.drive_file_rename_outline, size: 20),
                                            title: Text('編輯章節'),
                                            contentPadding: EdgeInsets.zero,
                                            visualDensity: VisualDensity.compact,
                                          ),
                                        ),
                                        const PopupMenuItem(
                                          value: 'delete',
                                          child: ListTile(
                                            leading: Icon(
                                              Icons.delete_outline,
                                              size: 20,
                                              color: AppColors.recording,
                                            ),
                                            title: Text(
                                              '刪除章節',
                                              style: TextStyle(color: AppColors.recording),
                                            ),
                                            contentPadding: EdgeInsets.zero,
                                            visualDensity: VisualDensity.compact,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _createChapter,
        icon: const Icon(Icons.add),
        label: const Text('新增章節'),
      ),
    );
  }
}
