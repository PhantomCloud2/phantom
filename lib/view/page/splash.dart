import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:phantom/data/offline_sub.dart';
import 'package:phantom/data/settings.dart';
import 'package:phantom/gen/translations.g.dart';
import 'package:phantom/services/http_client.dart';
import 'package:phantom/store/providers.dart';
import 'package:phantom/utils/index.dart';
import 'package:phantom/view/page/home/question/index.dart';
import 'package:url_launcher/url_launcher.dart';

class SplashPage extends ConsumerStatefulWidget {
  const SplashPage({super.key});

  @override
  ConsumerState<SplashPage> createState() => _SplashPageState();
}

class _SplashPageState extends ConsumerState<SplashPage> {
  String? _errorMessage; // 新增状态变量用于存储错误信息
  bool _canEnterOfflineMode = false;

  @override
  void initState() {
    super.initState();
    _navigateToNextScreen();
  }

  Future<void> _navigateToNextScreen({bool useRetryUrls = false}) async {
    try {
      final isFirstLaunch = AppSettings.isFirstLaunch.value;
      final token = AppSettings.token.value;

      await HttpClient().init(); // 补充内置根证书

      if (!mounted) return;
      final store = ref.read(globalStoreProvider);
      final i18n = ref.read(i18nManagerProvider);

      // 确保基本配置已加载
      final u = await getBaseConfig(useRetryUrls: useRetryUrls);
      await store.initBackendUrl(u, token, i18n.currentLanguageCode);
      await store.fetchCommonConfig();

      // 如果用户已登录，加载用户相关配置
      if (token.isNotEmpty) {
        await store.fetchUserCommonConfig();
        await store.fetchUserInfo();
        await store.fetchSubscription();
        await store.fetchVersion();

        // 所有用户相关数据加载成功后才设置登录状态
        if (!store.isLogin) store.toggleLogin();
      }

      // 延迟一点时间以显示启动页面（可选）
      // await Future.delayed(const Duration(seconds: 1));

      if (!mounted) return;

      if (isFirstLaunch) {
        // 首次启动，导航到引导页
        context.go('/onboarding');
      } else if (token.isNotEmpty && store.isLogin) {
        // 已登录且数据加载成功，导航到主页
        context.go('/home');
      } else {
        // 未登录或登录失败，导航到登录页
        context.go('/home');
      }
    } catch (e) {
      // 处理初始化错误
      debugPrint('初始化错误: $e');
      if (mounted) {
        final canOffline = e is BaseConfigException;
        setState(() {
          _errorMessage = t.splash.initErr(error: e.toString());
          _canEnterOfflineMode = canOffline;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme color = theme.colorScheme;
    final store = ref.watch(globalStoreProvider);
    return Scaffold(
      backgroundColor: color.surface,
      appBar: _errorMessage == null
          ? null
          : AppBar(
              backgroundColor: Colors.transparent,
              elevation: 0,
              scrolledUnderElevation: 0,
              automaticallyImplyLeading: false,
              actions: [
                IconButton(
                  tooltip: t.questions.pageTitle,
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const QuestionsPage()),
                    );
                  },
                  icon: const Icon(Icons.help_outline_outlined),
                ),
              ],
            ),
      floatingActionButton: (_errorMessage != null && store.chatUrl.isNotEmpty)
          ? FloatingActionButton(
              tooltip: t.menu.more.support.cs,
              onPressed: () async {
                final queryParameters = {
                  'email': '',
                  'Plan': '',
                  'Balance': '',
                  'ExpireTime': DateTime.fromMillisecondsSinceEpoch(
                    0 * 1000,
                  ).toString().split('.')[0],
                  'UsedTraffic': "",
                  'AllTraffic': "",
                };
                final u = Uri.parse(
                  store.chatUrl,
                ).replace(queryParameters: queryParameters);
                await launchUrl(u, mode: LaunchMode.platformDefault);
              },
              child: const Icon(Icons.support_agent_outlined),
            )
          : null,
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // 应用logo
            Image.asset('assets/images/logo-t.png', width: 100, height: 100),
            const SizedBox(height: 6),
            Text(
              'Phantom',
              style: TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.normal,
                color: Colors.black,
                shadows: [
                  Shadow(
                    color: color.primary.withOpacity(0.2),
                    blurRadius: 5.0,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            if (_errorMessage != null) ...[
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 32),
                child: Text(
                  _errorMessage!,
                  style: TextStyle(color: color.error, fontSize: 14),
                  textAlign: TextAlign.center,
                ),
              ),
              const SizedBox(height: 16),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 12,
                runSpacing: 10,
                children: [
                  FilledButton.icon(
                    onPressed: () {
                      setState(() {
                        _errorMessage = null; // 清除错误信息
                        _canEnterOfflineMode = false;
                      });
                      _navigateToNextScreen(useRetryUrls: true); // 重试
                    },
                    icon: const Icon(Icons.refresh),
                    label: Text(t.general.retry),
                  ),
                  if (_canEnterOfflineMode)
                    OutlinedButton.icon(
                      onPressed: () {
                        final cached =
                            OfflineSubStorage.read(AppSettings.token.value);
                        if (cached == null) {
                          showDialog(
                            context: context,
                            builder: (context) => AlertDialog(
                              title: Text(t.general.tips),
                              content: Text(t.proxies.offlineConfigEmpty),
                              actions: [
                                TextButton(
                                  onPressed: () => Navigator.of(context).pop(),
                                  child: Text(t.general.confirm),
                                ),
                              ],
                            ),
                          );
                          return;
                        }
                        ref.read(globalStoreProvider).enterOfflineMode();
                        context.go('/home');
                      },
                      icon: const Icon(Icons.cloud_off_outlined),
                      label: Text(t.splash.offlineMode),
                    ),
                ],
              ),
            ] else
              CircularProgressIndicator(color: color.primary),
          ],
        ),
      ),
    );
  }
}
