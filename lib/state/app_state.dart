import 'package:phantom/state/links.dart' as links;
import 'package:phantom/config/brand_config.dart';
import 'package:phantom/models/user.dart';
import 'package:phantom/models/index.dart';
import 'package:phantom/services/device_info.dart';
import 'package:flutter/foundation.dart';
import 'package:phantom/state/account.dart';
import 'package:phantom/state/configuration.dart';
import 'package:phantom/state/session.dart';

/// Read-only compatibility projection for existing Flutter views.
/// All data and actions are owned by the feature controllers, not by this facade.
class GlobalStore extends ChangeNotifier {
  final ConfigurationController configuration;
  final AccountController account;
  final SessionController session;
  GlobalStore(this.configuration, this.account, this.session) {
    configuration.addListener(notifyListeners);
    account.addListener(notifyListeners);
    session.addListener(notifyListeners);
  }
  bool get isLogin => session.state.isLogin;
  bool get isOfflineMode => session.state.isOfflineMode;
  String get backendUrl => configuration.state.backendUrl;
  String get chatUrl => configuration.state.chatUrl;
  String get owUrl => configuration.state.owUrl;
  String get iosUrl => configuration.state.iosUrl;
  String get storeUrl => configuration.state.storeUrl;
  AppDeviceInfo? get curPackage => configuration.state.device;
  CommonConfig? get config => configuration.state.common;
  UserInfo? get userInfo => account.state.user;
  Subscribe? get sub => account.state.subscription;
  UserCommonConfig? get uC => account.state.config;
  List<int> get stat => account.state.statistics;
  bool get isAgent => account.state.user?.commissionType == 1;
  Map<String, double> get flowData => account.flowData;
  int? get subRemainingDays => account.subRemainingDays;
  bool get hasValidSubscription => account.hasValidSubscription;
  bool get isSubPermanent => account.isSubPermanent;
  bool get isFlowUsedUp => account.isFlowUsedUp;
  int get unpaidOrdersCount => stat.isNotEmpty ? stat[0] : 0;
  /// 客服已回复待处理的工单数量 (结合后端 getStat 与 ticket 列表精准计算)
  int get repliedTicketsCount => account.state.repliedTicketsCount;
  int get pendingTicketsCount => repliedTicketsCount;
  bool get hasPendingNotifications =>
      unpaidOrdersCount > 0 || repliedTicketsCount > 0;
  Uri? get customerServiceUri => links.customerServiceUri(
    configuration.state,
    account.state,
    isLogin,
    flowData,
  );
  Uri? get officialWebsiteUri => owUrl.isEmpty ? null : Uri.tryParse(owUrl);
  Uri? get telegramUri => BrandConfig.telegramChannelUrl.isEmpty
      ? null
      : Uri.tryParse(BrandConfig.telegramChannelUrl);
  Future<void> fetchUserInfo() => account.fetchUserInfo();
  Future<void> fetchSubscription() => account.fetchSubscription();
  Future<void> fetchStat() => account.fetchStat();
  @override
  void dispose() {
    configuration.removeListener(notifyListeners);
    account.removeListener(notifyListeners);
    session.removeListener(notifyListeners);
    super.dispose();
  }
}
