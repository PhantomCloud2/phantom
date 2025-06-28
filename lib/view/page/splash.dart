import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:phantom/services/http_client.dart';
import 'package:phantom/store/localStorage.dart';
import 'package:phantom/utils/index.dart';
import 'package:provider/provider.dart';
import 'package:phantom/store/index.dart';
import 'package:shared_preferences/shared_preferences.dart';

class SplashPage extends StatefulWidget {
  const SplashPage({super.key});

  @override
  State<SplashPage> createState() => _SplashPageState();
}

class _SplashPageState extends State<SplashPage> {
  String? _errorMessage; // 新增状态变量用于存储错误信息

  @override
  void initState() {
    super.initState();
    _navigateToNextScreen();
  }

  Future<void> _navigateToNextScreen() async {
    final prefs = await SharedPreferences.getInstance();
    final isFirstLaunch = prefs.getBool('is_first_launch') ?? true;
    final token = prefs.getString('token');

    // 获取全局状态
    if (!mounted) return;
    final store = Provider.of<GlobalStore>(context, listen: false);
    final localStorage = Provider.of<LocalStorage>(context, listen: false);

    // 确保基本配置已加载
    try {
      await localStorage.init();
      final u = (await getBaseConfig());
      await store.initBackendUrl(u, token ?? '');
      await store.fetchCommonConfig();

      // 如果用户已登录，加载用户相关配置
      if (token != null) {
        await store.fetchUserCommonConfig();
        await store.fetchUserInfo();
        await store.fetchSubscription();
        await store.fetchVersion();
        await store.fetchStat();
        if (!store.isLogin) store.toggleLogin();
      }
    } catch (e) {
      // 处理错误
      setState(() {
        _errorMessage = '初始化错误: $e'; // 更新错误信息
      });
      return; // 退出函数
    }

    // 延迟2秒以显示启动页面
    // await Future.delayed(const Duration(seconds: 2));

    if (!mounted) return;

    if (isFirstLaunch) {
      // 首次启动，导航到引导页
      context.go('/onboarding');
      // 更新首次启动状态
      await prefs.setBool('is_first_launch', false);
    } else if (token != null) {
      // 已登录，导航到主页
      context.go('/home');
    } else {
      // 未登录，导航到登录页
      context.go('/auth/login');
    }
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme color = theme.colorScheme;
    return Scaffold(
      backgroundColor: color.surface,
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // 应用logo
            Icon(
              Icons.rocket_launch,
              size: 120,
              color: color.primary,
              shadows: [
                Shadow(
                  color: color.primary.withOpacity(0.3),
                  offset: const Offset(-2.0, 2.0),
                  blurRadius: 15.0,
                ),
              ],
            ),
            // Image.asset(
            //   'assets/images/logo-t.png',
            //   width: 120,
            //   height: 120,
            //   // 如果没有logo资源，可以使用以下替代方案
            //   errorBuilder: (context, error, stackTrace) =>
            // ),
            const SizedBox(height: 24),
            Text(
              'Phantom',
              style: TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.normal,
                color: Colors.black,
                shadows: [
                  Shadow(
                    color: color.primary.withOpacity(0.2),
                    // offset: const Offset(2.0, 2.0),
                    blurRadius: 5.0,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            if (_errorMessage != null) ...[
              Text(
                _errorMessage!,
                style: const TextStyle(color: Colors.red),
              ),
              const SizedBox(height: 8),
              FilledButton.icon(
                onPressed: () {
                  setState(() {
                    _errorMessage = null; // 清除错误信息
                  });
                  _navigateToNextScreen(); // 重试
                },
                icon: const Icon(Icons.refresh),
                label: const Text('重试'),
              )
            ] else
              CircularProgressIndicator(
                color: color.onSurface,
              ),
          ],
        ),
      ),
    );
  }
}
