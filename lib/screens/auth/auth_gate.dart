import 'package:flutter/material.dart';

import '../../config/supabase_config.dart';
import '../../services/auth_service.dart';
import '../../services/course_store.dart';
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
      // 換帳號：清掉上一帳號的「繼續上課」本機紀錄
      RecentSessionStore.instance.clear();
      CourseStore.instance.reloadForUser();
    } else if (uid == null && _lastUserId != null) {
      _lastUserId = null;
      CourseStore.instance.clearForLogout();
      RecentSessionStore.instance.clear();
    }
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    if (!SupabaseConfig.isConfigured || !SupabaseService.isReady) {
      return const LoginPage();
    }
    if (!AuthService.instance.isSignedIn) {
      return const LoginPage();
    }
    return const HomePage();
  }
}
