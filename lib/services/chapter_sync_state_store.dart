import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/chapter.dart';
import 'account_session.dart';
import 'account_storage_keys.dart';

class ChapterSyncRecord {
  final bool dirty;
  final String? localHash;
  final String? syncedHash;
  final DateTime? cloudBaseUpdatedAt;
  final Chapter? conflictRemote;

  const ChapterSyncRecord({
    this.dirty = false,
    this.localHash,
    this.syncedHash,
    this.cloudBaseUpdatedAt,
    this.conflictRemote,
  });

  ChapterSyncRecord copyWith({
    bool? dirty,
    String? localHash,
    String? syncedHash,
    DateTime? cloudBaseUpdatedAt,
    Chapter? conflictRemote,
    bool clearConflict = false,
  }) {
    return ChapterSyncRecord(
      dirty: dirty ?? this.dirty,
      localHash: localHash ?? this.localHash,
      syncedHash: syncedHash ?? this.syncedHash,
      cloudBaseUpdatedAt: cloudBaseUpdatedAt ?? this.cloudBaseUpdatedAt,
      conflictRemote:
          clearConflict ? null : (conflictRemote ?? this.conflictRemote),
    );
  }

  Map<String, dynamic> toJson() => {
        'dirty': dirty,
        'local_hash': localHash,
        'synced_hash': syncedHash,
        'cloud_base_updated_at': cloudBaseUpdatedAt?.toIso8601String(),
        if (conflictRemote != null)
          'conflict_remote': conflictRemote!.toJson(includeBinary: true),
      };

  factory ChapterSyncRecord.fromJson(Map<String, dynamic> json) {
    Chapter? conflict;
    final rawConflict = json['conflict_remote'];
    if (rawConflict is Map) {
      try {
        conflict = Chapter.fromJson(Map<String, dynamic>.from(rawConflict));
      } catch (_) {}
    }
    return ChapterSyncRecord(
      dirty: json['dirty'] == true,
      localHash: json['local_hash'] as String?,
      syncedHash: json['synced_hash'] as String?,
      cloudBaseUpdatedAt:
          DateTime.tryParse(json['cloud_base_updated_at']?.toString() ?? ''),
      conflictRemote: conflict,
    );
  }
}

/// 未同步狀態與衝突副本，依 User ID 保存，重新啟動後仍在。
class ChapterSyncStateStore {
  ChapterSyncStateStore._();
  static final ChapterSyncStateStore instance = ChapterSyncStateStore._();

  final Map<String, ChapterSyncRecord> _records = {};
  String? _userId;
  bool _loaded = false;

  Map<String, ChapterSyncRecord> get records => Map.unmodifiable(_records);

  List<String> get dirtyChapterIds => [
        for (final entry in _records.entries)
          if (entry.value.dirty) entry.key,
      ];

  bool get hasDirty => dirtyChapterIds.isNotEmpty;

  ChapterSyncRecord? get(String chapterId) => _records[chapterId];

  Future<void> bindUser(String? userId) async {
    if (_userId == userId && _loaded) return;
    _userId = userId;
    _records.clear();
    _loaded = false;
    if (userId == null || userId.isEmpty) return;
    await _load();
  }

  Future<void> _load() async {
    final userId = _userId;
    if (userId == null) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(AccountStorageKeys.syncState(userId));
      if (raw != null && raw.isNotEmpty) {
        final root = jsonDecode(raw) as Map<String, dynamic>;
        for (final entry in root.entries) {
          if (entry.value is Map) {
            _records[entry.key] = ChapterSyncRecord.fromJson(
              Map<String, dynamic>.from(entry.value as Map),
            );
          }
        }
      }
    } catch (e) {
      debugPrint('ChapterSyncStateStore load error: $e');
    } finally {
      _loaded = true;
    }
  }

  Future<void> put(String chapterId, ChapterSyncRecord record) async {
    _records[chapterId] = record;
    await _persist();
  }

  Future<void> markDirty(String chapterId, String localHash) async {
    final current = _records[chapterId] ?? const ChapterSyncRecord();
    _records[chapterId] = current.copyWith(dirty: true, localHash: localHash);
    await _persist();
  }

  Future<void> markSynced({
    required String chapterId,
    required String hash,
    required DateTime cloudUpdatedAt,
  }) async {
    _records[chapterId] = ChapterSyncRecord(
      dirty: false,
      localHash: hash,
      syncedHash: hash,
      cloudBaseUpdatedAt: cloudUpdatedAt,
    );
    await _persist();
  }

  Future<void> saveConflict(String chapterId, Chapter remote) async {
    final current = _records[chapterId] ?? const ChapterSyncRecord();
    _records[chapterId] = current.copyWith(
      dirty: true,
      conflictRemote: remote,
    );
    await _persist();
  }

  Future<void> clearForLogout() async {
    final userId = _userId ?? AccountSession.instance.userId;
    _records.clear();
    _loaded = false;
    _userId = null;
    if (userId == null) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(AccountStorageKeys.syncState(userId));
    } catch (e) {
      debugPrint('ChapterSyncStateStore clearForLogout: $e');
    }
  }

  Future<void> _persist() async {
    final userId = _userId;
    if (userId == null || !_loaded) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        AccountStorageKeys.syncState(userId),
        jsonEncode({
          for (final entry in _records.entries) entry.key: entry.value.toJson(),
        }),
      );
    } catch (e) {
      debugPrint('ChapterSyncStateStore persist error: $e');
    }
  }
}
