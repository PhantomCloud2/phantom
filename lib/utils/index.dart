import 'dart:io';
import 'dart:math' as math;
import 'package:phantom/utils/platform_utils.dart';

/// 将秒级 Unix 时间戳格式化为本地时间字符串（如 "2024-05-01 13:00:00"）
String formatUnixTimestamp(int? seconds) {
  if (seconds == null || seconds <= 0) return '';
  final date = DateTime.fromMillisecondsSinceEpoch(seconds * 1000);
  return date.toString().split('.')[0];
}

const maxDelay = 5000;
const int _minFakeDelay = 6;
const int _maxFakeDelay = 120;
const double _delayScaleK = 0.02;
final double _delayLogDenominator = math.log(1.0 + _delayScaleK * maxDelay);

/// 延迟分级枚举（基于映射后假延迟判定）
enum DelayLevel { good, medium, slow, timeout }

/// 单次解析后的延迟展示信息，避免同一组件内多次重复计算对数映射
typedef DelayInfo = ({bool isTimeout, int displayDelay, DelayLevel level});

/// 判定节点是否未测速或超时
bool isDelayTimeout(int delay) => delay <= 0 || delay > maxDelay;

int _mapValidDelay(int delay) {
  final ratio = math.log(1.0 + _delayScaleK * delay) / _delayLogDenominator;
  final ratioSq = ratio * ratio;
  final mapped =
      _minFakeDelay + ((_maxFakeDelay - _minFakeDelay) * ratioSq).round();
  return mapped.clamp(_minFakeDelay, _maxFakeDelay);
}

/// 将真实延迟（1~5000ms）单调平滑映射为 6~120ms 假延迟（绝无排名倒挂）
int fakeDelay(int delay) {
  if (isDelayTimeout(delay)) return delay;
  return _mapValidDelay(delay);
}

/// 根据假延迟计算等级：
/// 80 以内绿；80~100 黄；100~120 红；超过 120 算超时
DelayLevel delayLevelFromMapped(int mapped) {
  if (mapped <= 0 || mapped > _maxFakeDelay) return DelayLevel.timeout;
  if (mapped <= 80) return DelayLevel.good;
  if (mapped <= 100) return DelayLevel.medium;
  return DelayLevel.slow;
}

/// 一次性解析延迟的超时状态、映射值与等级
DelayInfo resolveDelay(int delay) {
  if (isDelayTimeout(delay)) {
    return (isTimeout: true, displayDelay: delay, level: DelayLevel.timeout);
  }
  final mapped = _mapValidDelay(delay);
  final level = delayLevelFromMapped(mapped);
  return (
    isTimeout: level == DelayLevel.timeout,
    displayDelay: mapped,
    level: level,
  );
}

/// 统一获取节点延迟等级（Phantom 与 Nano 统一口径）
DelayLevel getDelayLevel(int delay) => resolveDelay(delay).level;

// 匹配国旗、旗帜类emoji的正则表达式（全局预编译单例，避免滚动列表时重复实例化）
// 包括：🏳️, 🏴, 🏴‍☠️, 🏁, 🚩, 🏳️‍🌈 等，以及 ❇️
final RegExp _flagEmojiRegex = RegExp(
  r'[\u{1F1E6}-\u{1F1FF}]{2}|[\u{1F3F3}\u{1F3F4}](?:\u{E0067}\u{E0062}(?:\u{E0065}\u{E006E}\u{E0067}|\u{E0077}\u{E006C}\u{E0073}|\u{E0073}\u{E0063}\u{E0074})\u{E007F}|\u200D\u{1F308})|\u{2747}',
  unicode: true,
);

// 移除国旗emoji
String removeFlagEmojis(String input) {
  return input.replaceAll(_flagEmojiRegex, '');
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
