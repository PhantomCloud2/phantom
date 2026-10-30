import 'package:hooks_riverpod/legacy.dart' show ChangeNotifierProvider;
import 'package:phantom/state/providers.dart';
import 'package:phantom/state/resource.dart';
import 'package:phantom/services/update_service.dart';
export 'package:phantom/services/update_service.dart' show UpdateInfo;

final updateControllerProvider =
    ChangeNotifierProvider<ResourceController<UpdateInfo>>((ref) {
      ref.watch(sessionEpochProvider);
      final api = ref.read(userServiceProvider);
      final account = ref.read(accountControllerProvider);
      final configuration = ref.read(configurationControllerProvider);
      final loadDevice = ref.read(deviceInfoProvider);
      return ResourceController(() async {
        final versions = await api.getAppVersion(
          account.state.subscription?.token ?? '',
        );
        final device = await loadDevice();
        final config = configuration.state;
        return UpdateService.evaluate(
          versions: versions.data,
          device: device,
          officialUrl: config.owUrl,
          iosUrl: config.iosUrl,
          storeUrl: config.storeUrl,
        );
      });
    });
