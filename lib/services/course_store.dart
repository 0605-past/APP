import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/course.dart';

/// 全域課程資料，供首頁、章節頁、智慧編輯器共用
class CourseStore extends ChangeNotifier {
  CourseStore._();
  static final CourseStore instance = CourseStore._();

  static const _storageKey = 'courses_v2';
  bool _loaded = false;
  Future<void>? _loadFuture;

  final List<Course> courses = [];

  bool get isLoaded => _loaded;

  Future<void> ensureLoaded() async {
    if (_loaded) return;
    _loadFuture ??= _loadInternal();
    await _loadFuture;
  }

  Future<void> _loadInternal() async {
    try {
      await _loadFromDisk().timeout(const Duration(seconds: 6));
    } catch (e, st) {
      debugPrint('CourseStore ensureLoaded error: $e\n$st');
      _seedDefaultIfEmpty();
    } finally {
      _loaded = true;
      notifyListeners();
    }
  }

  void _seedDefaultIfEmpty() {
    if (courses.isNotEmpty) return;
    courses.add(
      Course(
        id: '1777416181884',
        name: '作業系統',
        description: '探討核心、進程與記憶體管理',
        semester: '114-1',
        terminology: const [
          'Operating System',
          'Process',
          'Thread',
          '作業系統',
        ],
        chapters: [],
      ),
    );
  }

  Future<void> _loadFromDisk() async {
    final prefs = await SharedPreferences.getInstance()
        .timeout(const Duration(seconds: 5));
    final raw = prefs.getString(_storageKey);
    courses.clear();

    if (raw != null && raw.isNotEmpty) {
      try {
        final list = jsonDecode(raw) as List<dynamic>;
        for (final item in list) {
          courses.add(Course.fromJson(item as Map<String, dynamic>));
        }
        if (courses.isNotEmpty) return;
      } catch (e) {
        debugPrint('CourseStore JSON parse error: $e');
        courses.clear();
      }
    }

    _seedDefaultIfEmpty();
    try {
      await _persist().timeout(const Duration(seconds: 3));
    } catch (e) {
      debugPrint('CourseStore initial persist skipped: $e');
    }
  }

  Future<void> _persist() async {
    try {
      final prefs = await SharedPreferences.getInstance()
          .timeout(const Duration(seconds: 3));
      await prefs.setString(
        _storageKey,
        jsonEncode(courses.map((c) => c.toJson()).toList()),
      );
    } catch (e) {
      debugPrint('CourseStore persist error: $e');
    }
  }

  Course? findCourseById(String id) {
    for (final course in courses) {
      if (course.id == id) return course;
    }
    return null;
  }

  CourseChapter? findChapterById(String chapterId) {
    for (final course in courses) {
      for (final chapter in course.chapters) {
        if (chapter.id == chapterId) return chapter;
      }
    }
    return null;
  }

  Future<Course> addCourse({
    required String name,
    String description = '',
    String semester = '',
    CourseLanguage language = CourseLanguage.zhTW,
    List<String> terminology = const [],
  }) async {
    final course = Course(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      name: name,
      description: description,
      semester: semester,
      language: language,
      terminology: terminology,
      chapters: [],
    );
    courses.add(course);
    await _persist();
    notifyListeners();
    return course;
  }

  Future<void> updateCourse(int index, Course updated) async {
    if (index < 0 || index >= courses.length) return;
    courses[index] = updated.copyWith(updatedAt: DateTime.now());
    await _persist();
    notifyListeners();
  }

  Future<void> updateCourseById(Course updated) async {
    final index = courses.indexWhere((c) => c.id == updated.id);
    if (index < 0) return;
    await updateCourse(index, updated);
  }

  Future<void> removeCourseAt(int index) async {
    if (index < 0 || index >= courses.length) return;
    courses.removeAt(index);
    await _persist();
    notifyListeners();
  }

  Future<CourseChapter?> addChapter({
    required String courseId,
    required String name,
    ChapterMode mode = ChapterMode.liveLecture,
  }) async {
    final course = findCourseById(courseId);
    if (course == null) return null;

    final chapter = CourseChapter(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      name: name,
      mode: mode,
    );
    course.chapters.add(chapter);
    await _persist();
    notifyListeners();
    return chapter;
  }

  Future<void> touchChapter(String courseId, String chapterId) async {
    final course = findCourseById(courseId);
    if (course == null) return;
    for (final chapter in course.chapters) {
      if (chapter.id == chapterId) {
        chapter.lastEditedAt = DateTime.now();
        break;
      }
    }
    await _persist();
    notifyListeners();
  }

  Future<void> removeChapter(String courseId, String chapterId) async {
    final course = findCourseById(courseId);
    if (course == null) return;
    course.chapters.removeWhere((c) => c.id == chapterId);
    await _persist();
    notifyListeners();
  }
}
