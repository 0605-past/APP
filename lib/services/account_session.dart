import 'package:flutter/foundation.dart';

/// 一次非同步工作開始時綁定的帳號世代。
class AccountToken {
  final String? userId;
  final int generation;

  const AccountToken({required this.userId, required this.generation});
}

/// 目前登入帳號與世代。登出或換帳號時遞增，舊回呼不得再寫入。
class AccountSession extends ChangeNotifier {
  AccountSession._();
  static final AccountSession instance = AccountSession._();

  String? _userId;
  int _generation = 0;
  bool _syncBlocked = false;
  Future<void> Function()? _stopRecording;
  Future<bool> Function()? _flushEditor;

  String? get userId => _userId;
  int get generation => _generation;
  bool get syncBlocked => _syncBlocked;
  bool get isBound => _userId != null && _userId!.isNotEmpty;

  AccountToken capture() =>
      AccountToken(userId: _userId, generation: _generation);

  bool isCurrent(AccountToken token) =>
      token.generation == _generation && token.userId == _userId;

  bool get canSync => isBound && !_syncBlocked;

  void bind(String? userId) {
    if (_userId == userId) return;
    _userId = (userId == null || userId.isEmpty) ? null : userId;
    _generation++;
    notifyListeners();
  }

  void blockSync() {
    _syncBlocked = true;
    _generation++;
    notifyListeners();
  }

  void unblockSync() {
    if (!_syncBlocked) return;
    _syncBlocked = false;
    notifyListeners();
  }

  void attachEditor({
    Future<void> Function()? stopRecording,
    Future<bool> Function()? flushEditor,
  }) {
    _stopRecording = stopRecording;
    _flushEditor = flushEditor;
  }

  void detachEditor() {
    _stopRecording = null;
    _flushEditor = null;
  }

  Future<void> stopActiveRecording() async {
    final stop = _stopRecording;
    if (stop != null) await stop();
  }

  Future<bool> flushActiveEditor() async {
    final flush = _flushEditor;
    if (flush == null) return true;
    return flush();
  }
}
