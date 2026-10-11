import 'package:phantom/utils/local_storage.dart';

class AppSettings {
  // static const String _namespace = 'AppSettings';
  static AppSettings? _instance;

  static final isFirstLaunch = create<bool>('isFirstLaunch', true);
  static final token = create<String>('token', '');
  static final isGlobalMode = create<bool>('isGlobalMode', false);
  static final proxyMode = create<String>('proxyMode', 'mixed');
  static final listenPort = create<int>('listenPort', 65533);
  static final safeDns = create<bool>('safeDns', true);
  // static final userName = create<String>('userName', '');
  // static final fontSize = create<double>('fontSize', 14.0);

  static final language = create<String>('locale', 'zhCn');
  // 离线模式使用的未解密订阅缓存，读写请通过 OfflineSubStorage
  static final offlineEncryptedSub = create<String>('offline_encrypted_sub', '');

  AppSettings._();
  static AppSettings get instance {
    _instance ??= AppSettings._();
    return _instance!;
  }
}
