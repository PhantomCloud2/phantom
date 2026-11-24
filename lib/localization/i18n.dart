import 'package:material_ui/material_ui.dart';
import 'package:hooks_riverpod/legacy.dart' show ChangeNotifierProvider;
import 'package:phantom/config/brand_config.dart';
import 'package:phantom/gen/translations.g.dart';
import 'package:shared_preferences/shared_preferences.dart';

final i18nManagerProvider = ChangeNotifierProvider<I18nManager>(
  (ref) => I18nManager(),
);

/// 国际化管理类
class I18nManager extends ChangeNotifier {
  static final I18nManager _instance = I18nManager._internal();
  factory I18nManager() => _instance;
  I18nManager._internal();

  AppLocale _currentLocale = AppLocale.en;

  AppLocale get currentLocale => _currentLocale;

  /// 当前语言代码
  String get currentLanguageCode => _currentLocale.languageCode;

  /// 当前语言显示名称
  String languageName(String a) => switch (a) {
        'en' => 'English',
        'zh' || 'zh_CN' || 'zhCn' => '中文 (中国)',
        _ => a,
      };

  Locale get flutterLocale => _currentLocale.flutterLocale;

  /// 当前翻译实例
  Translations get translations => LocaleSettings.instance.currentTranslations;

  String get currentLanguageName => languageName(currentLanguageCode);

  /// 初始化语言设置
  Future<void> initialize({String? appName}) async {
    final prefs = await SharedPreferences.getInstance();
    final savedLocale = prefs.getString('locale');

    if (savedLocale != null) {
      // 保持向后兼容性
      if (savedLocale == 'zh') {
        _currentLocale = AppLocale.zhCn;
      } else {
        try {
          _currentLocale = AppLocale.values.byName(savedLocale);
        } catch (e) {
          _currentLocale = AppLocale.en;
        }
      }
    } else {
      // 使用设备默认语言
      _currentLocale = AppLocaleUtils.findDeviceLocale();
      prefs.setString('locale', _currentLocale.name);
    }

    // 设置全局语言
    await LocaleSettings.setLocale(_currentLocale);

    // 动态注入品牌名称
    final targetAppName = appName ?? BrandConfig.appName;
    if (targetAppName.isNotEmpty) {
      await applyBrandOverrides(targetAppName);
    }

    notifyListeners();
  }

  /// 动态覆盖所有支持语言的全局品牌名称（如 Nano、Phantom）
  Future<void> applyBrandOverrides(String appName) async {
    for (final locale in AppLocale.values) {
      await LocaleSettings.overrideTranslationsFromMap(
        locale: locale,
        isFlatMap: false,
        map: {
          'general': {
            'appTitle': appName,
          },
        },
      );
    }
  }

  /// 切换语言
  Future<void> changeLanguage(AppLocale locale) async {
    if (_currentLocale == locale) return;

    _currentLocale = locale;

    // 保存到本地存储
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('locale', locale.name);

    // 更新全局语言设置
    await LocaleSettings.setLocale(locale);

    notifyListeners();
  }

  /// 根据语言代码切换语言
  Future<void> changeLanguageByCode(String languageCode) async {
    try {
      final locale = AppLocale.values.firstWhere(
        (l) => l.languageCode == languageCode,
      );
      await changeLanguage(locale);
    } catch (e) {
      // 如果找不到对应的语言，使用英语作为默认
      await changeLanguage(AppLocale.en);
    }
  }

  /// 获取所有支持的语言
  List<AppLocale> get supportedLocales => AppLocale.values;
}

/// 国际化Provider Widget
class I18nProvider extends InheritedNotifier<I18nManager> {
  const I18nProvider({
    super.key,
    required super.child,
    required I18nManager super.notifier,
  });

  static I18nManager of(BuildContext context) {
    final provider = context.dependOnInheritedWidgetOfExactType<I18nProvider>();
    assert(provider != null, 'I18nProvider not found in context');
    return provider!.notifier!;
  }

  static I18nManager? maybeOf(BuildContext context) {
    final provider = context.dependOnInheritedWidgetOfExactType<I18nProvider>();
    return provider?.notifier;
  }
}

/// 便捷的翻译访问扩展
extension I18nExtension on BuildContext {
  /// 获取当前语言
  AppLocale get currentLocale => I18nProvider.of(this).currentLocale;

  /// 切换语言
  Future<void> changeLanguage(AppLocale locale) async {
    await I18nProvider.of(this).changeLanguage(locale);
  }

  /// 获取I18n管理器
  I18nManager get i18n => I18nProvider.of(this);
}

/// 全局翻译访问器（用于非Widget环境）
class GlobalI18n {
  static I18nManager get instance => I18nManager();

  static Translations get t => LocaleSettings.instance.currentTranslations;

  static AppLocale get currentLocale => LocaleSettings.currentLocale;

  static Future<void> changeLanguage(AppLocale locale) async {
    await I18nManager().changeLanguage(locale);
  }
}
