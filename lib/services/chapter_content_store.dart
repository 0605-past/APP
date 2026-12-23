import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/chapter.dart';
import 'account_session.dart';
import 'account_storage_keys.dart';

/// 章節文稿本地快取。鍵名包含 User ID，避免不同帳號共用。
class ChapterContentStore {
  ChapterContentStore._();
  static final ChapterContentStore instance = ChapterContentStore._();

  final Map<String, Chapter> _cache = {};
  final Map<String, DateTime?> _cloudSyncedAt = {};
  String? _userId;
  bool _loaded = false;
  Future<void>? _loadFuture;

  Chapter? get(String chapterId) => _cache[chapterId];

  DateTime? cloudSyncedAt(String chapterId) => _cloudSyncedAt[chapterId];

  List<Chapter> get allChapters => List.unmodifiable(_cache.values);

  void setCloudSyncedAt(String chapterId, DateTime? at) {
    _cloudSyncedAt[chapterId] = at;
    unawaited(_persist());
  }

  Future<void> bindUser(String? userId) async {
    if (_userId == userId && _loaded) return;
    _userId = userId;
    _cache.clear();
    _cloudSyncedAt.clear();
    _loaded = false;
    _loadFuture = null;
    if (userId == null || userId.isEmpty) return;
    await ensureLoaded();
  }

  Future<void> ensureLoaded() async {
    final uid = _userId ?? AccountSession.instance.userId;
    if (uid == null || uid.isEmpty) {
      _loaded = true;
      return;
    }
    _userId = uid;
    if (_loaded) return;
    _loadFuture ??= _loadInternal();
    await _loadFuture;
  }

  Future<void> _loadInternal() async {
    final userId = _userId;
    if (userId == null) {
      _loaded = true;
      return;
    }
    try {
      final prefs = await SharedPreferences.getInstance()
          .timeout(const Duration(seconds: 5));
      final raw = prefs.getString(AccountStorageKeys.chapters(userId));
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
    if (_userId == null || _userId!.isEmpty) return;
    if (AccountSession.instance.userId != _userId) return;
    _cache[chapter.id] = chapter;
    unawaited(_persist());
  }

  void remove(String chapterId) {
    _cache.remove(chapterId);
    _cloudSyncedAt.remove(chapterId);
    unawaited(_persist());
  }

  Future<void> clearForLogout() async {
    final userId = _userId ?? AccountSession.instance.userId;
    _cache.clear();
    _cloudSyncedAt.clear();
    _loaded = false;
    _loadFuture = null;
    _userId = null;
    if (userId == null) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(AccountStorageKeys.chapters(userId));
    } catch (e) {
      debugPrint('ChapterContentStore clearForLogout: $e');
    }
  }

  Future<void> _persist() async {
    if (!_loaded) return;
    final userId = _userId;
    if (userId == null || userId.isEmpty) return;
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
      final key = AccountStorageKeys.chapters(userId);
      final ok = await prefs.setString(key, encoded);
      if (ok) return;

      debugPrint('ChapterContentStore persist full payload failed, retry without binary');
      final lite = <String, dynamic>{
        'chapters': {
          for (final e in _cache.entries)
            e.key: e.value.toJson(includeBinary: false),
        },
        'cloud_synced_at': payload['cloud_synced_at'],
      };
      await prefs.setString(key, jsonEncode(lite));
    } catch (e) {
      debugPrint('ChapterContentStore persist error: $e');
    }
  }
}
