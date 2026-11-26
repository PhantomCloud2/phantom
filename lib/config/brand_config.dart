/// 品牌专属配置接口
abstract class AppBrandConfig {
  const AppBrandConfig();

  String get appName;
  String get httpUserAgent => 'Phantom';
  int get defaultListenPort;
  List<String> get serviceUrls;
  List<String> get retryServiceUrls;
  String get defaultChatUrl;
  String get telegramChannelUrl;
  String get aesKey;
  String get aesIv;
}

/// 品牌全局常量与静态访问器
class BrandConfig {
  const BrandConfig._();

  // 编译期兜底常量
  static const String defaultAppName = 'Phantom';
  static const int fallbackListenPort = 65533;
  static const String fallbackChatUrl = 'https://8.217.204.148/api/chat.html';
  static const String aesKey = 'PhaNtomAESKey123';
  static const String aesIv = 'PhantomInitVec16';

  /// 当前运行时的全局品牌配置引用
  static AppBrandConfig current = const PhantomBrandConfig();

  static String get appName => current.appName;
  static int get defaultListenPort => current.defaultListenPort;
  static List<String> get serviceUrls => current.serviceUrls;
  static List<String> get retryServiceUrls => current.retryServiceUrls;
  static String get defaultChatUrl => current.defaultChatUrl;
  static String get telegramChannelUrl => current.telegramChannelUrl;
  static String get httpUserAgent => current.httpUserAgent;

  static const AppBrandConfig phantom = PhantomBrandConfig();
  static const AppBrandConfig nano = NanoBrandConfig();
}

/// Phantom 品牌配置
class PhantomBrandConfig extends AppBrandConfig {
  const PhantomBrandConfig();

  @override
  String get appName => 'Phantom';

  @override
  int get defaultListenPort => 65533;

  @override
  List<String> get serviceUrls => const [
        'https://8.217.204.148/api/u.json',
        'https://phantomapi.oss-ap-northeast-1.aliyuncs.com/u.json',
        'http://8.217.204.148:8080/u.json',
        'https://54.37.159.199:8443/u.json',
      ];

  @override
  List<String> get retryServiceUrls => const [
        'https://sharechain.qq.com/eac80b576d02648f4cf36d63b8099cc6?qq_aio_chat_type=3',
      ];

  @override
  String get defaultChatUrl => 'https://8.217.204.148/api/chat.html';

  @override
  String get telegramChannelUrl => 'https://t.me/+4lJv0rPdfJVjNzQ1';

  @override
  String get aesKey => BrandConfig.aesKey;

  @override
  String get aesIv => BrandConfig.aesIv;
}

/// Nano 品牌配置
class NanoBrandConfig extends AppBrandConfig {
  const NanoBrandConfig();

  @override
  String get appName => 'Nano';

  @override
  int get defaultListenPort => 65532;

  @override
  List<String> get serviceUrls => const [
        // 'http://amaoe.52edu.men/u.json',
        'https://47.76.194.59/u.json',
        'https://nanoapi.oss-ap-northeast-1.aliyuncs.com/u.json',
        'http://47.76.194.59:8080/u.json',
        'https://54.37.159.199/u_nano.json',
      ];

  @override
  List<String> get retryServiceUrls => const [
        'https://sharechain.qq.com/a828c997457b9e5a690f6ac634d84df0?qq_aio_chat_type=3',
      ];

  @override
  String get defaultChatUrl => 'http://47.86.33.31/chat/';

  @override
  String get telegramChannelUrl => 'https://t.me/+pQJCwoibS-pmOWI1';

  @override
  String get aesKey => BrandConfig.aesKey;

  @override
  String get aesIv => BrandConfig.aesIv;
}
