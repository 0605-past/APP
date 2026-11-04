import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/chapter.dart';

/// 章節文稿本地快取（SharedPreferences；重開瀏覽器仍可還原）
class ChapterContentStore {
  ChapterContentStore._();
  static final ChapterContentStore instance = ChapterContentStore._();

  static const _storageKey = 'chapter_contents_v1';

  final Map<String, Chapter> _cache = {};
  final Map<String, DateTime?> _cloudSyncedAt = {};
  bool _loaded = false;
  Future<void>? _loadFuture;

  Chapter? get(String chapterId) => _cache[chapterId];

  DateTime? cloudSyncedAt(String chapterId) => _cloudSyncedAt[chapterId];

  void setCloudSyncedAt(String chapterId, DateTime? at) {
    _cloudSyncedAt[chapterId] = at;
    unawaited(_persist());
  }

  Future<void> ensureLoaded() async {
    if (_loaded) return;
    _loadFuture ??= _loadInternal();
    await _loadFuture;
  }

  Future<void> _loadInternal() async {
    try {
      final prefs = await SharedPreferences.getInstance()
          .timeout(const Duration(seconds: 5));
      final raw = prefs.getString(_storageKey);
      if (raw == null || raw.isEmpty) {
        _loaded = true;
        return;
      }

      final root = jsonDecode(raw) as Map<String, dynamic>;
      final chapters = root['chapters'] as Map<String, dynamic>? ?? {};
      final synced = root['cloud_synced_at'] as Map<String, dynamic>? ?? {};

      _cache.clear();
      _cloudSyncedAt.clear();

      for (final entry in chapters.entries) {
        try {
          final chapter = Chapter.fromJson(
            Map<String, dynamic>.from(entry.value as Map),
          );
          _cache[entry.key] = chapter;
        } catch (e) {
          debugPrint('ChapterContentStore skip ${entry.key}: $e');
        }
      }

      for (final entry in synced.entries) {
        final at = DateTime.tryParse(entry.value?.toString() ?? '');
        _cloudSyncedAt[entry.key] = at;
      }
    } catch (e, st) {
      debugPrint('ChapterContentStore load error: $e\n$st');
    } finally {
      _loaded = true;
    }
  }

  void save(Chapter chapter) {
    _cache[chapter.id] = chapter;
    unawaited(_persist());
  }

  void remove(String chapterId) {
    _cache.remove(chapterId);
    _cloudSyncedAt.remove(chapterId);
    unawaited(_persist());
  }

  Future<void> _persist() async {
    if (!_loaded) return;
    try {
      final prefs = await SharedPreferences.getInstance()
          .timeout(const Duration(seconds: 5));
      final payload = <String, dynamic>{
        'chapters': {
          for (final e in _cache.entries)
            e.key: e.value.toJson(includeBinary: true),
        },
        'cloud_synced_at': {
          for (final e in _cloudSyncedAt.entries)
            if (e.value != null) e.key: e.value!.toIso8601String(),
        },
      };
      final encoded = jsonEncode(payload);
      final ok = await prefs.setString(_storageKey, encoded);
      if (ok) return;

      debugPrint('ChapterContentStore persist full payload failed, retry without binary');
      final lite = <String, dynamic>{
        'chapters': {
          for (final e in _cache.entries)
            e.key: e.value.toJson(includeBinary: false),
        },
        'cloud_synced_at': payload['cloud_synced_at'],
      };
      await prefs.setString(_storageKey, jsonEncode(lite));
    } catch (e) {
      debugPrint('ChapterContentStore persist error: $e');
    }
  }
}
