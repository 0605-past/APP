import 'package:flutter/material.dart';

import '../../config/supabase_config.dart';
import '../../services/account_session.dart';
import '../../services/auth_service.dart';
import '../../services/chapter_content_store.dart';
import '../../services/chapter_sync_state_store.dart';
import '../../services/closed_event_store.dart';
import '../../services/course_store.dart';
import '../../services/legacy_cache_quarantine.dart';
import '../../services/recent_session_store.dart';
import '../../services/supabase_service.dart';
import '../home_page.dart';
import 'login_page.dart';

/// 未登入顯示 Login；已登入顯示 Home（並依帳號重載課程）
class AuthGate extends StatefulWidget {
  const AuthGate({super.key});

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  String? _lastUserId;
  bool _binding = false;

  @override
  void initState() {
    super.initState();
    AuthService.instance.addListener(_onAuthChanged);
    AuthService.instance.startListening();
    _onAuthChanged();
  }

  @override
  void dispose() {
    AuthService.instance.removeListener(_onAuthChanged);
    super.dispose();
  }

  void _onAuthChanged() {
    final uid = AuthService.instance.userId;
    if (uid != null && uid != _lastUserId) {
      _lastUserId = uid;
      _binding = true;
      AccountSession.instance.bind(uid);
      AccountSession.instance.unblockSync();
      unawaitedBind(uid);
    } else if (uid == null && _lastUserId != null) {
      _lastUserId = null;
      AccountSession.instance.bind(null);
      CourseStore.instance.clearForLogout();
      ChapterContentStore.instance.clearForLogout();
      ChapterSyncStateStore.instance.clearForLogout();
      RecentSessionStore.instance.clearForLogout();
      ClosedEventStore.instance.clearForLogout();
    }
    if (mounted) setState(() {});
  }

  Future<void> unawaitedBind(String uid) async {
    await LegacyCacheQuarantine.isolateUnscopedCaches();
    if (AuthService.instance.userId != uid) return;
    await CourseStore.instance.bindUser(uid);
    await ChapterContentStore.instance.bindUser(uid);
    await ChapterSyncStateStore.instance.bindUser(uid);
    await RecentSessionStore.instance.bindUser(uid);
    await ClosedEventStore.instance.bindUser(uid);
    if (!mounted) return;
    if (AuthService.instance.userId == uid) {
      setState(() => _binding = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!SupabaseConfig.isConfigured || !SupabaseService.isReady) {
      return const LoginPage();
    }
    if (!AuthService.instance.isSignedIn) {
      return const LoginPage();
    }
    if (_binding) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }
    return const HomePage();
  }
}
