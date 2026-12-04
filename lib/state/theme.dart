import 'package:material_ui/material_ui.dart';
import 'package:phantom/state/lifecycle.dart';
import 'package:phantom/state/preferences.dart';

/// 持久化并管理应用外观模式（跟随系统 / 浅色模式 / 深色模式）
class ThemeModeController extends StateController<ThemeMode> {
  static const String storageKey = 'themeMode';

  final Preferences preferences;

  ThemeModeController(this.preferences)
    : super(parse(preferences.read<String>(storageKey, 'system')));

  static ThemeMode parse(String raw) {
    switch (raw) {
      case 'light':
        return ThemeMode.light;
      case 'dark':
        return ThemeMode.dark;
      case 'system':
      default:
        return ThemeMode.system;
    }
  }

  static String serialize(ThemeMode mode) {
    switch (mode) {
      case ThemeMode.light:
        return 'light';
      case ThemeMode.dark:
        return 'dark';
      case ThemeMode.system:
        return 'system';
    }
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    if (state == mode) return;
    await preferences.write<String>(storageKey, serialize(mode));
    state = mode;
  }
}
