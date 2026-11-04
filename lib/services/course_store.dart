import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/course.dart';
import 'cloud_data_service.dart';

/// 全域課程資料：本機快取 + Supabase 雲端（依登入使用者隔離）
class CourseStore extends ChangeNotifier {
  CourseStore._();
  static final CourseStore instance = CourseStore._();

  static const _storageKey = 'courses_v2';
  bool _loaded = false;
  bool _restoredFromCloud = false;
  Future<void>? _loadFuture;
  final CloudDataService _cloud = CloudDataService.instance;

  final List<Course> courses = [];

  bool get isLoaded => _loaded;
  bool get restoredFromCloud => _restoredFromCloud;

  void clearRestoredFromCloudFlag() => _restoredFromCloud = false;

  /// 登入後依目前使用者重載
  Future<void> reloadForUser() async {
    _loaded = false;
    _loadFuture = null;
    courses.clear();
    await ensureLoaded();
  }

  /// 登出時清空記憶體與本機課程快取（不刪雲端）
  Future<void> clearForLogout() async {
    courses.clear();
    _loaded = false;
    _loadFuture = null;
    _restoredFromCloud = false;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_storageKey);
    } catch (e) {
      debugPrint('CourseStore clearForLogout: $e');
    }
    notifyListeners();
  }

  Future<void> ensureLoaded() async {
    if (_loaded) return;
    _loadFuture ??= _loadInternal();
    await _loadFuture;
  }

  Future<void> _loadInternal() async {
    try {
      // 已登入：以雲端為準
      if (_cloud.isAvailable) {
        await _restoreFromCloud();
        if (courses.isNotEmpty) {
          await _persist(syncCloud: false);
        } else {
          // 雲端空：嘗試本機匯入一次
          await _loadFromDisk();
          if (courses.isNotEmpty) {
            await _cloud.upsertCourses(List<Course>.from(courses));
            _restoredFromCloud = false;
            debugPrint('CourseStore migrated ${courses.length} local course(s) to cloud');
          }
        }
      } else {
        await _loadFromDisk().timeout(const Duration(seconds: 8));
      }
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
  }

  Future<void> _restoreFromCloud() async {
    try {
      final fromCloud =
          await _cloud.fetchCourses().timeout(const Duration(seconds: 10));
      courses
        ..clear()
        ..addAll(fromCloud);
      if (fromCloud.isNotEmpty) {
        _restoredFromCloud = true;
      }
      debugPrint('CourseStore loaded ${courses.length} course(s) from Supabase');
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
      if (syncCloud && _cloud.isAvailable) {
        unawaited(_syncToCloud());
      }
    } catch (e) {
      debugPrint('CourseStore persist error: $e');
    }
  }

  Future<void> _syncToCloud() async {
    try {
      await _cloud.upsertCourses(List<Course>.from(courses));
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
    if (_cloud.isAvailable) {
      try {
        await _cloud.upsertCourse(course);
      } catch (e) {
        debugPrint('upsertCourse failed: $e');
      }
    }
    notifyListeners();
    return course;
  }

  Future<void> updateCourse(int index, Course updated) async {
    if (index < 0 || index >= courses.length) return;
    courses[index] = updated.copyWith(updatedAt: DateTime.now());
    await _persist();
    if (_cloud.isAvailable) {
      try {
        await _cloud.upsertCourse(courses[index]);
      } catch (e) {
        debugPrint('upsertCourse failed: $e');
      }
    }
    notifyListeners();
  }

  Future<void> updateCourseById(Course updated) async {
    final index = courses.indexWhere((c) => c.id == updated.id);
    if (index < 0) return;
    await updateCourse(index, updated);
  }

  Future<void> removeCourseAt(int index) async {
    if (index < 0 || index >= courses.length) return;
    final id = courses[index].id;
    courses.removeAt(index);
    await _persist();
    if (_cloud.isAvailable) {
      try {
        await _cloud.deleteCourse(id);
      } catch (e) {
        debugPrint('deleteCourse failed: $e');
      }
    }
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
    if (_cloud.isAvailable) {
      try {
        await _cloud.upsertCourse(course);
      } catch (e) {
        debugPrint('upsertCourse after addChapter failed: $e');
      }
    }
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
    if (_cloud.isAvailable) {
      try {
        await _cloud.upsertCourse(course);
        await _cloud.deleteChapterContent(chapterId);
      } catch (e) {
        debugPrint('removeChapter cloud failed: $e');
      }
    }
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
    if (_cloud.isAvailable) {
      try {
        await _cloud.upsertCourse(course);
      } catch (e) {
        debugPrint('updateChapter cloud failed: $e');
      }
    }
    notifyListeners();
    return true;
  }
}
