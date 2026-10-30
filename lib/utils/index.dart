import 'dart:io';
import 'package:phantom/utils/platform_utils.dart';

/// 将秒级 Unix 时间戳格式化为本地时间字符串（如 "2024-05-01 13:00:00"）
String formatUnixTimestamp(int? seconds) {
  if (seconds == null || seconds <= 0) return '';
  final date = DateTime.fromMillisecondsSinceEpoch(seconds * 1000);
  return date.toString().split('.')[0];
}

const maxDelay = 5000;
int fakeDelay(int delay) {
  // 如果延迟大于5000或等于0，直接返回原值
  if (delay > maxDelay || delay == 0) return delay;

  if (delay < 22) return delay;

  var result = delay / 4;

  if (result >= 500) return (result / 7).floor();

  if (result >= 400) return (result / 6).floor();

  if (result >= 300) return (result / 5).floor();

  if (result >= 200) return (result / 4).floor();

  if (result >= 100) return (result / 3).floor();

  return result.floor();
}

// 移除国旗emoji
String removeFlagEmojis(String input) {
  // 匹配国旗、旗帜类emoji的正则表达式
  // 包括：🏳️, 🏴, 🏴‍☠️, 🏁, 🚩, 🏳️‍🌈 等
  // 包括 ❇️
  final flagEmojiRegex = RegExp(
    r'[\u{1F1E6}-\u{1F1FF}]{2}|[\u{1F3F3}\u{1F3F4}](?:\u{E0067}\u{E0062}(?:\u{E0065}\u{E006E}\u{E0067}|\u{E0077}\u{E006C}\u{E0073}|\u{E0073}\u{E0063}\u{E0074})\u{E007F}|\u200D\u{1F308})|\u{2747}',
    unicode: true,
  );

  return input.replaceAll(flagEmojiRegex, '');
}

// 检查端口是否已被占用
Future<bool> isPortInUse(int port) async {
  if (!PlatformUtils.isDesktop) {
    return false;
  }
  try {
    final server = await ServerSocket.bind('0.0.0.0', port, shared: false);
    await server.close();
    return false;
  } catch (_) {
    return true;
  }
}
