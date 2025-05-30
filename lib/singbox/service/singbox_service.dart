import 'dart:io';

import 'package:fpdart/fpdart.dart';
import 'package:phantom/singbox/model/singbox_outbound.dart';
import 'package:phantom/singbox/model/singbox_stats.dart';
import 'package:phantom/singbox/model/singbox_status.dart';
import 'package:phantom/singbox/service/ffi_singbox_service.dart';
import 'package:phantom/singbox/service/platform_singbox_service.dart';

abstract interface class SingboxService {
  factory SingboxService() {
    if (Platform.isAndroid || Platform.isIOS) {
      return PlatformSingboxService();
    } else if (Platform.isLinux || Platform.isWindows || Platform.isMacOS) {
      return FFISingboxService();
    }
    throw Exception("unsupported platform");
  }

  Future<void> init();

  /// setup directories and other initial platform services
  TaskEither<String, Unit> setup(
    bool debug,
  );

  /// start sing-box service
  ///
  /// [name] is the name of the active profile (not unique, used for presentation in platform specific ui)
  /// [disableMemoryLimit] is used to disable service memory limit (mostly used in mobile platforms i.e. iOS)
  TaskEither<String, Unit> start(
    String config,
    String name,
    bool disableMemoryLimit,
  );

  TaskEither<String, Unit> stop();

  /// similar to [start], but uses platform dependent behavior to restart the service
  TaskEither<String, Unit> restart(
    String config,
    String name,
    bool disableMemoryLimit,
  );

  TaskEither<String, Unit> resetTunnel();

  Stream<List<SingboxOutboundGroup>> watchGroups();

  Stream<List<SingboxOutboundGroup>> watchActiveGroups();

  TaskEither<String, Unit> selectOutbound(String groupTag, String outboundTag);

  TaskEither<String, Unit> urlTest(String groupTag);

  /// watch status of sing-box service (started, starting, etc.)
  Stream<SingboxStatus> watchStatus();

  /// watch stats of sing-box service (uplink, downlink, etc.)
  Stream<SingboxStats> watchStats();

  Stream<List<String>> watchLogs(String path);

  TaskEither<String, Unit> clearLogs();
}
