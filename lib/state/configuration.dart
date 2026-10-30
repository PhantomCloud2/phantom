import 'package:phantom/state/lifecycle.dart';
import 'package:phantom/config/brand_config.dart';
import 'package:phantom/services/apis/index.dart';
import 'package:phantom/services/device_info.dart';
import 'package:phantom/services/http_client.dart';
import 'package:phantom/models/index.dart';

class ConfigurationState {
  final String backendUrl, chatUrl, owUrl, iosUrl, storeUrl;
  final CommonConfig? common;
  final AppDeviceInfo? device;
  const ConfigurationState({
    this.backendUrl = '',
    this.chatUrl = BrandConfig.fallbackChatUrl,
    this.owUrl = '',
    this.iosUrl = '',
    this.storeUrl = '',
    this.common,
    this.device,
  });
}

class ConfigurationController extends StateController<ConfigurationState> {
  final HttpClient http;
  final CommonService api;
  final Future<AppDeviceInfo> Function() deviceInfo;
  ConfigurationController(this.http, this.api, this.deviceInfo)
    : super(ConfigurationState(chatUrl: BrandConfig.defaultChatUrl));
  Future<void> initialize(
    Map<String, dynamic> config,
    String token,
    String language,
  ) async {
    final device = await deviceInfo();
    http.dio.options.baseUrl = config['url'] as String;
    http.dio.options.headers['User-Agent'] =
        '${BrandConfig.current.httpUserAgent}/${device.version} (${device.os}; ${device.osVersion})';
    http.dio.options.headers['Content-Language'] = language == 'zh'
        ? 'zh-CN'
        : language;
    if (token.isNotEmpty) http.dio.options.headers['Authorization'] = token;
    final official = config['owUrl'] as String? ?? '';
    final ios = config['iosUrl'] as String? ?? official;
    state = ConfigurationState(
      backendUrl: config['url'],
      device: device,
      chatUrl: (config['chatUrl'] as String?)?.isNotEmpty == true
          ? config['chatUrl']
          : BrandConfig.defaultChatUrl,
      owUrl: official,
      iosUrl: ios,
      storeUrl: config['storeUrl'] as String? ?? ios,
    );
    await fetchCommonConfig();
  }

  Future<void> fetchCommonConfig() async {
    final response = await api.getCommonConfig();
    state = ConfigurationState(
      backendUrl: state.backendUrl,
      chatUrl: state.chatUrl,
      owUrl: state.owUrl,
      iosUrl: state.iosUrl,
      storeUrl: state.storeUrl,
      device: state.device,
      common: response.data,
    );
  }
}
