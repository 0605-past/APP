import 'package:shared_preferences/shared_preferences.dart';

/// 記住編輯器左右側欄展開／收闔狀態
class PanelLayoutStore {
  PanelLayoutStore._();
  static final PanelLayoutStore instance = PanelLayoutStore._();

  static const _leftExpandedKey = 'editor_left_panel_expanded';
  static const _rightExpandedKey = 'editor_right_panel_expanded';

  bool _leftExpanded = true;
  bool _rightExpanded = true;
  bool _loaded = false;

  bool get leftExpanded => _leftExpanded;
  bool get rightExpanded => _rightExpanded;
  bool get isLoaded => _loaded;

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    _leftExpanded = prefs.getBool(_leftExpandedKey) ?? true;
    _rightExpanded = prefs.getBool(_rightExpandedKey) ?? true;
    _loaded = true;
  }

  Future<void> setLeftExpanded(bool value) async {
    _leftExpanded = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_leftExpandedKey, value);
  }

  Future<void> setRightExpanded(bool value) async {
    _rightExpanded = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_rightExpandedKey, value);
  }
}
