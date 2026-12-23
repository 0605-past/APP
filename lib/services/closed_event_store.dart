import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'account_session.dart';
import 'account_storage_keys.dart';

/// 已從筆記拿掉、但舊辨識事件仍可能重送的事件鍵。依帳號與章節保存。
class ClosedEventStore {
  ClosedEventStore._();
  static final ClosedEventStore instance = ClosedEventStore._();

  final Map<String, Set<String>> _byChapter = {};
  String? _userId;
  bool _loaded = false;

  Future<void> bindUser(String? userId) async {
    if (_userId == userId && _loaded) return;
    _userId = userId;
    _byChapter.clear();
    _loaded = false;
    if (userId == null || userId.isEmpty) return;
    await _load();
  }

  Set<String> keysFor(String chapterId) =>
      Set<String>.from(_byChapter[chapterId] ?? const <String>{});

  Future<void> replace(String chapterId, Set<String> keys) async {
    await bindUser(AccountSession.instance.userId);
    if (_userId == null) return;
    _byChapter[chapterId] = Set<String>.from(keys);
    await _persist();
  }

  Future<void> clearForLogout() async {
    final userId = _userId ?? AccountSession.instance.userId;
    _byChapter.clear();
    _loaded = false;
    _userId = null;
    if (userId == null) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(AccountStorageKeys.closedEvents(userId));
    } catch (e) {
      debugPrint('ClosedEventStore clearForLogout: $e');
    }
  }

  Future<void> _load() async {
    final userId = _userId;
    if (userId == null) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(AccountStorageKeys.closedEvents(userId));
      _byChapter.clear();
      if (raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw);
        if (decoded is Map) {
          for (final entry in decoded.entries) {
            final values = entry.value;
            if (values is List) {
              _byChapter[entry.key.toString()] = {
                for (final item in values) item.toString(),
              };
            }
          }
        }
      }
    } catch (e) {
      debugPrint('ClosedEventStore load error: $e');
      _byChapter.clear();
    }
    _loaded = true;
  }

  Future<void> _persist() async {
    final userId = _userId;
    if (userId == null || !_loaded) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        AccountStorageKeys.closedEvents(userId),
        jsonEncode({
          for (final entry in _byChapter.entries)
            entry.key: entry.value.toList(),
        }),
      );
    } catch (e) {
      debugPrint('ClosedEventStore persist error: $e');
    }
  }
}
