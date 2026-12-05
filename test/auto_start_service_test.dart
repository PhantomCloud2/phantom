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
    test('manages HKCU Run entry and respects StartupApproved state', () async {
      final runRegistry = <String, String>{};
      var startupDisabled = false;
      var clearedApprovedCount = 0;

      final service = WindowsAutoStartService(
        brand: BrandConfig.nano,
        executablePath: r'D:\Program Files\Nano\nano.exe',
        readRunValue: (name) => runRegistry[name],
        writeRunValue: (name, data) => runRegistry[name] = data,
        deleteRunValue: (name) => runRegistry.remove(name),
        isStartupApprovedDisabled: (_) => startupDisabled,
        clearStartupApproved: (_) {
          startupDisabled = false;
          clearedApprovedCount++;
        },
      );

      expect(await service.isEnabled(), isFalse);

      await service.setEnabled(true);
      expect(runRegistry['Nano'], r'"D:\Program Files\Nano\nano.exe"');
      expect(await service.isEnabled(), isTrue);

      // Disabled externally via Task Manager StartupApproved
      startupDisabled = true;
      expect(await service.isEnabled(), isFalse);

      // Re-enabling inside app clears StartupApproved override
      await service.setEnabled(true);
      expect(clearedApprovedCount, greaterThanOrEqualTo(2));
      expect(await service.isEnabled(), isTrue);

      // Executable path changed -> syncIfEnabled updates value
      final updatedService = WindowsAutoStartService(
        brand: BrandConfig.nano,
        executablePath: r'C:\Program Files\Nano\nano.exe',
        readRunValue: (name) => runRegistry[name],
        writeRunValue: (name, data) => runRegistry[name] = data,
        deleteRunValue: (name) => runRegistry.remove(name),
        isStartupApprovedDisabled: (_) => startupDisabled,
        clearStartupApproved: (_) => clearedApprovedCount++,
      );
      await updatedService.syncIfEnabled();
      expect(runRegistry['Nano'], r'"C:\Program Files\Nano\nano.exe"');

      await updatedService.setEnabled(false);
      expect(runRegistry.containsKey('Nano'), isFalse);
      expect(await updatedService.isEnabled(), isFalse);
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
