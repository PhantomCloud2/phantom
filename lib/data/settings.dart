import 'package:phantom/utils/local_storage.dart';

class AppSettings {
  // static const String _namespace = 'AppSettings';
  static AppSettings? _instance;

  static final isGlobalMode = create<bool>('isGlobalMode', false);
  static final proxyMode = create<String>('proxyMode', 'mixed');
  static final listenPort = create<int>('listenPort', 65533);
  // static final userName = create<String>('userName', '');
  // static final fontSize = create<double>('fontSize', 14.0);

  static final language = create<String>('locale', 'zhCn');

  AppSettings._();
  static AppSettings get instance {
    _instance ??= AppSettings._();
    return _instance!;
  }
}
