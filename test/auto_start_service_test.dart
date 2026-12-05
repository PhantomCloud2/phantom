import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:phantom/config/brand_config.dart';
import 'package:phantom/services/auto_start_service.dart';
import 'package:phantom/state/auto_start.dart';

class _InMemoryAutoStartService implements AutoStartService {
  bool enabled;
  int syncCalls = 0;
  bool throwOnSet = false;
  bool throwOnSync = false;

  _InMemoryAutoStartService({this.enabled = false});

  @override
  Future<bool> isEnabled() async => enabled;

  @override
  Future<void> setEnabled(bool value) async {
    if (throwOnSet) {
      throw StateError('Permission denied');
    }
    enabled = value;
  }

  @override
  Future<void> syncIfEnabled() async {
    if (throwOnSync) {
      throw StateError('Sync failed');
    }
    syncCalls++;
  }
}

void main() {
  group('createAutoStartService', () {
    test('returns platform-specific services and Noop for mobile', () {
      expect(
        createAutoStartService('macos', brand: BrandConfig.nano),
        isA<MacosAutoStartService>(),
      );
      expect(
        createAutoStartService('windows', brand: BrandConfig.nano),
        isA<WindowsAutoStartService>(),
      );
      expect(
        createAutoStartService('linux', brand: BrandConfig.nano),
        isA<LinuxAutoStartService>(),
      );
      expect(
        createAutoStartService('android', brand: BrandConfig.nano),
        isA<NoopAutoStartService>(),
      );
      expect(
        createAutoStartService('ios', brand: BrandConfig.nano),
        isA<NoopAutoStartService>(),
      );
    });
  });

  group('MacosAutoStartService', () {
    late Directory tempHome;

    setUp(() async {
      tempHome = await Directory.systemTemp.createTemp('nano_autostart_mac_');
    });

    tearDown(() async {
      if (await tempHome.exists()) {
        await tempHome.delete(recursive: true);
      }
    });

    test('resolves distinct labels for Nano and Phantom brands', () {
      expect(
        MacosAutoStartService.resolveLabel(BrandConfig.nano),
        'com.nanocloud.autostart',
      );
      expect(
        MacosAutoStartService.resolveLabel(BrandConfig.phantom),
        'com.phantom.autostart',
      );
    });

    test('resolves .app bundle path from macOS bundle executable', () {
      expect(
        MacosAutoStartService.resolveAppBundlePath(
          '/Applications/Nano.app/Contents/MacOS/Nano',
        ),
        '/Applications/Nano.app',
      );
      expect(
        MacosAutoStartService.resolveAppBundlePath('/usr/local/bin/nano'),
        isNull,
      );
    });

    test('enable, detect, sync path, and disable LaunchAgent plist', () async {
      final service = MacosAutoStartService(
        brand: BrandConfig.nano,
        homeDir: tempHome.path,
        executablePath: '/Users/test/Downloads/Nano.app/Contents/MacOS/Nano',
      );

      expect(await service.isEnabled(), isFalse);

      await service.setEnabled(true);
      expect(await service.isEnabled(), isTrue);

      final plistFile = File(service.plistPath);
      expect(await plistFile.exists(), isTrue);
      final content = await plistFile.readAsString();
      expect(content, contains('<string>com.nanocloud.autostart</string>'));
      expect(content, contains('<string>/usr/bin/open</string>'));
      expect(content, contains('<string>/Users/test/Downloads/Nano.app</string>'));
      expect(content, contains('<key>RunAtLoad</key>'));

      // App moved to /Applications/Nano.app -> syncIfEnabled updates plist path
      final movedService = MacosAutoStartService(
        brand: BrandConfig.nano,
        homeDir: tempHome.path,
        executablePath: '/Applications/Nano.app/Contents/MacOS/Nano',
      );
      await movedService.syncIfEnabled();
      final updatedContent = await plistFile.readAsString();
      expect(updatedContent, contains('<string>/Applications/Nano.app</string>'));
      expect(
        updatedContent,
        isNot(contains('/Users/test/Downloads/Nano.app')),
      );

      await movedService.setEnabled(false);
      expect(await movedService.isEnabled(), isFalse);
      expect(await plistFile.exists(), isFalse);
    });

    test('escapes XML special characters in plist paths', () {
      final service = MacosAutoStartService(
        brand: BrandConfig.nano,
        homeDir: tempHome.path,
        executablePath: '/Applications/Nano & Test.app/Contents/MacOS/Nano',
      );
      expect(
        service.buildPlistContent(),
        contains('/Applications/Nano &amp; Test.app'),
      );
    });
  });

  group('WindowsAutoStartService', () {
    test('creates, queries, syncs, and deletes Task Scheduler logon task', () async {
      final tasks = <String, String>{};
      final legacyDeletes = <List<String>>[];

      Future<ProcessResult> fakeRunProcess(
        String exe,
        List<String> args,
      ) async {
        final lowerExe = exe.toLowerCase();
        if (lowerExe.endsWith('schtasks.exe')) {
          final action = args.isNotEmpty ? args.first : '';
          final tnIndex = args.indexOf('/TN');
          final taskName = tnIndex >= 0 ? args[tnIndex + 1] : '';
          if (action == '/Query') {
            final xml = tasks[taskName];
            if (xml == null) {
              return ProcessResult(1, 1, '', 'ERROR: The system cannot find the file specified.');
            }
            return ProcessResult(1, 0, xml, '');
          }
          if (action == '/Create') {
            final xmlIndex = args.indexOf('/XML');
            final xmlPath = args[xmlIndex + 1];
            final bytes = await File(xmlPath).readAsBytes();
            // Verify UTF-16LE BOM header
            expect(bytes[0], 0xFF);
            expect(bytes[1], 0xFE);
            final units = <int>[];
            for (var i = 2; i + 1 < bytes.length; i += 2) {
              units.add(bytes[i] | (bytes[i + 1] << 8));
            }
            tasks[taskName] = String.fromCharCodes(units);
            return ProcessResult(1, 0, 'SUCCESS', '');
          }
          if (action == '/Delete') {
            if (!tasks.containsKey(taskName)) {
              return ProcessResult(1, 1, '', 'ERROR: The system cannot find the file specified.');
            }
            tasks.remove(taskName);
            return ProcessResult(1, 0, 'SUCCESS', '');
          }
        }
        if (lowerExe.endsWith('reg.exe')) {
          legacyDeletes.add(args);
          return ProcessResult(1, 0, '', '');
        }
        return ProcessResult(1, 1, '', 'unexpected command: $exe $args');
      }

      final service = WindowsAutoStartService(
        brand: BrandConfig.nano,
        executablePath: r'D:\Program Files\Nano\nano.exe',
        userId: r'WIN-TEST\Administrator',
        runProcess: fakeRunProcess,
      );

      expect(await service.isEnabled(), isFalse);

      await service.setEnabled(true);
      expect(await service.isEnabled(), isTrue);
      final xml = tasks['NanoAutoStart']!;
      expect(xml, contains('<LogonTrigger>'));
      expect(xml, contains(r'<UserId>WIN-TEST\Administrator</UserId>'));
      expect(xml, contains('<RunLevel>HighestAvailable</RunLevel>'));
      expect(xml, contains('<DisallowStartIfOnBatteries>false</DisallowStartIfOnBatteries>'));
      expect(xml, contains('<StopIfGoingOnBatteries>false</StopIfGoingOnBatteries>'));
      expect(xml, contains('<ExecutionTimeLimit>PT0S</ExecutionTimeLimit>'));
      expect(xml, contains(r'<Command>"D:\Program Files\Nano\nano.exe"</Command>'));
      expect(xml, contains(r'<WorkingDirectory>D:\Program Files\Nano</WorkingDirectory>'));
      expect(
        legacyDeletes.any((a) => a.contains(WindowsAutoStartService.legacyRunSubKey)),
        isTrue,
      );
      final initialLegacyDeleteCount = legacyDeletes.length;

      // Subsequent toggles on the same instance do not re-run legacy reg cleanup
      await service.setEnabled(false);
      await service.setEnabled(false); // Idempotent delete when task missing
      await service.setEnabled(true);
      expect(legacyDeletes.length, initialLegacyDeleteCount);

      // Disabled externally in Task Scheduler UI -> isEnabled returns false
      tasks['NanoAutoStart'] = xml.replaceFirst(
        '<Enabled>true</Enabled>',
        '<Enabled>false</Enabled>',
      );
      expect(await service.isEnabled(), isFalse);

      // Verify isEnabled + immediate syncIfEnabled reuses single schtasks /Query
      // and handles XML-escaped '&' with literal quotes in <Command>.
      var queryCalls = 0;
      var createCalls = 0;
      final ampService = WindowsAutoStartService(
        brand: BrandConfig.nano,
        executablePath: r'D:\A&B\Nano\nano.exe',
        userId: r'WIN-TEST\Administrator',
        runProcess: (exe, args) {
          if (exe.toLowerCase().endsWith('schtasks.exe') && args.isNotEmpty) {
            if (args.first == '/Query') queryCalls++;
            if (args.first == '/Create') createCalls++;
          }
          return fakeRunProcess(exe, args);
        },
      );
      tasks['NanoAutoStart'] = ampService.buildTaskXml(
        userId: r'WIN-TEST\Administrator',
      );
      expect(
        tasks['NanoAutoStart'],
        contains(r'<Command>"D:\A&amp;B\Nano\nano.exe"</Command>'),
      );
      expect(await ampService.isEnabled(), isTrue);
      await ampService.syncIfEnabled();
      expect(queryCalls, 1);
      expect(createCalls, 0);

      // Restore enabled and verify syncIfEnabled updates moved executable path
      tasks['NanoAutoStart'] = xml;
      final movedService = WindowsAutoStartService(
        brand: BrandConfig.nano,
        executablePath: r'C:\Program Files\Nano\nano.exe',
        userId: r'WIN-TEST\Administrator',
        runProcess: fakeRunProcess,
      );
      await movedService.syncIfEnabled();
      expect(
        tasks['NanoAutoStart'],
        contains(r'<Command>"C:\Program Files\Nano\nano.exe"</Command>'),
      );
      expect(
        tasks['NanoAutoStart'],
        contains(r'<WorkingDirectory>C:\Program Files\Nano</WorkingDirectory>'),
      );

      await movedService.setEnabled(false);
      expect(tasks.containsKey('NanoAutoStart'), isFalse);
      expect(await movedService.isEnabled(), isFalse);
    });

    test('throws StateError when schtasks /Create fails', () async {
      final service = WindowsAutoStartService(
        brand: BrandConfig.nano,
        executablePath: r'C:\Nano\nano.exe',
        userId: r'WIN\User',
        runProcess: (exe, args) async =>
            ProcessResult(1, 5, '', 'Access is denied.'),
      );

      await expectLater(service.setEnabled(true), throwsStateError);
    });

    test('decodeProcessBytes handles UTF-16LE BOM, UTF-8, and CP_ACP fallback', () {
      // UTF-8
      const utf8Xml = r'<Command>"D:\软件\Nano\nano.exe"</Command>';
      expect(
        WindowsAutoStartService.decodeProcessBytes(utf8.encode(utf8Xml)),
        utf8Xml,
      );

      // UTF-16LE with BOM
      const sample = 'Nano测试';
      final utf16Bytes = <int>[0xFF, 0xFE];
      for (final unit in sample.codeUnits) {
        utf16Bytes.add(unit & 0xFF);
        utf16Bytes.add((unit >> 8) & 0xFF);
      }
      expect(WindowsAutoStartService.decodeProcessBytes(utf16Bytes), sample);

      // Non-UTF-8 (e.g. GBK/CP936 bytes) falls back to ACP decoder
      const gbkBytes = <int>[0xC8, 0xED, 0xBC, 0xFE]; // "软件" in GBK
      expect(
        WindowsAutoStartService.decodeProcessBytes(
          gbkBytes,
          acpDecoder: (bytes) =>
              bytes == gbkBytes ? '软件' : null,
        ),
        '软件',
      );
    });
  });

  group('LinuxAutoStartService', () {
    late Directory tempConfig;

    setUp(() async {
      tempConfig = await Directory.systemTemp.createTemp('nano_autostart_lin_');
    });

    tearDown(() async {
      if (await tempConfig.exists()) {
        await tempConfig.delete(recursive: true);
      }
    });

    test('creates, syncs, and removes XDG autostart desktop file', () async {
      final service = LinuxAutoStartService(
        brand: BrandConfig.nano,
        configDir: tempConfig.path,
        executablePath: '/opt/nano/nano',
      );

      expect(await service.isEnabled(), isFalse);
      await service.setEnabled(true);
      expect(await service.isEnabled(), isTrue);

      final desktopFile = File(
        p.join(tempConfig.path, 'autostart', 'nano.desktop'),
      );
      expect(await desktopFile.exists(), isTrue);
      expect(await desktopFile.readAsString(), contains('Exec="/opt/nano/nano"'));

      await service.setEnabled(false);
      expect(await service.isEnabled(), isFalse);
      expect(await desktopFile.exists(), isFalse);
    });
  });

  group('AutoStartController', () {
    test('loads initial state, syncs when enabled, and toggles cleanly', () async {
      final service = _InMemoryAutoStartService(enabled: true);
      final controller = AutoStartController(service, autoLoad: false);

      await controller.load();
      expect(controller.state.enabled, isTrue);
      expect(controller.state.busy, isFalse);
      expect(service.syncCalls, 1);

      await controller.setEnabled(false);
      expect(controller.state.enabled, isFalse);
      expect(service.enabled, isFalse);

      await controller.setEnabled(true);
      expect(controller.state.enabled, isTrue);
      expect(service.enabled, isTrue);
    });

    test('rolls back state and rethrows when setEnabled fails', () async {
      final service = _InMemoryAutoStartService(enabled: false)
        ..throwOnSet = true;
      final controller = AutoStartController(service, autoLoad: false);
      await controller.load();

      await expectLater(controller.setEnabled(true), throwsStateError);
      expect(controller.state.enabled, isFalse);
      expect(controller.state.busy, isFalse);
    });

    test('preserves enabled state even if syncIfEnabled throws', () async {
      final service = _InMemoryAutoStartService(enabled: true)
        ..throwOnSync = true;
      final controller = AutoStartController(service, autoLoad: false);

      await controller.load();
      expect(controller.state.enabled, isTrue);
      expect(controller.state.busy, isFalse);
    });
  });
}
