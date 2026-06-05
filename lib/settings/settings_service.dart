import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class SettingsService extends ChangeNotifier {
  static const String _themeKey = 'theme_mode';
  static const String _trashRetentionKey = 'trash_retention_days';

  ThemeMode _themeMode = ThemeMode.dark; // BunkerFile oscuro por defecto
  int _defaultTrashRetentionDays = 30;

  ThemeMode get themeMode => _themeMode;
  int get defaultTrashRetentionDays => _defaultTrashRetentionDays;
  int get trashRetentionDays => _defaultTrashRetentionDays;

  SettingsService() {
    _loadSettings();
  }

  Future<void> _loadSettings() async {
    final prefs = await SharedPreferences.getInstance();
    
    // Load Theme
    final themeStr = prefs.getString(_themeKey);
    if (themeStr != null) {
      if (themeStr == 'light') _themeMode = ThemeMode.light;
      if (themeStr == 'dark') _themeMode = ThemeMode.dark;
    }

    // Load Trash Retention
    _defaultTrashRetentionDays = prefs.getInt(_trashRetentionKey) ?? 30;

    notifyListeners();
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    if (_themeMode == mode) return;
    _themeMode = mode;
    notifyListeners();

    final prefs = await SharedPreferences.getInstance();
    String modeStr = 'system';
    if (mode == ThemeMode.light) modeStr = 'light';
    if (mode == ThemeMode.dark) modeStr = 'dark';
    await prefs.setString(_themeKey, modeStr);
  }

  Future<void> setDefaultTrashRetentionDays(int days) async {
    if (_defaultTrashRetentionDays == days) return;
    _defaultTrashRetentionDays = days;
    notifyListeners();

    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_trashRetentionKey, days);
  }
}
