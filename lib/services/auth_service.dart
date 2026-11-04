import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'supabase_service.dart';

/// Email／密碼登入狀態（含信箱 OTP 驗證）
class AuthService extends ChangeNotifier {
  AuthService._();
  static final AuthService instance = AuthService._();

  bool _listening = false;

  User? get currentUser =>
      SupabaseService.isReady ? Supabase.instance.client.auth.currentUser : null;

  Session? get session =>
      SupabaseService.isReady ? Supabase.instance.client.auth.currentSession : null;

  bool get isSignedIn => currentUser != null;

  String? get userId => currentUser?.id;

  String? get email => currentUser?.email;

  void startListening() {
    if (_listening || !SupabaseService.isReady) return;
    _listening = true;
    Supabase.instance.client.auth.onAuthStateChange.listen((data) {
      notifyListeners();
    });
  }

  Future<AuthResponse> signUp({
    required String email,
    required String password,
    String? displayName,
  }) async {
    final response = await Supabase.instance.client.auth.signUp(
      email: email.trim(),
      password: password,
      data: {
        if (displayName != null && displayName.trim().isNotEmpty)
          'display_name': displayName.trim(),
      },
    );
    notifyListeners();
    return response;
  }

  Future<AuthResponse> signIn({
    required String email,
    required String password,
  }) async {
    final response = await Supabase.instance.client.auth.signInWithPassword(
      email: email.trim(),
      password: password,
    );
    notifyListeners();
    return response;
  }

  /// 用郵件裡的數字驗證碼完成註冊確認
  Future<AuthResponse> verifySignupOtp({
    required String email,
    required String token,
  }) async {
    final response = await Supabase.instance.client.auth.verifyOTP(
      email: email.trim(),
      token: token.trim(),
      type: OtpType.signup,
    );
    notifyListeners();
    return response;
  }

  /// 重新寄送註冊驗證碼
  Future<void> resendSignupOtp({required String email}) async {
    await Supabase.instance.client.auth.resend(
      type: OtpType.signup,
      email: email.trim(),
    );
  }

  Future<void> signOut() async {
    if (!SupabaseService.isReady) return;
    await Supabase.instance.client.auth.signOut();
    notifyListeners();
  }
}
