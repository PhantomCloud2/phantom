import 'package:phantom/utils/local_storage.dart';

class AppSettings {
  // static const String _namespace = 'AppSettings';
  static AppSettings? _instance;

  static final isGlobalMode = create<bool>('isGlobalMode', false);
  static final proxyMode = create<String>('proxyMode', 'mixed');
  // static final userName = create<String>('userName', '');
  // static final maxRetries = create<int>('maxRetries', 3);
  // static final fontSize = create<double>('fontSize', 14.0);

  AppSettings._();
  static AppSettings get instance {
    _instance ??= AppSettings._();
    return _instance!;
  }
}
