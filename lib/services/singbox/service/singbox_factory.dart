import 'package:phantom/config/brand_config.dart';
import 'package:phantom/services/singbox/service/ffi_singbox_service.dart';
import 'package:phantom/services/singbox/service/macos_singbox_service.dart';
import 'package:phantom/services/singbox/service/platform_singbox_service.dart';
import 'package:phantom/services/singbox/service/singbox_service.dart';

/// Native implementation selection belongs to application assembly.
SingboxService createSingboxService(String os, {AppBrandConfig? brand}) =>
    switch (os) {
      'android' || 'ios' => PlatformSingboxService(),
      'macos' => MacosSingboxService(brand: brand ?? BrandConfig.current),
      'linux' || 'windows' => FFISingboxService(),
      _ => throw UnsupportedError('Unsupported platform: $os'),
    };
