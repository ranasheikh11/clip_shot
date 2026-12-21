import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// User preferences, persisted with shared_preferences.
class SettingsService extends ChangeNotifier {
  SettingsService._(this._prefs) {
    _themeMode = ThemeMode.values.firstWhere(
      (m) => m.name == _prefs.getString(_kTheme),
      orElse: () => ThemeMode.system,
    );
    _autoCopyText = _prefs.getBool(_kAutoCopy) ?? true;
    _saveToHistory = _prefs.getBool(_kSave) ?? true;
    _globalShortcut = _prefs.getBool(_kShortcut) ?? true;
    _ocrLanguage = _prefs.getString(_kLang) ?? 'auto';
    _historyLimit = _prefs.getInt(_kLimit) ?? 200;
  }

  static Future<SettingsService> load() async =>
      SettingsService._(await SharedPreferences.getInstance());

  static const _kTheme = 'settings.theme';
  static const _kAutoCopy = 'settings.autoCopy';
  static const _kSave = 'settings.saveToHistory';
  static const _kShortcut = 'settings.globalShortcut';
  static const _kLang = 'settings.ocrLanguage';
  static const _kLimit = 'settings.historyLimit';

  final SharedPreferences _prefs;

  late ThemeMode _themeMode;
  late bool _autoCopyText;
  late bool _saveToHistory;
  late bool _globalShortcut;
  late String _ocrLanguage;
  late int _historyLimit;

  ThemeMode get themeMode => _themeMode;

  /// Copy recognised text to the clipboard as soon as a capture is read.
  bool get autoCopyText => _autoCopyText;

  /// Keep captures in History.
  bool get saveToHistory => _saveToHistory;

  /// Register the system-wide capture hotkey (desktop).
  bool get globalShortcut => _globalShortcut;

  /// Language id from [OcrLanguage], or 'auto'.
  String get ocrLanguage => _ocrLanguage;

  /// Max non-favourite captures kept (0 = unlimited).
  int get historyLimit => _historyLimit;

  void setThemeMode(ThemeMode v) => _set(_kTheme, v.name, () => _themeMode = v);
  void setAutoCopyText(bool v) => _set(_kAutoCopy, v, () => _autoCopyText = v);
  void setSaveToHistory(bool v) => _set(_kSave, v, () => _saveToHistory = v);
  void setGlobalShortcut(bool v) => _set(_kShortcut, v, () => _globalShortcut = v);
  void setOcrLanguage(String v) => _set(_kLang, v, () => _ocrLanguage = v);
  void setHistoryLimit(int v) => _set(_kLimit, v, () => _historyLimit = v);

  void _set(String key, Object value, VoidCallback apply) {
    apply();
    if (value is bool) {
      _prefs.setBool(key, value);
    } else if (value is int) {
      _prefs.setInt(key, value);
    } else if (value is String) {
      _prefs.setString(key, value);
    }
    notifyListeners();
  }
}
