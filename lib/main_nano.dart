import 'package:phantom/view/nano/app.dart';
import 'package:phantom/config/brand_config.dart';
import 'package:phantom/config/brand_ui_config.dart';
import 'package:phantom/bootstrap.dart';

/// Nano 生产启动入口
Future<void> main() async {
  await bootstrapApplication(
    brand: BrandConfig.nano,
    uiConfig: BrandUiConfig.nano,
    appBuilder: (_) => const NanoApp(),
  );
}
