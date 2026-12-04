import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fpdart/fpdart.dart';
import 'package:path/path.dart' as p;
import 'package:phantom/config/brand_config.dart';
import 'package:phantom/services/singbox/model/singbox_outbound.dart';
import 'package:phantom/services/singbox/model/singbox_stats.dart';
import 'package:phantom/services/singbox/model/singbox_status.dart';
import 'package:phantom/services/singbox/service/macos_helper_client.dart';
import 'package:phantom/services/singbox/service/macos_singbox_service.dart';
import 'package:phantom/services/singbox/service/singbox_service.dart';
import 'package:rxdart/rxdart.dart';

class _FakeLocalSingboxService implements SingboxService {
  final BehaviorSubject<SingboxStatus> _status =
      BehaviorSubject<SingboxStatus>.seeded(const SingboxStopped());
  final StreamController<SingboxStats> _stats =
      StreamController<SingboxStats>.broadcast();
  final StreamController<List<SingboxOutboundGroup>> _groups =
      StreamController<List<SingboxOutboundGroup>>.broadcast();

  int initCalls = 0;
  int setupCalls = 0;
  int startCalls = 0;
  int stopCalls = 0;
  int restartCalls = 0;
  final List<(String, String)> selectedOutbounds = [];
  final List<String> urlTests = [];

  @override
  Future<void> init() async {
    initCalls++;
  }

  @override
  TaskEither<String, Unit> setup(bool debug) => TaskEither(() async {
    setupCalls++;
    return right(unit);
  });

  @override
  TaskEither<String, Unit> start(
    String config,
    String name,
    bool disableMemoryLimit, [
    Map<String, dynamic>? options,
  ]) => TaskEither(() async {
    startCalls++;
    _status.add(const SingboxStarting());
    _status.add(const SingboxStarted());
    return right(unit);
  });

  @override
  TaskEither<String, Unit> stop() => TaskEither(() async {
    stopCalls++;
    _status.add(const SingboxStopped());
    return right(unit);
  });

  @override
  TaskEither<String, Unit> restart(
    String config,
    String name,
    bool disableMemoryLimit,
  ) => TaskEither(() async {
    restartCalls++;
    return right(unit);
  });

  @override
  TaskEither<String, Unit> resetTunnel() =>
      TaskEither.left('unsupported');

  @override
  Stream<SingboxStatus> watchStatus() => _status.stream;

  @override
  Stream<SingboxStats> watchStats() => _stats.stream;

  @override
  Stream<List<SingboxOutboundGroup>> watchGroups() => _groups.stream;

  @override
  Stream<List<SingboxOutboundGroup>> watchActiveGroups() => _groups.stream;

  @override
  TaskEither<String, Unit> selectOutbound(String groupTag, String outboundTag) =>
      TaskEither(() async {
        selectedOutbounds.add((groupTag, outboundTag));
        return right(unit);
      });

  @override
  TaskEither<String, Unit> urlTest(String groupTag) => TaskEither(() async {
    urlTests.add(groupTag);
    return right(unit);
  });

  @override
  Stream<List<String>> watchLogs(String path) => const Stream.empty();

  @override
  TaskEither<String, Unit> clearLogs() => TaskEither.right(unit);

  Future<void> dispose() async {
    await _status.close();
    await _stats.close();
    await _groups.close();
  }
}

class _MockHelperServer {
  final String socketPath;
  String helperSha256;
  String dylibSha256;
  bool failRestart = false;
  ServerSocket? _server;
  final List<Socket> _clients = [];
  final List<Map<String, dynamic>> requests = [];

  _MockHelperServer({
    required this.socketPath,
    required this.helperSha256,
    required this.dylibSha256,
  });

  Future<void> start() async {
    final file = File(socketPath);
    if (await file.exists()) {
      await file.delete();
    }
    _server = await ServerSocket.bind(
      InternetAddress(socketPath, type: InternetAddressType.unix),
      0,
    );
    _server!.listen((client) {
      _clients.add(client);
      utf8.decoder
          .bind(client)
          .transform(const LineSplitter())
          .listen(
            (line) {
              if (line.trim().isEmpty) return;
              final req = jsonDecode(line) as Map<String, dynamic>;
              requests.add(req);
              _handleRequest(client, req);
            },
            onDone: () => _clients.remove(client),
            onError: (_) => _clients.remove(client),
          );
    });
  }

  void _handleRequest(Socket client, Map<String, dynamic> req) {
    final id = req['id']?.toString() ?? '';
    final cmd = req['cmd']?.toString() ?? '';
    switch (cmd) {
      case 'ping':
        _send(client, {
          'type': 'response',
          'id': id,
          'ok': true,
          'helperSha256': helperSha256,
          'dylibSha256': dylibSha256,
          'running': false,
        });
      case 'start':
        _send(client, {
          'type': 'event',
          'channel': 'status',
          'data': jsonEncode({'status': 'Starting'}),
        });
        _send(client, {
          'type': 'event',
          'channel': 'status',
          'data': jsonEncode({'status': 'Started'}),
        });
        _send(client, {'type': 'response', 'id': id, 'ok': true, 'error': ''});
      case 'stop':
        _send(client, {
          'type': 'event',
          'channel': 'status',
          'data': jsonEncode({'status': 'Stopped'}),
        });
        _send(client, {'type': 'response', 'id': id, 'ok': true, 'error': ''});
      case 'restart':
        if (failRestart) {
          _send(client, {
            'type': 'response',
            'id': id,
            'ok': false,
            'error': 'mock restart failure',
          });
        } else {
          _send(client, {'type': 'response', 'id': id, 'ok': true, 'error': ''});
        }
      case 'subscribe':
        final channel = req['channel']?.toString();
        _send(client, {'type': 'response', 'id': id, 'ok': true, 'error': ''});
        if (channel == 'groups') {
          _send(client, {
            'type': 'event',
            'channel': 'groups',
            'data': jsonEncode([
              {
                'tag': 'proxy',
                'type': 'Selector',
                'selected': 'HK-1',
                'items': [
                  {
                    'tag': 'HK-1',
                    'type': 'Shadowsocks',
                    'url-test-time': 0,
                    'url-test-delay': 42,
                  },
                ],
              },
            ]),
          });
        } else if (channel == 'stats') {
          _send(client, {
            'type': 'event',
            'channel': 'stats',
            'data': jsonEncode({
              'connections-in': 1,
              'connections-out': 2,
              'uplink': 1024,
              'downlink': 2048,
              'uplink-total': 4096,
              'downlink-total': 8192,
            }),
          });
        }
      default:
        _send(client, {'type': 'response', 'id': id, 'ok': true, 'error': ''});
    }
  }

  void _send(Socket client, Map<String, dynamic> payload) {
    if (!_clients.contains(client)) return;
    try {
      client.write('${jsonEncode(payload)}\n');
    } catch (_) {}
  }

  Future<void> dispose() async {
    for (final c in List<Socket>.from(_clients)) {
      try {
        await c.close();
      } catch (_) {}
    }
    _clients.clear();
    await _server?.close();
    final file = File(socketPath);
    if (await file.exists()) {
      await file.delete();
    }
  }
}

void main() {
  group('MacosHelperPaths & install script', () {
    test('isolates Phantom and Nano helper labels and paths', () {
      final phantomPaths = MacosHelperPaths.forBrand(
        BrandConfig.phantom,
        executablePath: '/Applications/Phantom.app/Contents/MacOS/Phantom',
      );
      final nanoPaths = MacosHelperPaths.forBrand(
        BrandConfig.nano,
        executablePath: '/Applications/Nano.app/Contents/MacOS/Nano',
      );

      expect(phantomPaths.helperLabel, 'com.phantom.helper');
      expect(
        phantomPaths.bundledHelperPath,
        '/Applications/Phantom.app/Contents/Helpers/tunnel-helper',
      );
      expect(
        phantomPaths.bundledDylibPath,
        '/Applications/Phantom.app/Contents/Frameworks/libcore.dylib',
      );
      expect(phantomPaths.socketPath, '/var/run/com.phantom.helper.sock');

      expect(nanoPaths.helperLabel, 'com.nanocloud.helper');
      expect(
        nanoPaths.bundledHelperPath,
        '/Applications/Nano.app/Contents/Helpers/tunnel-helper',
      );
      expect(nanoPaths.socketPath, '/var/run/com.nanocloud.helper.sock');

      final script = MacosHelperClient.buildInstallScript(phantomPaths);
      expect(script, contains('launchctl bootout'));
      expect(script, contains('launchctl enable system/'));
      expect(script, contains('BOOT_ERR=\$(launchctl bootstrap system'));
      expect(
        script.indexOf('launchctl enable system/'),
        lessThan(script.indexOf('launchctl bootstrap system')),
      );
      expect(script, contains('--socket'));
      expect(script, contains('/var/run/com.phantom.helper.sock'));
      expect(script, contains('<key>SoftResourceLimits</key>'));
      expect(script, contains('<key>HardResourceLimits</key>'));
      expect(script, contains('<key>NumberOfFiles</key>'));
      expect(script, contains('<integer>65536</integer>'));
    });
  });

  group('MacosSingboxService', () {
    late Directory tmpDir;
    late String bundledHelperPath;
    late String bundledDylibPath;
    late String helperSha;
    late String dylibSha;

    setUp(() async {
      tmpDir = await Directory.systemTemp.createTemp('macos_helper_test_');
      bundledHelperPath = p.join(tmpDir.path, 'tunnel-helper');
      bundledDylibPath = p.join(tmpDir.path, 'libcore.dylib');
      await File(bundledHelperPath).writeAsString('fake-helper-binary');
      await File(bundledDylibPath).writeAsString('fake-dylib-binary');
      helperSha = (await sha256.bind(File(bundledHelperPath).openRead()).first)
          .toString();
      dylibSha = (await sha256.bind(File(bundledDylibPath).openRead()).first)
          .toString();
    });

    tearDown(() async {
      if (await tmpDir.exists()) {
        await tmpDir.delete(recursive: true);
      }
    });

    MacosHelperPaths buildPaths() {
      final socketPath = p.join(tmpDir.path, 'helper.sock');
      return MacosHelperPaths(
        helperLabel: 'com.phantom.helper.test',
        bundledHelperPath: bundledHelperPath,
        bundledDylibPath: bundledDylibPath,
        installDir: p.join(tmpDir.path, 'install'),
        installedHelperPath: p.join(tmpDir.path, 'install', 'tunnel-helper'),
        installedDylibPath: p.join(tmpDir.path, 'install', 'libcore.dylib'),
        baseDir: p.join(tmpDir.path, 'install', 'base'),
        workingDir: p.join(tmpDir.path, 'install', 'working'),
        tempDir: p.join(tmpDir.path, 'install', 'temp'),
        plistPath: p.join(tmpDir.path, 'helper.plist'),
        socketPath: socketPath,
        logPath: p.join(tmpDir.path, 'helper.log'),
      );
    }

    String mixedConfigJson() => jsonEncode({
      'inbounds': [
        {'type': 'mixed', 'tag': 'mixed-in', 'listen_port': 65533},
      ],
    });

    String tunConfigJson() => jsonEncode({
      'inbounds': [
        {'type': 'tun', 'tag': 'tun-in', 'interface_name': ''},
      ],
    });

    test('mixed mode runs in-process without touching privileged helper', () async {
      final local = _FakeLocalSingboxService();
      var installCalls = 0;
      final helper = MacosHelperClient(
        paths: buildPaths(),
        privilegedRunner: (_) async {
          installCalls++;
          return const PrivilegedCommandResult(exitCode: 0);
        },
      );
      final service = MacosSingboxService(
        localService: local,
        helperClient: helper,
      );
      addTearDown(() async {
        await service.dispose();
        await local.dispose();
      });

      await service.init();
      expect((await service.setup(false).run()).isRight(), isTrue);
      expect(
        (await service.start(mixedConfigJson(), 'Phantom', false).run()).isRight(),
        isTrue,
      );

      expect(local.setupCalls, 1);
      expect(local.startCalls, 1);
      expect(installCalls, 0);
      expect(helper.isConnected, isFalse);

      expect((await service.stop().run()).isRight(), isTrue);
      expect(local.stopCalls, 1);
    });

    test('tun mode installs helper on demand and skips prompt when hashes match', () async {
      final paths = buildPaths();
      final server = _MockHelperServer(
        socketPath: paths.socketPath,
        helperSha256: helperSha,
        dylibSha256: dylibSha,
      );
      addTearDown(server.dispose);

      var installCalls = 0;
      String? capturedStageDir;
      final local = _FakeLocalSingboxService();
      final helper = MacosHelperClient(
        paths: paths,
        privilegedRunner: (script) async {
          installCalls++;
          expect(script, contains('launchctl enable system/'));
          expect(script, contains('launchctl bootstrap system'));
          final match = RegExp(
            r"SRC_HELPER='([^']+)'",
          ).firstMatch(script);
          expect(match, isNotNull);
          final stagedHelperPath = match!.group(1)!;
          capturedStageDir = p.dirname(stagedHelperPath);
          expect(await File(stagedHelperPath).exists(), isTrue);
          expect(
            await File(p.join(capturedStageDir!, 'libcore.dylib')).exists(),
            isTrue,
          );
          await server.start();
          return const PrivilegedCommandResult(exitCode: 0);
        },
      );
      final service = MacosSingboxService(
        localService: local,
        helperClient: helper,
      );
      addTearDown(() async {
        await service.dispose();
        await local.dispose();
      });

      await service.init();
      final statuses = <SingboxStatus>[];
      final statusSub = service.watchStatus().listen(statuses.add);
      addTearDown(statusSub.cancel);

      expect((await service.setup(true).run()).isRight(), isTrue);
      final startRes = await service
          .start(tunConfigJson(), 'Phantom', false)
          .run();
      expect(startRes.isRight(), isTrue);
      expect(installCalls, 1);
      expect(capturedStageDir, isNotNull);
      expect(await Directory(capturedStageDir!).exists(), isFalse);
      expect(local.initCalls, 0);
      expect(local.setupCalls, 0);
      expect(local.startCalls, 0);

      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(statuses, contains(const SingboxStarted()));

      final groupsFuture = service.watchGroups().first;
      final groups = await groupsFuture;
      expect(groups, hasLength(1));
      expect(groups.first.selected, 'HK-1');

      final statsFuture = service.watchStats().first;
      final stats = await statsFuture;
      expect(stats.uplink, 1024);
      expect(stats.downlink, 2048);

      expect((await service.selectOutbound('proxy', 'HK-1').run()).isRight(), isTrue);
      expect((await service.urlTest('proxy').run()).isRight(), isTrue);
      expect((await service.restart(tunConfigJson(), 'Phantom', false).run()).isRight(), isTrue);

      // Stopping and starting TUN again should reuse running helper with 0 prompts.
      expect((await service.stop().run()).isRight(), isTrue);
      expect(
        (await service.start(tunConfigJson(), 'Phantom', false).run()).isRight(),
        isTrue,
      );
      expect(installCalls, 1);

      // Switching back to mixed mode stops helper and uses local FFI backend.
      expect(
        (await service.start(mixedConfigJson(), 'Phantom', false).run()).isRight(),
        isTrue,
      );
      expect(local.startCalls, 1);
      expect(
        server.requests.where((r) => r['cmd'] == 'stop').length,
        greaterThanOrEqualTo(2),
      );
      expect(local.initCalls, 1);
      expect(local.setupCalls, 1);
    });

    test(
      'serializes unsubscribe before re-subscribe on hot reload in tun mode',
      () async {
        final paths = buildPaths();
        final server = _MockHelperServer(
          socketPath: paths.socketPath,
          helperSha256: helperSha,
          dylibSha256: dylibSha,
        );
        addTearDown(server.dispose);

        final local = _FakeLocalSingboxService();
        final helper = MacosHelperClient(
          paths: paths,
          privilegedRunner: (_) async {
            await server.start();
            return const PrivilegedCommandResult(exitCode: 0);
          },
        );
        final service = MacosSingboxService(
          localService: local,
          helperClient: helper,
        );
        addTearDown(() async {
          await service.dispose();
          await local.dispose();
        });

        await service.init();
        expect(
          (await service.start(tunConfigJson(), 'Phantom', false).run())
              .isRight(),
          isTrue,
        );

        final firstGroupsCompleter = Completer<List<SingboxOutboundGroup>>();
        final sub1 = service.watchGroups().listen((groups) {
          if (!firstGroupsCompleter.isCompleted) {
            firstGroupsCompleter.complete(groups);
          }
        });
        await firstGroupsCompleter.future;

        // Simulate ConnectionController.reloadConfigIfRunning():
        // cancel old subscription and immediately open new subscription synchronously.
        final secondGroupsCompleter = Completer<List<SingboxOutboundGroup>>();
        unawaited(sub1.cancel());
        final sub2 = service.watchGroups().listen((groups) {
          if (!secondGroupsCompleter.isCompleted) {
            secondGroupsCompleter.complete(groups);
          }
        });
        addTearDown(sub2.cancel);

        final reloadedGroups = await secondGroupsCompleter.future.timeout(
          const Duration(seconds: 3),
        );
        expect(reloadedGroups, hasLength(1));
        expect(reloadedGroups.first.selected, 'HK-1');

        final channelCommands = server.requests
            .where(
              (r) =>
                  (r['cmd'] == 'subscribe' || r['cmd'] == 'unsubscribe') &&
                  r['channel'] == 'groups',
            )
            .map((r) => r['cmd'] as String)
            .toList();
        expect(channelCommands, ['subscribe', 'unsubscribe', 'subscribe']);
      },
    );

    test(
      'invalidates cached bundled hashes and triggers re-install when bundled binary changes',
      () async {
        final paths = buildPaths();
        final server = _MockHelperServer(
          socketPath: paths.socketPath,
          helperSha256: helperSha,
          dylibSha256: dylibSha,
        );
        addTearDown(server.dispose);

        var installCalls = 0;
        final helper = MacosHelperClient(
          paths: paths,
          privilegedRunner: (_) async {
            installCalls++;
            if (!await File(paths.socketPath).exists()) {
              await server.start();
            }
            // Update running mock server hash to match current bundled helper.
            server.helperSha256 =
                (await sha256.bind(File(bundledHelperPath).openRead()).first)
                    .toString();
            return const PrivilegedCommandResult(exitCode: 0);
          },
        );
        addTearDown(helper.dispose);

        await helper.ensureReady();
        expect(installCalls, 1);

        // Unchanged bundled file -> cache + ping match, no re-install.
        await helper.ensureReady();
        expect(installCalls, 1);

        // Mutate bundled helper file (different size & content) -> invalidates cache and re-installs.
        await File(bundledHelperPath).writeAsString('updated-helper-binary-v2');
        await helper.ensureReady();
        expect(installCalls, 2);
      },
    );

    test('tun mode returns permission error when admin authorization is cancelled', () async {
      final local = _FakeLocalSingboxService();
      final helper = MacosHelperClient(
        paths: buildPaths(),
        privilegedRunner: (_) async => const PrivilegedCommandResult(
          exitCode: 1,
          stderr: 'execution error: User canceled. (-128)',
        ),
      );
      final service = MacosSingboxService(
        localService: local,
        helperClient: helper,
      );
      addTearDown(() async {
        await service.dispose();
        await local.dispose();
      });

      await service.init();
      final res = await service.start(tunConfigJson(), 'Phantom', false).run();
      expect(res.isLeft(), isTrue);
      res.fold(
        (err) => expect(err.toLowerCase(), contains('permission denied')),
        (_) => fail('Expected permission failure'),
      );
    });

    test(
      'disconnects helper and clears backend state when tun restart fails',
      () async {
        final paths = buildPaths();
        final server = _MockHelperServer(
          socketPath: paths.socketPath,
          helperSha256: helperSha,
          dylibSha256: dylibSha,
        )..failRestart = true;
        addTearDown(server.dispose);

        final local = _FakeLocalSingboxService();
        final helper = MacosHelperClient(
          paths: paths,
          privilegedRunner: (_) async {
            await server.start();
            return const PrivilegedCommandResult(exitCode: 0);
          },
        );
        final service = MacosSingboxService(
          localService: local,
          helperClient: helper,
        );
        addTearDown(() async {
          await service.dispose();
          await local.dispose();
        });

        await service.init();
        final statuses = <SingboxStatus>[];
        final statusSub = service.watchStatus().listen(statuses.add);
        addTearDown(statusSub.cancel);

        expect(
          (await service.start(tunConfigJson(), 'Phantom', false).run())
              .isRight(),
          isTrue,
        );
        expect(helper.isConnected, isTrue);

        final restartRes = await service
            .restart(tunConfigJson(), 'Phantom', false)
            .run();
        expect(restartRes.isLeft(), isTrue);
        expect(helper.isConnected, isFalse);
        await Future<void>.delayed(Duration.zero);
        expect(
          statuses.any(
            (s) => s is SingboxStopped && s.alert == SingboxAlert.startService,
          ),
          isTrue,
        );

        // Switching to mixed mode afterwards should cleanly start local FFI.
        expect(
          (await service.start(mixedConfigJson(), 'Phantom', false).run())
              .isRight(),
          isTrue,
        );
        expect(local.startCalls, 1);
      },
    );
  });
}
