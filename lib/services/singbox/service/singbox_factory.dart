import 'package:phantom/services/singbox/service/ffi_singbox_service.dart';
import 'package:phantom/services/singbox/service/platform_singbox_service.dart';
import 'package:phantom/services/singbox/service/singbox_service.dart';

/// Native implementation selection belongs to application assembly.
SingboxService createSingboxService(String os) => switch (os) {
  'android' || 'ios' => PlatformSingboxService(),
  'linux' || 'windows' || 'macos' => FFISingboxService(),
  _ => throw UnsupportedError('Unsupported platform: $os'),
};
