import 'package:phantom/state/configuration.dart';
import 'package:phantom/state/session.dart';
import 'package:phantom/state/preferences.dart';
import 'package:phantom/state/lifecycle.dart';
import 'package:phantom/services/base_config.dart';

enum BootstrapDestination { onboarding, home }

class BootstrapState {
  final bool loading, canEnterOffline;
  final BootstrapDestination? destination;
  final Object? error;
  const BootstrapState({
    this.loading = false,
    this.canEnterOffline = false,
    this.destination,
    this.error,
  });
}

class BootstrapController extends StateController<BootstrapState> {
  final ConfigurationController configuration;
  final SessionController session;
  final Preferences preferences;
  final Future<Map<String, dynamic>> Function(bool) loadConfig;
  Future<BootstrapDestination>? _running;
  BootstrapController(
    this.configuration,
    this.session,
    this.preferences,
    this.loadConfig,
  ) : super(const BootstrapState());
  Future<BootstrapDestination> start(String language, {bool retry = false}) {
    return _running ??= _start(
      language,
      retry,
    ).whenComplete(() => _running = null);
  }

  Future<BootstrapDestination> _start(String language, bool retry) async {
    state = const BootstrapState(loading: true);
    try {
      await configuration.http.init();
      final config = await loadConfig(retry);
      await configuration.initialize(
        config,
        preferences.read('token', ''),
        language,
      );
      await session.restore();
      final destination = preferences.read('isFirstLaunch', true)
          ? BootstrapDestination.onboarding
          : BootstrapDestination.home;
      state = BootstrapState(destination: destination);
      return destination;
    } catch (error) {
      state = BootstrapState(
        error: error,
        canEnterOffline: error is BaseConfigException,
      );
      rethrow;
    }
  }

  Future<void> finishOnboarding() => preferences.write('isFirstLaunch', false);
  void enterOfflineMode() => session.enterOfflineMode();
}
