import 'dart:io';

abstract class PlatformUtils {
  static bool get isDesktop =>
      Platform.isLinux || Platform.isWindows || Platform.isMacOS;

  /// Returns true when running on macOS 26 or later.
  /// macOS version is parsed from Platform.operatingSystemVersion which
  /// has the form "Version X.Y.Z (Build XXXXXXXX)".
  static bool get isMacOS26OrAbove {
    if (!Platform.isMacOS) return false;
    try {
      final versionStr = Platform.operatingSystemVersion;
      final match = RegExp(r'Version\s+(\d+)').firstMatch(versionStr);
      if (match != null) {
        final major = int.parse(match.group(1)!);
        return major >= 26;
      }
    } catch (_) {}
    return false;
  }
}
