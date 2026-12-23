import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../models/course.dart';
import '../services/auth_service.dart';
import '../services/course_store.dart';
import '../services/logout_service.dart';
import '../services/recent_session_store.dart';
import '../theme/app_theme.dart';
import '../utils/course_navigation.dart';
import '../utils/web_port_hint.dart';
import '../widgets/course_create_wizard.dart';
import 'course_detail_page.dart';
import 'editor_screen.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final CourseStore _store = CourseStore.instance;
  final RecentSessionStore _recentStore = RecentSessionStore.instance;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _store.addListener(_onStoreChanged);
    _bootstrap();
  }

  Future<void> _bootstrap() async {
    try {
      await _store.ensureLoaded().timeout(const Duration(seconds: 8));
      await _recentStore.load().timeout(const Duration(seconds: 3));
      // 本機「繼續上課」若不屬於目前帳號的課程，清掉（避免上一帳號殘留）
      final recent = _recentStore.session;
      if (recent != null && _store.findCourseById(recent.courseId) == null) {
        await _recentStore.clear();
      }
      if (_store.restoredFromCloud && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('已從雲端載入你的課程'),
          ),
        );
        _store.clearRestoredFromCloudFlag();
      }
    } catch (e, st) {
      debugPrint('HomePage bootstrap error: $e\n$st');
    } finally {
      if (mounted) setState(() => _loading = false);
      if (mounted) showWebPortHintIfNeeded(context);
    }
  }

  @override
  void dispose() {
    _store.removeListener(_onStoreChanged);
    super.dispose();
  }

  void _onStoreChanged() => setState(() {});

  Future<void> _createCourse() async {
    final draft = await CourseCreateWizard.show(context);
    if (draft == null) return;

    final course = await _store.addCourse(
      name: draft.name,
      description: draft.description,
      semester: draft.semester,
      language: draft.language,
      terminology: draft.terminology,
    );

    if (!mounted) return;
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => CourseDetailPage(courseId: course.id)),
    );
  }

  Future<void> _continueSession() async {
    final session = _recentStore.session;
    if (session == null) return;

    final course = _store.findCourseById(session.courseId);
    CourseChapter? chapter;
    if (course != null) {
      for (final c in course.chapters) {
        if (c.id == session.chapterId) {
          chapter = c;
          break;
        }
      }
    }

    if (course == null || chapter == null) {
      await _recentStore.clear();
      setState(() {});
      return;
    }

    await openChapterEditor(context, course: course, chapter: chapter);
    if (mounted) setState(() {});
  }

  void _openCourse(Course course) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => CourseDetailPage(courseId: course.id)),
    );
  }

  void _showEditCourseDialog(int index) {
    final course = _store.courses[index];
    final nameController = TextEditingController(text: course.name);
    final descController = TextEditingController(text: course.description);
    final semesterController = TextEditingController(text: course.semester);
    final termsController = TextEditingController(text: course.terminology.join('\n'));

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('編輯課程'),
        content: SingleChildScrollView(
          padding: const EdgeInsets.only(top: 10),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameController,
                decoration: const InputDecoration(labelText: '課程名稱'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: semesterController,
                decoration: const InputDecoration(labelText: '學期'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: descController,
                decoration: const InputDecoration(labelText: '描述'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: termsController,
                maxLines: 4,
                decoration: const InputDecoration(
                  labelText: '專有名詞（每行一個）',
                ),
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
            onPressed: () async {
              final terms = termsController.text
                  .split('\n')
                  .map((e) => e.trim())
                  .where((e) => e.isNotEmpty)
                  .toList();
              await _store.updateCourse(
                index,
                course.copyWith(
                  name: nameController.text.trim(),
                  description: descController.text.trim(),
                  semester: semesterController.text.trim(),
                  terminology: terms,
                ),
              );
              if (context.mounted) Navigator.pop(context);
            },
            child: const Text('儲存'),
          ),
        ],
      ),
    );
  }

  void _confirmDelete(int index) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('刪除課程'),
        content: Text('確定刪除「${_store.courses[index].name}」？'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () async {
              await _store.removeCourseAt(index);
              if (context.mounted) Navigator.pop(context);
            },
            child: const Text('刪除', style: TextStyle(color: AppColors.recording)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator(color: AppColors.accent)),
      );
    }

    final courses = _store.courses;
    final recent = _recentStore.session;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('智慧課堂筆記'),
        actions: [
          if (AuthService.instance.email != null)
            Center(
              child: Padding(
                padding: const EdgeInsets.only(right: 4),
                child: Text(
                  AuthService.instance.email!,
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.textMuted,
                  ),
                ),
              ),
            ),
          IconButton(
            tooltip: '筆記',
            icon: const Icon(Icons.edit_note_outlined),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const SpeechEditorScreen(quickNote: true),
                ),
              );
            },
          ),
          IconButton(
            tooltip: '登出',
            icon: const Icon(Icons.logout),
            onPressed: () async {
              await LogoutService.confirmAndSignOut(context);
            },
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 100),
        children: [
          if (recent != null) ...[
            const Text(
              '繼續上課',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 10),
            _ContinueCard(
              courseName: recent.courseName,
              chapterName: recent.chapterName,
              onTap: _continueSession,
            ),
            const SizedBox(height: 28),
          ],
          Row(
            children: [
              const Expanded(
                child: Text(
                  '我的課程',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
              Text(
                '${courses.length} 門',
                style: const TextStyle(color: AppColors.textMuted, fontSize: 13),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (courses.isEmpty)
            const _EmptyCourses()
          else
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                maxCrossAxisExtent: 280,
                crossAxisSpacing: 14,
                mainAxisSpacing: 14,
                childAspectRatio: 1.15,
              ),
              itemCount: courses.length,
              itemBuilder: (context, index) {
                final course = courses[index];
                final stats = aggregateCourseStats(course);
                return _CourseCard(
                  course: course,
                  stats: stats,
                  onTap: () => _openCourse(course),
                  onEdit: () => _showEditCourseDialog(index),
                  onDelete: () => _confirmDelete(index),
                );
              },
            ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _createCourse,
        icon: const Icon(Icons.add),
        label: const Text('新增課程'),
      ),
    );
  }
}

class _ContinueCard extends StatelessWidget {
  final String courseName;
  final String chapterName;
  final VoidCallback onTap;

  const _ContinueCard({
    required this.courseName,
    required this.chapterName,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surfaceElevated,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.accent.withValues(alpha: 0.35)),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppColors.accent.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(Icons.mic_none_rounded, color: AppColors.accent),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '$courseName · $chapterName',
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      '回到上次編輯的章節',
                      style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.arrow_forward_rounded, color: AppColors.accent),
            ],
          ),
        ),
      ),
    );
  }
}

class _CourseCard extends StatelessWidget {
  final Course course;
  final CourseStats stats;
  final VoidCallback onTap;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const _CourseCard({
    required this.course,
    required this.stats,
    required this.onTap,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surfaceElevated,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Stack(
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.school_outlined,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                      const SizedBox(width: 8),
                      if (course.semester.isNotEmpty)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.surfaceCenter,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            course.semester,
                            style: const TextStyle(
                              fontSize: 11,
                              color: AppColors.textMuted,
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    course.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    course.description.isNotEmpty
                        ? course.description
                        : '尚無描述',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.textSecondary,
                      height: 1.4,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    '${stats.chapterCount} 章 · ${stats.recordedCount} 已錄 · ${stats.summarizedCount} 已摘要',
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppColors.textMuted,
                    ),
                  ),
                ],
              ),
            ),
            Positioned(
              top: 4,
              right: 0,
              child: PopupMenuButton<String>(
                icon: const Icon(Icons.more_vert, color: AppColors.textMuted),
                onSelected: (value) {
                  if (value == 'edit') onEdit();
                  if (value == 'delete') onDelete();
                },
                itemBuilder: (context) => const [
                  PopupMenuItem(value: 'edit', child: Text('編輯')),
                  PopupMenuItem(
                    value: 'delete',
                    child: Text('刪除', style: TextStyle(color: AppColors.recording)),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyCourses extends StatelessWidget {
  const _EmptyCourses();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(
        color: AppColors.surfaceElevated,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: const [
          Icon(Icons.folder_open_outlined, size: 40, color: AppColors.textMuted),
          SizedBox(height: 12),
          Text(
            '還沒有課程',
            style: TextStyle(
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
            ),
          ),
          SizedBox(height: 6),
          Text(
            '建立第一門課，開始即時課堂筆記',
            style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
          ),
        ],
      ),
    );
  }
}
