import 'package:phantom/utils/local_storage.dart';

class AppSettings {
  // static const String _namespace = 'AppSettings';
  static AppSettings? _instance;

  static final isFirstLaunch = create<bool>('isFirstLaunch', true);
  static final token = create<String>('token', '');
  static final isGlobalMode = create<bool>('isGlobalMode', false);
  static final proxyMode = create<String>('proxyMode', 'mixed');
  static final listenPort = create<int>('listenPort', 65532);
  static final safeDns = create<bool>('safeDns', true);
  // static final userName = create<String>('userName', '');
  // static final fontSize = create<double>('fontSize', 14.0);

  static final language = create<String>('locale', 'zhCn');

  AppSettings._();
  static AppSettings get instance {
    _instance ??= AppSettings._();
    return _instance!;
  }
}
