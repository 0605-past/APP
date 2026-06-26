import 'package:flutter/foundation.dart';
import '../models/course.dart';
import '../services/course_store.dart';
import '../services/api_service.dart';

/// 課程與章節管理 ViewModel（讀寫共用 CourseStore）
class CourseViewModel extends ChangeNotifier {
  final ApiService _apiService;
  final CourseStore _store;

  Course? _selectedCourse;
  CourseChapter? _selectedChapter;
  bool _isLoading = false;
  String? _error;

  CourseViewModel({
    required ApiService apiService,
    CourseStore? store,
  }) : _apiService = apiService,
       _store = store ?? CourseStore.instance {
    _store.addListener(notifyListeners);
  }

  List<Course> get courses => _store.courses;
  Course? get selectedCourse => _selectedCourse;
  CourseChapter? get selectedChapter => _selectedChapter;
  bool get isLoading => _isLoading;
  String? get error => _error;

  Future<void> loadCourses({
    Course? selectedCourse,
    CourseChapter? selectedChapter,
  }) async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      await _store.ensureLoaded();
      if (selectedCourse != null) {
        _selectedCourse = _store.findCourseById(selectedCourse.id) ?? selectedCourse;

        if (selectedChapter != null && _selectedCourse != null) {
          _selectedChapter = _selectedCourse!.chapters.firstWhere(
            (ch) => ch.id == selectedChapter.id,
            orElse: () => selectedChapter,
          );
        }
      }
    } catch (e) {
      _error = '加載課程失敗: $e';
      debugPrint('Error loading courses: $e');
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<Course?> addCourse({
    required String name,
    String description = '',
    String semester = '',
    CourseLanguage language = CourseLanguage.zhTW,
    List<String> terminology = const [],
  }) async {
    return _store.addCourse(
      name: name,
      description: description,
      semester: semester,
      language: language,
      terminology: terminology,
    );
  }

  void selectCourse(Course course) {
    _selectedCourse = _store.findCourseById(course.id) ?? course;
    _selectedChapter = null;
    notifyListeners();
  }

  Future<CourseChapter?> addChapter(
    Course course,
    String chapterName, {
    ChapterMode mode = ChapterMode.liveLecture,
  }) async {
    final chapter = await _store.addChapter(
      courseId: course.id,
      name: chapterName,
      mode: mode,
    );
    if (chapter == null) return null;

    _selectedCourse = _store.findCourseById(course.id);
    _selectedChapter = chapter;
    notifyListeners();
    return chapter;
  }

  void selectChapter(CourseChapter chapter) {
    _selectedChapter = chapter;
    notifyListeners();
  }

  Future<void> deleteCourse(String courseId) async {
    final index = _store.courses.indexWhere((c) => c.id == courseId);
    if (index >= 0) await _store.removeCourseAt(index);
    if (_selectedCourse?.id == courseId) {
      _selectedCourse = null;
      _selectedChapter = null;
    }
  }

  void clearError() {
    _error = null;
    notifyListeners();
  }

  @override
  void dispose() {
    _store.removeListener(notifyListeners);
    super.dispose();
  }
}
