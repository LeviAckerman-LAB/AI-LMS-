/*
 * FILE: theme_controller.dart
 * PURPOSE: Manages Light and Dark ThemeMode state and persists the user's
 *          selection locally using SharedPreferences.
 * INPUT: User toggle actions or saved theme key (`ai_lms_theme_mode`).
 * PROCESS: Loads saved mode on startup, updates `themeMode`, notifies
 *          listeners, and writes changes to SharedPreferences.
 * OUTPUT: Exposes `ThemeController.instance` with `themeMode`, `isDark`,
 *         `load()`, `setThemeMode()`, and `toggle()`.
 */

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class ThemeController extends ChangeNotifier {
  ThemeController._();

  static final ThemeController instance = ThemeController._();

  static const String _storageKey = 'ai_lms_theme_mode';

  ThemeMode _themeMode = ThemeMode.light;

  ThemeMode get themeMode {
    return _themeMode;
  }

  bool get isDark {
    return _themeMode == ThemeMode.dark;
  }

  Future<void> load() async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final String? saved = prefs.getString(_storageKey);
      if (saved == 'dark') {
        _themeMode = ThemeMode.dark;
        notifyListeners();
      } else if (saved == 'light') {
        _themeMode = ThemeMode.light;
        notifyListeners();
      }
    } catch (error) {
      return;
    }
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    if (_themeMode == mode) {
      return;
    }
    _themeMode = mode;
    notifyListeners();
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final String serialized = mode == ThemeMode.dark ? 'dark' : 'light';
      await prefs.setString(_storageKey, serialized);
    } catch (error) {
      return;
    }
  }

  Future<void> toggle() async {
    if (_themeMode == ThemeMode.dark) {
      await setThemeMode(ThemeMode.light);
    } else {
      await setThemeMode(ThemeMode.dark);
    }
  }
}
