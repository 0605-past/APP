import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../config/supabase_config.dart';
import '../../services/auth_service.dart';
import '../../theme/app_theme.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _nameCtrl = TextEditingController();
  final _otpCtrl = TextEditingController();

  bool _isRegister = false;
  bool _awaitingOtp = false;
  bool _busy = false;
  bool _obscure = true;
  String? _error;
  String? _info;

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    _nameCtrl.dispose();
    _otpCtrl.dispose();
    super.dispose();
  }

  Future<void> _submitCredentials() async {
    if (!SupabaseConfig.isConfigured) {
      setState(() {
        _error =
            '尚未設定 Supabase。請用 --dart-define=SUPABASE_URL 與 SUPABASE_ANON_KEY 啟動 App。';
      });
      return;
    }

    final email = _emailCtrl.text.trim();
    final password = _passwordCtrl.text;
    if (email.isEmpty || password.length < 6) {
      setState(() => _error = '請輸入有效 Email，密碼至少 6 碼');
      return;
    }

    setState(() {
      _busy = true;
      _error = null;
      _info = null;
    });

    try {
      if (_isRegister) {
        final res = await AuthService.instance.signUp(
          email: email,
          password: password,
          displayName: _nameCtrl.text.trim(),
        );
        if (res.session != null) {
          // 未開信箱驗證：直接進入
          return;
        }
        setState(() {
          _awaitingOtp = true;
          _info =
              '若沒收到信：免費方案只寄給組織成員。請在 Supabase 關掉 Confirm email，或用 SQL 確認此帳號。';
        });
      } else {
        await AuthService.instance.signIn(email: email, password: password);
      }
    } on AuthException catch (e) {
      final msg = e.message.toLowerCase();
      if (msg.contains('email not confirmed') ||
          msg.contains('email_not_confirmed')) {
        setState(() {
          _awaitingOtp = true;
          _info = null;
          _error = null;
        });
        await _resendOtp(silent: true);
      } else {
        setState(() => _error = e.message);
      }
    } catch (e) {
      setState(() => _error = '操作失敗：$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _submitOtp() async {
    final email = _emailCtrl.text.trim();
    final token = _otpCtrl.text.trim();
    if (token.length < 6) {
      setState(() => _error = '請輸入信箱裡的驗證碼（通常 6～8 位數字）');
      return;
    }

    setState(() {
      _busy = true;
      _error = null;
    });

    try {
      await AuthService.instance.verifySignupOtp(email: email, token: token);
      // AuthGate 會因 session 進入首頁
    } on AuthException catch (e) {
      setState(() => _error = e.message);
    } catch (e) {
      setState(() => _error = '驗證失敗：$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _resendOtp({bool silent = false}) async {
    final email = _emailCtrl.text.trim();
    if (email.isEmpty) {
      setState(() => _error = '請先填 Email');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
      if (!silent) _info = null;
    });
    try {
      await AuthService.instance.resendSignupOtp(email: email);
      if (mounted) {
        setState(() => _info = silent ? null : '已重寄');
      }
    } on AuthException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (e) {
      if (mounted) setState(() => _error = '重寄失敗：$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final title = _awaitingOtp
        ? '請輸入驗證碼'
        : (_isRegister ? '建立帳號' : '登入你的帳戶');

    return Scaffold(
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Card(
            margin: const EdgeInsets.all(24),
            child: Padding(
              padding: const EdgeInsets.all(28),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    '智慧課堂筆記',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    title,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 24),
                  if (!SupabaseConfig.isConfigured)
                    Container(
                      padding: const EdgeInsets.all(12),
                      margin: const EdgeInsets.only(bottom: 16),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.errorContainer,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        'Supabase 未設定。見 supabase/README.md',
                        style: TextStyle(
                          color: theme.colorScheme.onErrorContainer,
                        ),
                      ),
                    ),
                  if (_awaitingOtp) ...[
                    TextField(
                      controller: _otpCtrl,
                      decoration: const InputDecoration(
                        labelText: '驗證碼',
                        border: OutlineInputBorder(),
                      ),
                      keyboardType: TextInputType.number,
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                      ],
                      textInputAction: TextInputAction.done,
                      onSubmitted: (_) => _submitOtp(),
                      autofocus: true,
                    ),
                  ] else ...[
                    if (_isRegister) ...[
                      TextField(
                        controller: _nameCtrl,
                        decoration: const InputDecoration(
                          labelText: '顯示名稱（選填）',
                          border: OutlineInputBorder(),
                        ),
                        textInputAction: TextInputAction.next,
                      ),
                      const SizedBox(height: 12),
                    ],
                    TextField(
                      controller: _emailCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Email',
                        border: OutlineInputBorder(),
                      ),
                      keyboardType: TextInputType.emailAddress,
                      textInputAction: TextInputAction.next,
                      autofillHints: const [AutofillHints.email],
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _passwordCtrl,
                      decoration: InputDecoration(
                        labelText: '密碼',
                        border: const OutlineInputBorder(),
                        suffixIcon: IconButton(
                          icon: Icon(
                            _obscure
                                ? Icons.visibility_off
                                : Icons.visibility,
                          ),
                          onPressed: () =>
                              setState(() => _obscure = !_obscure),
                        ),
                      ),
                      obscureText: _obscure,
                      onSubmitted: (_) => _submitCredentials(),
                      autofillHints: const [AutofillHints.password],
                    ),
                  ],
                  if (_info != null) ...[
                    const SizedBox(height: 12),
                    Text(
                      _info!,
                      style: TextStyle(color: theme.colorScheme.primary),
                    ),
                  ],
                  if (_error != null) ...[
                    const SizedBox(height: 12),
                    Text(
                      _error!,
                      style: TextStyle(color: theme.colorScheme.error),
                    ),
                  ],
                  const SizedBox(height: 20),
                  FilledButton(
                    onPressed: _busy
                        ? null
                        : (_awaitingOtp ? _submitOtp : _submitCredentials),
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      backgroundColor: AppColors.accent,
                    ),
                    child: _busy
                        ? const SizedBox(
                            height: 20,
                            width: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Text(_awaitingOtp
                            ? '確認驗證碼'
                            : (_isRegister ? '註冊並寄驗證碼' : '登入')),
                  ),
                  if (_awaitingOtp) ...[
                    TextButton(
                      onPressed: _busy ? null : _resendOtp,
                      child: const Text('重寄驗證碼'),
                    ),
                    TextButton(
                      onPressed: _busy
                          ? null
                          : () => setState(() {
                                _awaitingOtp = false;
                                _otpCtrl.clear();
                                _error = null;
                                _info = null;
                              }),
                      child: const Text('返回'),
                    ),
                  ] else
                    TextButton(
                      onPressed: _busy
                          ? null
                          : () => setState(() {
                                _isRegister = !_isRegister;
                                _error = null;
                                _info = null;
                              }),
                      child: Text(
                        _isRegister ? '已有帳號？改為登入' : '還沒有帳號？註冊',
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
