import 'package:phantom/state/account.dart';
import 'package:phantom/state/configuration.dart';

Uri? customerServiceUri(
  ConfigurationState config,
  AccountState account,
  bool loggedIn,
  Map<String, double> traffic,
) {
  if (config.chatUrl.isEmpty) return null;
  final uri = Uri.tryParse(config.chatUrl);
  if (uri == null || !loggedIn) return uri;
  final expiry = account.subscription?.expiredAt;
  return uri.replace(
    queryParameters: {
      ...uri.queryParameters,
      'email': account.user?.email ?? '',
      'Plan': account.subscription?.plan?.name ?? '',
      'Balance': account.user?.balance.toString() ?? '',
      'ExpireTime': expiry == null || expiry <= 0
          ? ''
          : DateTime.fromMillisecondsSinceEpoch(
              expiry * 1000,
            ).toString().split('.')[0],
      'UsedTraffic': traffic['usedFlow'].toString(),
      'AllTraffic': traffic['totalFlow'].toString(),
    },
  );
}
