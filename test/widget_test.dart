import 'package:flutter_test/flutter_test.dart';
import 'package:phantom/gen/translations.g.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('Translation locales configuration test', () {
    expect(AppLocale.values, contains(AppLocale.en));
    expect(AppLocale.values, contains(AppLocale.zhCn));
    expect(AppLocale.en.languageCode, 'en');
    expect(AppLocale.zhCn.languageCode, 'zh');
    expect(AppLocale.zhCn.countryCode, 'CN');
  });

  test('TranslationsEn instance build test', () {
    final translations = AppLocale.en.buildSync();
    expect(translations.general.appTitle, 'Phantom');
    expect(translations.menu.connect, isNotEmpty);
  });
}
