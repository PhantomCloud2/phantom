import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:fpdart/fpdart.dart';
import 'package:phantom/services/singbox/model/singbox_outbound.dart';
import 'package:phantom/services/singbox/model/singbox_stats.dart';
import 'package:phantom/services/singbox/model/singbox_status.dart';
import 'package:phantom/services/singbox/service/singbox_service.dart';
import 'package:rxdart/rxdart.dart';

class PlatformSingboxService implements SingboxService {
  static const String _channelPrefix = "com.phantom.app";

  static const MethodChannel _methodChannel =
      MethodChannel("$_channelPrefix/method");
  static const EventChannel _statusChannel =
      EventChannel("$_channelPrefix/service.status", JSONMethodCodec());
  static const EventChannel _alertsChannel =
      EventChannel("$_channelPrefix/service.alerts", JSONMethodCodec());
  static const EventChannel _statsChannel =
      EventChannel("$_channelPrefix/stats", JSONMethodCodec());
  static const EventChannel _groupsChannel =
      EventChannel("$_channelPrefix/groups");
  static const EventChannel _activeGroupsChannel =
      EventChannel("$_channelPrefix/active-groups");
  static const EventChannel _logsChannel =
      EventChannel("$_channelPrefix/service.logs");

  late final ValueStream<SingboxStatus> _status;
  Stream<SingboxStats>? _stats;

  @override
  Future<void> init() async {
    final status =
        _statusChannel.receiveBroadcastStream().map(SingboxStatus.fromEvent);
    final alerts =
        _alertsChannel.receiveBroadcastStream().map(SingboxStatus.fromEvent);

    _status = ValueConnectableStream(Rx.merge([status, alerts])).autoConnect();
    await _status.first;
  }

  @override
  TaskEither<String, Unit> setup(bool debug) {
    return TaskEither(() async {
      if (!Platform.isIOS) return right(unit);
      await _methodChannel.invokeMethod("setup");
      return right(unit);
    });
  }

  @override
  TaskEither<String, Unit> start(
    String config,
    String name,
    bool disableMemoryLimit, [
    Map<String, dynamic>? options,
  ]) {
    final args = <String, dynamic>{
      "config": config,
      "name": name,
      ...?options,
    };
    return _invokeMethodTask("start", args);
  }

  @override
  TaskEither<String, Unit> stop() {
    return _invokeMethodTask("stop");
  }

  @override
  TaskEither<String, Unit> restart(
      String config, String name, bool disableMemoryLimit) {
    return _invokeMethodTask("restart", {"config": config, "name": name});
  }

  @override
  TaskEither<String, Unit> resetTunnel() {
    return TaskEither(() async {
      if (!Platform.isIOS) {
        throw UnimplementedError(
            "Reset tunnel function unavailable on this platform");
      }
      return _invokeMethodTask("reset").run();
    });
  }

  @override
  Stream<List<SingboxOutboundGroup>> watchGroups() {
    return _watchGroupsStream(_groupsChannel);
  }

  @override
  Stream<List<SingboxOutboundGroup>> watchActiveGroups() {
    return _watchGroupsStream(_activeGroupsChannel);
  }

  Stream<List<SingboxOutboundGroup>> _watchGroupsStream(EventChannel channel) {
    return channel.receiveBroadcastStream().map((event) {
      if (event is String) {
        return (jsonDecode(event) as List)
            .map((e) => SingboxOutboundGroup.fromJson(e))
            .toList();
      }
      throw "Invalid type";
    });
  }

  @override
  Stream<SingboxStatus> watchStatus() => _status;

  @override
  Stream<SingboxStats> watchStats() {
    return _stats ??= _statsChannel.receiveBroadcastStream().map((event) {
      if (event is Map<String, dynamic>) {
        return SingboxStats.fromJson(event);
      }
      throw "Invalid type";
    });
  }

  @override
  TaskEither<String, Unit> selectOutbound(String groupTag, String outboundTag) {
    return _invokeMethodTask(
        "select_outbound", {"groupTag": groupTag, "outboundTag": outboundTag});
  }

  @override
  TaskEither<String, Unit> urlTest(String groupTag) {
    return _invokeMethodTask("url_test", {"groupTag": groupTag});
  }

  @override
  Stream<List<String>> watchLogs(String path) {
    return _logsChannel
        .receiveBroadcastStream()
        .map((event) => (event as List).map((e) => e as String).toList());
  }

  @override
  TaskEither<String, Unit> clearLogs() {
    return _invokeMethodTask("clear_logs");
  }

  TaskEither<String, Unit> _invokeMethodTask(String method,
      [Map<String, dynamic>? arguments]) {
    return TaskEither.tryCatch(
      () async {
        await _methodChannel.invokeMethod(method, arguments);
        return unit;
      },
      (error, _) => error is PlatformException
          ? (error.message ?? error.code)
          : error.toString(),
    );
  }
}
