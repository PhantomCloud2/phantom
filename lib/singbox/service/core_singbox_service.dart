import 'package:grpc/grpc.dart';
import 'package:phantom/singbox/generated/core.pbgrpc.dart';
import 'package:phantom/singbox/service/singbox_service.dart';

abstract class CoreSingboxService extends CoreServiceClient
    implements SingboxService {
  CoreSingboxService()
      : super(
          ClientChannel(
            'localhost',
            port: 7078,
            options: const ChannelOptions(
              credentials: ChannelCredentials.insecure(),
            ),
          ),
        );
}
