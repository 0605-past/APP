import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/course.dart';
import 'api_service.dart';

/// 全域課程資料，供首頁、章節頁、智慧編輯器共用
class CourseStore extends ChangeNotifier {
  CourseStore._();
  static final CourseStore instance = CourseStore._();

  static const _storageKey = 'courses_v2';
  bool _loaded = false;
  bool _restoredFromCloud = false;
  Future<void>? _loadFuture;
  final ApiService _api = ApiService();

  final List<Course> courses = [];

  bool get isLoaded => _loaded;
  bool get restoredFromCloud => _restoredFromCloud;

  void clearRestoredFromCloudFlag() => _restoredFromCloud = false;

  Future<void> ensureLoaded() async {
    if (_loaded) return;
    _loadFuture ??= _loadInternal();
    await _loadFuture;
  }

  Future<void> _loadInternal() async {
    try {
      await _loadFromDisk().timeout(const Duration(seconds: 8));
    } catch (e, st) {
      debugPrint('CourseStore ensureLoaded error: $e\n$st');
    } finally {
      _loaded = true;
      notifyListeners();
    }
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
      } catch (e) {
        debugPrint('CourseStore JSON parse error: $e');
        courses.clear();
      }
    }

    if (courses.isEmpty) {
      await _restoreFromCloud();
    }
  }

  Future<void> _restoreFromCloud() async {
    try {
      final fromCloud = await _api.getCourses().timeout(const Duration(seconds: 5));
      if (fromCloud.isEmpty) return;

      courses.addAll(fromCloud);
      _restoredFromCloud = true;
      await _persist(syncCloud: false);
      debugPrint('CourseStore restored ${courses.length} course(s) from cloud');
    } catch (e) {
      debugPrint('CourseStore cloud restore failed: $e');
    }
  }

  Future<void> _persist({bool syncCloud = true}) async {
    try {
      final prefs = await SharedPreferences.getInstance()
          .timeout(const Duration(seconds: 3));
      await prefs.setString(
        _storageKey,
        jsonEncode(courses.map((c) => c.toJson()).toList()),
      );
      if (syncCloud) {
        unawaited(_syncToCloud());
      }
    } catch (e) {
      debugPrint('CourseStore persist error: $e');
    }
  }

  Future<void> _syncToCloud() async {
    try {
      await _api.saveCourses(courses);
    } catch (e) {
      debugPrint('CourseStore cloud sync failed: $e');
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

  Future<bool> updateChapter({
    required String courseId,
    required String chapterId,
    String? name,
    ChapterMode? mode,
  }) async {
    final course = findCourseById(courseId);
    if (course == null) return false;

    final index = course.chapters.indexWhere((c) => c.id == chapterId);
    if (index < 0) return false;

    final current = course.chapters[index];
    course.chapters[index] = current.copyWith(
      name: name?.trim().isNotEmpty == true ? name!.trim() : null,
      mode: mode,
      lastEditedAt: DateTime.now(),
    );
    await _persist();
    notifyListeners();
    return true;
  }
}
