import 'package:phantom/view/phantom/app.dart';
import 'package:phantom/config/brand_config.dart';
import 'package:phantom/config/brand_ui_config.dart';
import 'package:phantom/bootstrap.dart';

Future<void> main() async {
  await bootstrapApplication(
    brand: BrandConfig.phantom,
    uiConfig: BrandUiConfig.phantom,
    appBuilder: (_) => const PhantomApp(),
  );
}
