import 'package:phantom/models/ticket.dart';
import 'package:phantom/models/user.dart';
import 'package:phantom/gen/translations.g.dart';
import 'package:phantom/models/plan.dart';
import 'package:phantom/models/order.dart';
import 'package:phantom/state/app_state.dart';
import 'package:phantom/utils/index.dart';

Map<String, String> get periodText => {
  'month_price': t.order.periodText.month_price,
  'quarter_price': t.order.periodText.quarter_price,
  'half_year_price': t.order.periodText.half_year_price,
  'year_price': t.order.periodText.year_price,
  'two_year_price': t.order.periodText.two_year_price,
  'three_year_price': t.order.periodText.three_year_price,
  'onetime_price': t.order.periodText.onetime_price,
  'reset_price': t.order.periodText.reset_price,
};

/// 流量进度条填充比例（剩余 ÷ 总量，0~1）。
///
/// 首页订阅卡片与「我的」页套餐卡片共用，按剩余流量计算并保证口径一致。
/// 总量或剩余流量 <= 0 时返回 0.0；若仍有剩余流量但比例极低时，至少显示 [min] 的宽度，避免有剩余流量却看起来完全空着。
double trafficRemainingFraction(
  Map<String, double> flow, {
  double min = 0.02,
}) {
  final total = flow['totalFlow'] ?? 0.0;
  if (total <= 0) return 0.0;

  final double remain;
  if (flow['remainFlow'] != null) {
    remain = flow['remainFlow']!;
  } else if (flow['usedFlow'] != null) {
    remain = total - flow['usedFlow']!;
  } else if (flow['usedPercent'] != null) {
    remain = total * (1.0 - flow['usedPercent']! / 100.0);
  } else {
    remain = 0.0;
  }

  if (remain <= 0) return 0.0;

  return (remain / total).clamp(min, 1.0);
}

/// 兼容旧调用：已切换为按剩余流量计算
@Deprecated('Use trafficRemainingFraction instead')
double trafficUsedFraction(Map<String, double> flow, {double min = 0.02}) {
  return trafficRemainingFraction(flow, min: min);
}

String formatDelayText(DelayInfo info) {
  return info.isTimeout ? t.nodes.timeout : '${info.displayDelay} ms';
}

String getDelayText(int delay) => formatDelayText(resolveDelay(delay));

extension PlanPricePresentation on PlanPriceItem {
  String get label => periodText[periodKey] ?? periodKey;
}

extension OrderPresentation on Order {
  String get periodLabel => periodText[period] ?? period;
  String get formattedCreatedAt => formatUnixTimestamp(createdAt);
  String get formattedUpdatedAt => formatUnixTimestamp(updatedAt);
}

extension AccountPresentation on GlobalStore {
  String get displayPlanName => isOfflineMode
      ? t.home.offlinePlan
      : isLogin && sub?.plan?.name != null
      ? sub!.plan!.name
      : t.my.notPurchased;

  /// 当前账号的展示头像（离线模式或未登录返回 null，否则使用用户展示头像）
  String? get displayAvatarUrl =>
      (isOfflineMode || userInfo == null) ? null : userInfo!.displayAvatarUrl;
}

extension UserPresentation on UserInfo {
  /// 获取用户展示头像（与 commit dc05e769 一致：优先 QQ 邮箱头像，其余邮箱统一使用 loliapi，加载失败自动切换美团备用头像）
  String? get displayAvatarUrl {
    final emailStr = email.trim();
    final lowerEmail = emailStr.toLowerCase();
    if (lowerEmail.endsWith('@qq.com') || lowerEmail.endsWith('@vip.qq.com')) {
      final qqNumber = emailStr.split('@').first.trim();
      // 仅当 QQ 号为纯数字时才请求 qlogo，避免英文别名邮箱命中腾讯默认企鹅占位图
      if (qqNumber.isNotEmpty && RegExp(r'^\d+$').hasMatch(qqNumber)) {
        return 'https://q1.qlogo.cn/g?b=qq&s=640&nk=$qqNumber';
      }
    }

    // 默认使用 loliapi.com 随机二次元头像（支持 302 重定向自动跟随）
    return 'https://www.loliapi.com/acg/pp/';
  }
}

extension TicketPresentation on Ticket {
  String get formattedCreatedAt => formatUnixTimestamp(createdAt);
  String get formattedUpdatedAt => formatUnixTimestamp(updatedAt);
  String get formattedCreatedMinute => formatUnixToDateMinute(createdAt);
}

extension TicketMessagePresentation on TicketMessage {
  String get formattedCreatedAt => formatUnixTimestamp(createdAt);
  String get formattedCreatedMinute => formatUnixToDateMinute(createdAt);

  DateTime get dateTime =>
      DateTime.fromMillisecondsSinceEpoch(createdAt * 1000);

  String get timeMinute {
    final dt = dateTime;
    final hh = dt.hour.toString().padLeft(2, '0');
    final mm = dt.minute.toString().padLeft(2, '0');
    return '$hh:$mm';
  }

  String get dateKey {
    final dt = dateTime;
    final y = dt.year.toString().padLeft(4, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final d = dt.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  String get dateLabel {
    final dt = dateTime;
    return t.general.dateMonthDay(month: dt.month, day: dt.day);
  }
}

String formatUnixToDateMinute(int? seconds) {
  if (seconds == null || seconds <= 0) return '';
  final date = DateTime.fromMillisecondsSinceEpoch(seconds * 1000);
  final y = date.year.toString().padLeft(4, '0');
  final m = date.month.toString().padLeft(2, '0');
  final d = date.day.toString().padLeft(2, '0');
  final hh = date.hour.toString().padLeft(2, '0');
  final mm = date.minute.toString().padLeft(2, '0');
  return '$y-$m-$d $hh:$mm';
}
