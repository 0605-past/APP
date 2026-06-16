import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 記錄最近編輯的章節（主頁「繼續上課」）
class RecentSession {
  final String courseId;
  final String courseName;
  final String chapterId;
  final String chapterName;

  const RecentSession({
    required this.courseId,
    required this.courseName,
    required this.chapterId,
    required this.chapterName,
  });

  factory RecentSession.fromJson(Map<String, dynamic> json) {
    return RecentSession(
      courseId: json['course_id'] as String,
      courseName: json['course_name'] as String? ?? '',
      chapterId: json['chapter_id'] as String,
      chapterName: json['chapter_name'] as String? ?? '',
    );
  }

  Map<String, dynamic> toJson() => {
        'course_id': courseId,
        'course_name': courseName,
        'chapter_id': chapterId,
        'chapter_name': chapterName,
      };
}

class RecentSessionStore {
  RecentSessionStore._();
  static final RecentSessionStore instance = RecentSessionStore._();

  static const _key = 'recent_session_v1';
  RecentSession? _session;

  RecentSession? get session => _session;

  Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance()
          .timeout(const Duration(seconds: 5));
      final raw = prefs.getString(_key);
      if (raw == null) return;
      _session = RecentSession.fromJson(
        jsonDecode(raw) as Map<String, dynamic>,
      );
    } catch (e) {
      debugPrint('RecentSessionStore load error: $e');
      _session = null;
    }
  }

  Future<void> save(RecentSession session) async {
    _session = session;
    try {
      final prefs = await SharedPreferences.getInstance()
          .timeout(const Duration(seconds: 3));
      await prefs.setString(_key, jsonEncode(session.toJson()));
    } catch (e) {
      debugPrint('RecentSessionStore save error: $e');
    }
  }

  Future<void> clear() async {
    _session = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_key);
  }
}
