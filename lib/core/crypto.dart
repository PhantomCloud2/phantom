import 'package:phantom/config/brand_config.dart';

class AppCrypto {
  // AES-128 key and IV must be 16 bytes each (UTF-8)
  static const String aesKey = BrandConfig.aesKey;
  static const String aesIv = BrandConfig.aesIv;
}
