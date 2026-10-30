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

String getDelayText(int delay) {
  return (delay > maxDelay || delay == 0)
      ? t.nodes.timeout
      : '${fakeDelay(delay)} ms';
}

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
  /// 获取用户展示头像（优先 QQ 邮箱头像，其次服务端头像，无可用头像时返回 null）
  String? get displayAvatarUrl {
    final emailStr = email.trim();
    if (emailStr.toLowerCase().endsWith('@qq.com')) {
      final qqNumber = emailStr.split('@').first.trim();
      if (qqNumber.isNotEmpty) {
        return 'https://q1.qlogo.cn/g?b=qq&s=640&nk=$qqNumber';
      }
    }

    final trimmedAvatar = avatarUrl.trim();
    if (trimmedAvatar.isNotEmpty &&
        (trimmedAvatar.startsWith('https://') || trimmedAvatar.startsWith('http://')) &&
        !trimmedAvatar.contains('loliapi.com')) {
      // 若为 Gravatar 头像，统一替换为国内镜像 cravatar.cn 以确保连通性
      if (trimmedAvatar.contains('gravatar.com/avatar/')) {
        return trimmedAvatar.replaceFirst(
          RegExp(r'(?:[a-zA-Z0-9-]+\.)?gravatar\.com/avatar/'),
          'cravatar.cn/avatar/',
        );
      }
      return trimmedAvatar;
    }

    return null;
  }
}

extension TicketPresentation on Ticket {
  String get formattedCreatedAt => formatUnixTimestamp(createdAt);
  String get formattedUpdatedAt => formatUnixTimestamp(updatedAt);
}

extension TicketMessagePresentation on TicketMessage {
  String get formattedCreatedAt => formatUnixTimestamp(createdAt);
}
