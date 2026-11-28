import 'package:phantom/state/lifecycle.dart';
import 'package:phantom/state/preferences.dart';
import 'package:phantom/config/brand_config.dart';
import 'package:phantom/core/errors/app_exception.dart';

class SettingsState {
  final ConnectionSettings connection;
  final bool applying;
  const SettingsState(this.connection, {this.applying = false});
}

class SettingsController extends StateController<SettingsState> {
  final Preferences preferences;
  final Future<void> Function() restart;
  final Future<void> Function()? reloadConfig;
  final bool tunSupported;
  SettingsController(
    this.preferences, {
    required this.restart,
    required this.tunSupported,
    this.reloadConfig,
  }) : super(
         SettingsState(
           ConnectionSettings.read(preferences, tunSupported: tunSupported),
         ),
       );
  Future<void> update({
    String? proxyMode,
    int? listenPort,
    bool? isGlobalMode,
    bool? safeDns,
  }) async {
    if (state.applying) throw const OperationException(FailureKind.busy);
    if (listenPort != null && (listenPort < 1 || listenPort > 65535)) {
      throw const OperationException(FailureKind.invalidPort);
    }
    if (proxyMode != null &&
        (!['mixed', 'tun'].contains(proxyMode) ||
            proxyMode == 'tun' && !tunSupported)) {
      throw const OperationException(FailureKind.unsupportedMode);
    }
    final value = state.connection.copyWith(
      proxyMode: proxyMode,
      listenPort: listenPort,
      isGlobalMode: isGlobalMode,
      safeDns: safeDns,
    );
    final current = state.connection;
    final proxyModeChanged = value.proxyMode != current.proxyMode;
    final listenPortChanged = value.listenPort != current.listenPort;
    final routeModeChanged = value.isGlobalMode != current.isGlobalMode;
    final safeDnsChanged = value.safeDns != current.safeDns;
    if (!proxyModeChanged &&
        !listenPortChanged &&
        !routeModeChanged &&
        !safeDnsChanged) {
      return;
    }
    state = SettingsState(state.connection, applying: true);
    try {
      if (proxyMode != null) {
        await preferences.write('proxyMode', value.proxyMode);
      }
      if (listenPort != null) {
        await preferences.write('listenPort', value.listenPort);
      }
      if (isGlobalMode != null) {
        await preferences.write('isGlobalMode', value.isGlobalMode);
      }
      if (safeDns != null) await preferences.write('safeDns', value.safeDns);
      state = SettingsState(value, applying: true);
      if (!proxyModeChanged && !listenPortChanged && reloadConfig != null) {
        await reloadConfig!();
      } else {
        await restart();
      }
    } finally {
      state = SettingsState(
        ConnectionSettings.read(preferences, tunSupported: tunSupported),
      );
    }
  }

  Future<void> setPort(String input) async {
    final value = int.tryParse(input);
    if (value == null) throw const OperationException(FailureKind.invalidPort);
    return update(listenPort: value);
  }

  Future<void> resetPort() => update(listenPort: BrandConfig.defaultListenPort);
}
