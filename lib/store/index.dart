import 'dart:io';

import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:phantom/gen/translations.g.dart';
import 'package:phantom/services/apis/index.dart';
import 'package:phantom/services/apis/user.dart';
import 'package:phantom/types/index.dart';
import 'package:phantom/types/user.dart';
import 'package:phantom/services/http_client.dart';

class GlobalStore extends ChangeNotifier {
  bool isLogin = false;
  bool _isOfflineMode = false;
  bool get isOfflineMode => _isOfflineMode;

  void enterOfflineMode() {
    _isOfflineMode = true;
    notifyListeners();
  }

  void exitOfflineMode() {
    _isOfflineMode = false;
    notifyListeners();
  }
  String backendUrl = '';
  String chatUrl = 'https://8.217.204.148/api/chat.html';
  String owUrl = '';
  String iosUrl = '';
  String storeUrl = '';

  PackageInfo? curPackage;

  initBackendUrl(
    Map<String, dynamic> u,
    String token,
    String curLangCode,
  ) async {
    curPackage = await PackageInfo.fromPlatform();
    backendUrl = HttpClient().dio.options.baseUrl = u['url'];
    HttpClient().dio.options.headers['User-Agent'] =
        'Phantom/${curPackage?.version ?? '1.0.0'} '
        '(${Platform.operatingSystem}; ${Platform.operatingSystemVersion})';
    HttpClient().dio.options.headers['Authorization'] = token;
    HttpClient().dio.options.headers['Content-Language'] = (curLangCode == 'zh'
        ? 'zh-CN'
        : curLangCode);

    chatUrl = u['chatUrl'] ?? '';
    owUrl = u['owUrl'] ?? '';
    // 官方网站（iOS 专用优先使用 iosUrl）
    iosUrl = u['iosUrl'] ?? owUrl;
    storeUrl = u['storeUrl'] ?? iosUrl;
    debugPrint('初始化后端地址: $backendUrl');
  }

  CommonConfig? config;

  Future<void> fetchCommonConfig() async {
    final c = CommonService();

    try {
      final res = await c.getCommonConfig();
      config = res.data;
      notifyListeners(); // 通知监听组件更新
      debugPrint('站点配置信息获取成功: ${config.toString()}');
    } catch (e) {
      debugPrint('初始化站点配置信息时发生错误: $e');
      rethrow;
    }
  }

  void toggleLogin() {
    isLogin = !isLogin;
    notifyListeners(); // 通知监听组件更新
  }

  bool _showBottomNav = true;
  bool get showBottomNav => _showBottomNav;

  void toggleBottomNav() {
    _showBottomNav = !_showBottomNav;
    notifyListeners();
  }

  UserInfo? userInfo;
  bool get isAgent => userInfo?.commissionType == 1;
  Future<void> fetchUserInfo() async {
    final userService = UserService();

    try {
      final res = await userService.info();
      userInfo = res.data;
      notifyListeners(); // 通知监听组件更新
      debugPrint('用户信息获取成功: ${userInfo.toString()}');
    } catch (e) {
      debugPrint('初始化用户信息时发生错误: $e');
      rethrow;
    }
  }

  UserCommonConfig? uC;
  Future<void> fetchUserCommonConfig() async {
    final userService = UserService();

    try {
      final res = await userService.getUserCommonConfig();
      uC = res.data;
      debugPrint('用户配置获取成功: ${res.data.toString()}');
    } catch (e) {
      debugPrint('初始化用户配置时发生错误: $e');
      rethrow;
    }
  }

  Subscribe? sub;
  Map<String, double> get flowData {
    final totalFlow = (sub?.transferEnable ?? 0) / 1024 / 1024 / 1024;
    final usedUploadFlow = (sub?.u ?? 0) / 1024 / 1024 / 1024;
    final usedDownFlow = (sub?.d ?? 0) / 1024 / 1024 / 1024;
    final usedFlow = usedDownFlow + usedUploadFlow;
    final remainFlow = totalFlow - usedFlow;
    final usedPercent = (usedFlow / totalFlow) * 100;

    return {
      'totalFlow': double.parse(totalFlow.toStringAsFixed(2)),
      'usedUploadFlow': double.parse(usedUploadFlow.toStringAsFixed(2)),
      'usedDownFlow': double.parse(usedDownFlow.toStringAsFixed(2)),
      'usedFlow': double.parse(usedFlow.toStringAsFixed(2)),
      'remainFlow': double.parse(remainFlow.toStringAsFixed(2)),
      'usedPercent': usedPercent,
    };
  }

  Future<void> fetchSubscription() async {
    final userService = UserService();

    try {
      final res = await userService.getSubscribe();
      sub = res.data;
      notifyListeners();
    } catch (e) {
      debugPrint('获取订阅信息时发生错误: $e');
      rethrow;
    }
  }

  List<int> stat = [];
  Future<void> fetchStat() async {
    final userService = UserService();
    try {
      final res = await userService.getStat();
      stat = res.data;
      notifyListeners();
      debugPrint('获取统计信息成功: ${stat.toString()}');
    } catch (e) {
      debugPrint('获取统计信息时发生错误: $e');
      rethrow;
    }
  }

  List<AppVersion>? v;
  String? minVersion;
  Future<void> fetchVersion() async {
    final userService = UserService();
    try {
      final res = await userService.getAppVersion(sub?.token ?? '');
      v = res.data;
      minVersion = res.minVersion;
      notifyListeners();
      debugPrint('获取版本信息成功: ${v.toString()}');
    } catch (e) {
      debugPrint('获取版本信息时发生错误: $e');
      // rethrow;
    }
  }

  void showAlert(
    BuildContext context,
    String message, {
    bool useRootNavigator = true,
  }) {
    showDialog(
      context: context,
      useRootNavigator: useRootNavigator,
      builder: (BuildContext context) {
        return AlertDialog(
          title: Text(t.general.tips),
          content: Text(message),
          actions: <Widget>[
            TextButton(
              child: Text(t.general.confirm),
              onPressed: () {
                Navigator.of(context).pop(); // 关闭弹窗
              },
            ),
          ],
        );
      },
    );
  }
}
