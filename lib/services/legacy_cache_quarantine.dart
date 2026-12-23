import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'account_storage_keys.dart';

/// 把舊版未區分帳號的快取搬到隔離區。
/// 不刪除隔離資料，也不把它歸給目前登入者。
class LegacyCacheQuarantine {
  static Future<void> isolateUnscopedCaches() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await _isolate(
        prefs,
        legacyKey: AccountStorageKeys.legacyCourses,
        quarantineKey: AccountStorageKeys.quarantineCourses,
      );
      await _isolate(
        prefs,
        legacyKey: AccountStorageKeys.legacyChapters,
        quarantineKey: AccountStorageKeys.quarantineChapters,
      );
      await _isolate(
        prefs,
        legacyKey: AccountStorageKeys.legacyRecent,
        quarantineKey: AccountStorageKeys.quarantineRecent,
      );
    } catch (e) {
      debugPrint('LegacyCacheQuarantine failed: $e');
    }
  }

  static Future<void> _isolate(
    SharedPreferences prefs, {
    required String legacyKey,
    required String quarantineKey,
  }) async {
    final raw = prefs.getString(legacyKey);
    if (raw == null || raw.isEmpty) return;
    final existing = prefs.getString(quarantineKey);
    if (existing == null || existing.isEmpty) {
      await prefs.setString(quarantineKey, raw);
    }
    await prefs.remove(legacyKey);
  }
}
