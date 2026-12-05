import 'dart:io';
import 'package:hooks_riverpod/legacy.dart' show ChangeNotifierProvider;
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:phantom/state/account.dart';
import 'package:phantom/state/app_state.dart';
import 'package:phantom/state/auto_start.dart';
import 'package:phantom/state/bootstrap.dart';
import 'package:phantom/state/configuration.dart';
import 'package:phantom/state/connection.dart';
import 'package:phantom/state/desktop_background.dart';
import 'package:phantom/state/preferences.dart';
import 'package:phantom/state/session.dart';
import 'package:phantom/state/settings.dart';
import 'package:phantom/state/theme.dart';
import 'package:phantom/config/brand_config.dart';
import 'package:phantom/services/apis/auth.dart';
import 'package:phantom/services/apis/device.dart';
import 'package:phantom/services/apis/index.dart';
import 'package:phantom/services/apis/invite.dart';
import 'package:phantom/services/apis/order.dart';
import 'package:phantom/services/apis/plan.dart';
import 'package:phantom/services/apis/ticket.dart';
import 'package:phantom/services/apis/user.dart';
import 'package:phantom/services/auto_start_service.dart';
import 'package:phantom/services/base_config.dart';
import 'package:phantom/services/desktop_background_service.dart';
import 'package:phantom/services/device_info.dart';
import 'package:phantom/services/http_client.dart';
import 'package:phantom/services/per_app_proxy_service.dart';
import 'package:phantom/services/pow_service.dart';
import 'package:phantom/services/singbox/service/singbox_service.dart';
import 'package:phantom/services/singbox/service/singbox_factory.dart';
import 'package:phantom/services/system_proxy_bypass.dart';
import 'package:phantom/utils/index.dart' show isPortInUse;

final preferencesProvider = Provider<Preferences>(
  (ref) => throw StateError(
    'Override preferencesProvider in the application entry point',
  ),
);
final deviceInfoProvider = Provider<Future<AppDeviceInfo> Function()>((ref) {
  Future<AppDeviceInfo>? cached;
  return () => cached ??= loadDeviceInfo();
});
final operatingSystemProvider = Provider<String>(
  (ref) => Platform.operatingSystem,
);
final tunSupportedProvider = Provider<bool>((ref) => true);
final portProbeProvider = Provider<Future<bool> Function(int)>(
  (ref) => isPortInUse,
);
final brandConfigProvider = Provider<AppBrandConfig>(
  (ref) => BrandConfig.current,
);
final Provider<HttpClient> httpClientProvider = Provider<HttpClient>((ref) {
  final client = HttpClient(
    onSessionExpired: (error) =>
        ref.read(sessionControllerProvider).expire(error),
    findProxy: (uri) {
      if (!ref.read(singboxStateProvider.exists)) return 'DIRECT';
      return HttpClient.formatMixedProxy(
        uri,
        ref.read(singboxStateProvider).activeMixedProxyPort,
      );
    },
  );
  ref.onDispose(() => client.dio.close());
  return client;
});
final authServiceProvider = Provider(
  (ref) => AuthService(ref.watch(httpClientProvider).dio),
);
final userServiceProvider = Provider(
  (ref) => UserService(ref.watch(httpClientProvider).dio),
);
final commonServiceProvider = Provider(
  (ref) => CommonService(ref.watch(httpClientProvider).dio),
);
final orderServiceProvider = Provider(
  (ref) => OrderService(ref.watch(httpClientProvider).dio),
);
final planServiceProvider = Provider(
  (ref) => PlanService(ref.watch(httpClientProvider).dio),
);
final inviteServiceProvider = Provider(
  (ref) => InviteService(ref.watch(httpClientProvider).dio),
);
final ticketServiceProvider = Provider(
  (ref) => TicketService(ref.watch(httpClientProvider).dio),
);
final powServiceProvider = Provider(
  (ref) => PoWService(ref.watch(httpClientProvider).dio),
);
final deviceServiceProvider = Provider(
  (ref) => DeviceService(ref.watch(httpClientProvider).dio),
);

class SessionEpoch extends Notifier<int> {
  @override
  int build() => 0;
  void advance() => state++;
}

final sessionEpochProvider = NotifierProvider<SessionEpoch, int>(
  SessionEpoch.new,
);
final configurationControllerProvider =
    ChangeNotifierProvider<ConfigurationController>(
      (ref) => ConfigurationController(
        ref.read(httpClientProvider),
        ref.read(commonServiceProvider),
        ref.read(deviceInfoProvider),
      ),
    );
final accountControllerProvider = ChangeNotifierProvider<AccountController>(
  (ref) => AccountController(
    ref.read(userServiceProvider),
    ticketApi: ref.read(ticketServiceProvider),
  ),
);
final ChangeNotifierProvider<SessionController> sessionControllerProvider =
    ChangeNotifierProvider<SessionController>(
      (ref) => SessionController(
        preferences: ref.read(preferencesProvider),
        http: ref.read(httpClientProvider),
        auth: ref.read(authServiceProvider),
        pow: ref.read(powServiceProvider),
        configuration: ref.read(configurationControllerProvider),
        account: ref.read(accountControllerProvider),
        clearFeatureState: () =>
            ref.read(sessionEpochProvider.notifier).advance(),
        stopConnection: () async {
          if (ref.read(singboxStateProvider.exists)) {
            await ref.read(singboxStateProvider).stop();
          }
        },
        reloadConnectionConfig: (config) async {
          if (ref.read(singboxStateProvider.exists)) {
            await ref
                .read(singboxStateProvider)
                .reloadConfigIfRunning(baseConfig: config);
          }
        },
      ),
    );
final singboxServiceProvider = Provider<SingboxService>(
  (ref) => createSingboxService(
    ref.watch(operatingSystemProvider),
    brand: ref.watch(brandConfigProvider),
  ),
);
final systemProxyBypassServiceProvider = Provider<SystemProxyBypassService>(
  (ref) => createSystemProxyBypassService(ref.watch(operatingSystemProvider)),
);
final autoStartServiceProvider = Provider<AutoStartService>(
  (ref) => createAutoStartService(
    ref.watch(operatingSystemProvider),
    brand: ref.watch(brandConfigProvider),
  ),
);
final autoStartControllerProvider = ChangeNotifierProvider<AutoStartController>(
  (ref) => AutoStartController(ref.watch(autoStartServiceProvider)),
);
final perAppProxyServiceProvider = Provider<PerAppProxyService>(
  (ref) => AndroidPerAppProxyService(),
);
final perAppProxyConfigProvider = FutureProvider<PerAppProxyConfig>((ref) async {
  if (ref.watch(operatingSystemProvider) != 'android') {
    return const PerAppProxyConfig();
  }
  return ref.watch(perAppProxyServiceProvider).getConfig();
});
final perAppInstalledAppsProvider = FutureProvider<List<InstalledAppInfo>>(
  (ref) async {
    if (ref.watch(operatingSystemProvider) != 'android') {
      return const [];
    }
    return ref.watch(perAppProxyServiceProvider).getInstalledPackages();
  },
  retry: (_, _) => null,
);
final singboxStateProvider = ChangeNotifierProvider<ConnectionController>((
  ref,
) {
  final account = ref.read(accountControllerProvider);
  final session = ref.read(sessionControllerProvider);
  return ConnectionController(
    service: ref.read(singboxServiceProvider),
    subscriptions: ref.read(userServiceProvider),
    preferences: ref.read(preferencesProvider),
    os: ref.read(operatingSystemProvider),
    portInUse: ref.read(portProbeProvider),
    deviceService: ref.read(deviceServiceProvider),
    systemProxyBypass: ref.read(systemProxyBypassServiceProvider),
    getCommonConfig: () =>
        ref.read(configurationControllerProvider).state.common,
    getBackendUrl: () =>
        ref.read(configurationControllerProvider).state.backendUrl,
    access: () => ConnectionAccess(
      loggedIn: session.state.isLogin,
      offline: session.state.isOfflineMode,
      validSubscription: account.hasValidSubscription,
      trafficExhausted: account.isFlowUsedUp,
      subscriptionUrl: account.state.subscription?.subscribeUrl ?? '',
    ),
  );
});
final settingsControllerProvider = ChangeNotifierProvider<SettingsController>(
  (ref) => SettingsController(
    ref.read(preferencesProvider),
    tunSupported: ref.read(tunSupportedProvider),
    restart: () async {
      if (ref.read(singboxStateProvider.exists)) {
        await ref.read(singboxStateProvider).restartIfRunning();
      }
    },
    reloadConfig: () async {
      if (ref.read(singboxStateProvider.exists)) {
        await ref.read(singboxStateProvider).reloadConfigIfRunning();
      }
    },
  ),
);
final globalStoreProvider = ChangeNotifierProvider<GlobalStore>(
  (ref) => GlobalStore(
    ref.read(configurationControllerProvider),
    ref.read(accountControllerProvider),
    ref.read(sessionControllerProvider),
  ),
);
final baseConfigLoaderProvider =
    Provider<Future<Map<String, dynamic>> Function(bool)>(
      (ref) => (retry) async {
        final device = await ref.read(deviceInfoProvider)();
        final brand = ref.read(brandConfigProvider);
        return getBaseConfig(
          ref.read(httpClientProvider).dio,
          '${brand.httpUserAgent}/${device.version} (${device.os}; ${device.osVersion})',
          useRetryUrls: retry,
          brand: brand,
        );
      },
    );
final bootstrapControllerProvider = ChangeNotifierProvider<BootstrapController>(
  (ref) => BootstrapController(
    ref.read(configurationControllerProvider),
    ref.read(sessionControllerProvider),
    ref.read(preferencesProvider),
    ref.read(baseConfigLoaderProvider),
  ),
);
final themeModeControllerProvider = ChangeNotifierProvider<ThemeModeController>(
  (ref) => ThemeModeController(ref.read(preferencesProvider)),
);
final randomBackgroundControllerProvider =
    ChangeNotifierProvider<RandomBackgroundController>(
      (ref) => RandomBackgroundController(ref.read(preferencesProvider)),
    );
final desktopBackgroundServiceProvider = Provider<DesktopBackgroundService>((
  ref,
) {
  final service = DesktopBackgroundService(
    findProxy: (uri) {
      if (!ref.read(singboxStateProvider.exists)) return 'DIRECT';
      return HttpClient.formatMixedProxy(
        uri,
        ref.read(singboxStateProvider).activeMixedProxyPort,
      );
    },
  );
  ref.onDispose(service.dispose);
  return service;
});
final desktopBackgroundControllerProvider =
    ChangeNotifierProvider<DesktopBackgroundController>(
      (ref) => DesktopBackgroundController(
        ref.read(desktopBackgroundServiceProvider),
      ),
    );
