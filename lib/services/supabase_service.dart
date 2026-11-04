import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../config/supabase_config.dart';

/// 全域 Supabase 初始化
class SupabaseService {
  SupabaseService._();

  static bool _initialized = false;

  static bool get isReady => _initialized && SupabaseConfig.isConfigured;

  static SupabaseClient get client {
    if (!_initialized) {
      throw StateError('Supabase 尚未初始化');
    }
    return Supabase.instance.client;
  }

  static Future<void> ensureInitialized() async {
    if (_initialized) return;
    if (!SupabaseConfig.isConfigured) {
      debugPrint(
        'Supabase 未設定：請加 --dart-define=SUPABASE_URL=... '
        '--dart-define=SUPABASE_ANON_KEY=...',
      );
      return;
    }
    await Supabase.initialize(
      url: SupabaseConfig.url,
      publishableKey: SupabaseConfig.anonKey,
    );
    _initialized = true;
    debugPrint('Supabase initialized: ${SupabaseConfig.url}');
  }
}
