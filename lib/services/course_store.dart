import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/course.dart';
import 'account_session.dart';
import 'account_storage_keys.dart';
import 'cloud_data_service.dart';

/// 全域課程資料：本機快取 + Supabase 雲端（依登入使用者隔離）
class CourseStore extends ChangeNotifier {
  CourseStore._();
  static final CourseStore instance = CourseStore._();

  bool _loaded = false;
  bool _restoredFromCloud = false;
  bool _cloudReadFailed = false;
  Future<void>? _loadFuture;
  String? _userId;
  final CloudDataService _cloud = CloudDataService.instance;

  final List<Course> courses = [];

  bool get isLoaded => _loaded;
  bool get restoredFromCloud => _restoredFromCloud;
  bool get cloudReadFailed => _cloudReadFailed;

  void clearRestoredFromCloudFlag() => _restoredFromCloud = false;

  Future<void> bindUser(String? userId) async {
    _userId = userId;
    _loaded = false;
    _loadFuture = null;
    courses.clear();
    if (userId == null || userId.isEmpty) {
      notifyListeners();
      return;
    }
    await ensureLoaded();
  }

  /// 登入後依目前使用者重載
  Future<void> reloadForUser() async {
    await bindUser(AccountSession.instance.userId);
  }

  /// 登出時清空記憶體與該帳號本機課程快取（不刪雲端）
  Future<void> clearForLogout() async {
    final userId = _userId ?? AccountSession.instance.userId;
    courses.clear();
    _loaded = false;
    _loadFuture = null;
    _restoredFromCloud = false;
    _cloudReadFailed = false;
    _userId = null;
    try {
      if (userId != null && userId.isNotEmpty) {
        final prefs = await SharedPreferences.getInstance();
        await prefs.remove(AccountStorageKeys.courses(userId));
      }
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
    final token = AccountSession.instance.capture();
    final userId = _userId ?? token.userId;
    _userId = userId;
    try {
      if (userId == null || userId.isEmpty) {
        courses.clear();
        return;
      }
      if (_cloud.isAvailable) {
        final cloudOk = await _restoreFromCloud(token);
        if (!AccountSession.instance.isCurrent(token)) return;
        if (cloudOk) {
          if (courses.isNotEmpty) {
            await _persist(syncCloud: false);
          } else {
            // 雲端確認為空：只匯入本帳號自己的本機快取
            await _loadFromDisk(userId);
            if (courses.isNotEmpty && AccountSession.instance.canSync) {
              await _cloud.upsertCourses(List<Course>.from(courses));
              _restoredFromCloud = false;
              debugPrint(
                'CourseStore migrated ${courses.length} local course(s) to cloud',
              );
            }
          }
        } else {
          // 雲端讀取失敗：只用本帳號本機快取，禁止上傳
          await _loadFromDisk(userId);
        }
      } else {
        await _loadFromDisk(userId).timeout(const Duration(seconds: 8));
      }
    } catch (e, st) {
      debugPrint('CourseStore ensureLoaded error: $e\n$st');
    } finally {
      if (AccountSession.instance.isCurrent(token) || token.userId == null) {
        _loaded = true;
        notifyListeners();
      }
    }
  }

  Future<void> _loadFromDisk(String userId) async {
    final prefs = await SharedPreferences.getInstance()
        .timeout(const Duration(seconds: 5));
    final raw = prefs.getString(AccountStorageKeys.courses(userId));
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

  /// 回傳是否成功讀到雲端（含雲端為空）。失敗回傳 false。
  Future<bool> _restoreFromCloud(AccountToken token) async {
    try {
      final fromCloud =
          await _cloud.fetchCourses().timeout(const Duration(seconds: 10));
      if (!AccountSession.instance.isCurrent(token)) return false;
      courses
        ..clear()
        ..addAll(fromCloud);
      _cloudReadFailed = false;
      if (fromCloud.isNotEmpty) {
        _restoredFromCloud = true;
      }
      debugPrint('CourseStore loaded ${courses.length} course(s) from Supabase');
      return true;
    } catch (e) {
      _cloudReadFailed = true;
      debugPrint('CourseStore cloud restore failed: $e');
      return false;
    }
  }

  Future<void> _persist({bool syncCloud = true}) async {
    final userId = _userId ?? AccountSession.instance.userId;
    if (userId == null || userId.isEmpty) return;
    if (AccountSession.instance.userId != userId) return;
    try {
      final prefs = await SharedPreferences.getInstance()
          .timeout(const Duration(seconds: 3));
      await prefs.setString(
        AccountStorageKeys.courses(userId),
        jsonEncode(courses.map((c) => c.toJson()).toList()),
      );
      if (syncCloud && _cloud.isAvailable && AccountSession.instance.canSync) {
        unawaited(_syncToCloud(AccountSession.instance.capture()));
      }
    } catch (e) {
      debugPrint('CourseStore persist error: $e');
    }
  }

  Future<void> _syncToCloud(AccountToken token) async {
    try {
      if (!AccountSession.instance.isCurrent(token) ||
          !AccountSession.instance.canSync) {
        return;
      }
      await _cloud.upsertCourses(List<Course>.from(courses));
    } catch (e) {
      debugPrint('CourseStore cloud sync failed: $e');
    }
  }

  Future<bool> syncNow() async {
    if (!_cloud.isAvailable || !AccountSession.instance.canSync) return false;
    if (_cloudReadFailed) {
      final token = AccountSession.instance.capture();
      final ok = await _restoreFromCloud(token);
      if (!ok) return false;
    }
    try {
      await _cloud.upsertCourses(List<Course>.from(courses));
      await _persist(syncCloud: false);
      return true;
    } catch (e) {
      debugPrint('CourseStore syncNow failed: $e');
      return false;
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
    if (_cloud.isAvailable && AccountSession.instance.canSync) {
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
    if (_cloud.isAvailable && AccountSession.instance.canSync) {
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
    if (_cloud.isAvailable && AccountSession.instance.canSync) {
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
    if (_cloud.isAvailable && AccountSession.instance.canSync) {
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
    if (_cloud.isAvailable && AccountSession.instance.canSync) {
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
    if (_cloud.isAvailable && AccountSession.instance.canSync) {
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
