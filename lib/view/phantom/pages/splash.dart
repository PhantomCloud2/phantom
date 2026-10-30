import 'package:phantom/state/bootstrap.dart';
import 'package:phantom/view/shared/dialogs/error_dialog.dart';
import 'package:phantom/view/shared/presentation/errors.dart';
import 'package:phantom/view/shared/presentation/links.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:phantom/config/brand_config.dart';
import 'package:phantom/config/brand_ui_config.dart';
import 'package:phantom/gen/translations.g.dart';
import 'package:phantom/state/providers.dart';
import 'package:phantom/localization/i18n.dart';
import 'package:phantom/view/phantom/pages/home/question/index.dart';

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
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _navigateToNextScreen();
      }
    });
  }

  Future<void> _navigateToNextScreen({bool useRetryUrls = false}) async {
    final bootstrap = ref.read(bootstrapControllerProvider);
    try {
      final destination = await bootstrap.start(
        ref.read(i18nManagerProvider).currentLanguageCode,
        retry: useRetryUrls,
      );
      if (!mounted) return;
      context.go(
        destination == BootstrapDestination.onboarding
            ? '/onboarding'
            : '/home',
      );
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _errorMessage = t.splash.initErr(error: describeError(error));
        _canEnterOfflineMode = bootstrap.state.canEnterOffline;
      });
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
              onPressed: () => openExternalLink(store.customerServiceUri),
              child: const Icon(Icons.support_agent_outlined),
            )
          : null,
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // 应用logo
            Image.asset(BrandUiConfig.logoTitle, width: 100, height: 100),
            const SizedBox(height: 6),
            Text(
              BrandConfig.appName,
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
                        try {
                          ref
                              .read(bootstrapControllerProvider)
                              .enterOfflineMode();
                        } catch (error) {
                          showErrorDialog(context, error: error);
                          return;
                        }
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
