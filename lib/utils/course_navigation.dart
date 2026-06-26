import 'dart:async';

import 'package:flutter/material.dart';

import '../models/course.dart';
import '../screens/editor_screen.dart';
import '../screens/chapter_review_page.dart';
import '../services/chapter_content_store.dart';
import '../services/chapter_stats_service.dart';
import '../services/course_store.dart';
import '../services/recent_session_store.dart';

/// 開啟章節編輯器（先導航，背景記錄 session，避免 SharedPreferences 卡住）
Future<void> openChapterEditor(
  BuildContext context, {
  required Course course,
  required CourseChapter chapter,
}) async {
  if (!context.mounted) return;

  unawaited(
    RecentSessionStore.instance.save(
      RecentSession(
        courseId: course.id,
        courseName: course.name,
        chapterId: chapter.id,
        chapterName: chapter.name,
      ),
    ),
  );
  unawaited(CourseStore.instance.touchChapter(course.id, chapter.id));

  await Navigator.push(
    context,
    MaterialPageRoute(
      builder: (context) => SpeechEditorScreen(
        courseChapter: chapter,
        courseName: course.name,
        selectedCourseId: course.id,
        course: course,
      ),
    ),
  );
}

Future<void> openChapterReview(
  BuildContext context, {
  required Course course,
  required CourseChapter chapter,
}) async {
  if (!context.mounted) return;
  await Navigator.push(
    context,
    MaterialPageRoute(
      builder: (context) => ChapterReviewPage(
        course: course,
        chapter: chapter,
      ),
    ),
  );
}

ChapterStats chapterStatsFor(String chapterId) {
  final cached = ChapterContentStore.instance.get(chapterId);
  return ChapterStats.fromCachedChapter(cached);
}

CourseStats aggregateCourseStats(Course course) {
  var recorded = 0;
  var summarized = 0;
  for (final chapter in course.chapters) {
    final stats = chapterStatsFor(chapter.id);
    if (stats.status.index >= ChapterDisplayStatus.recorded.index) {
      recorded++;
    }
    if (stats.hasSummary) summarized++;
  }
  return CourseStats(
    chapterCount: course.chapters.length,
    recordedCount: recorded,
    summarizedCount: summarized,
  );
}

class CourseStats {
  final int chapterCount;
  final int recordedCount;
  final int summarizedCount;

  const CourseStats({
    required this.chapterCount,
    required this.recordedCount,
    required this.summarizedCount,
  });
}
