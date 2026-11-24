import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:phantom/config/brand_config.dart';
import 'package:phantom/gen/translations.g.dart';
import 'package:phantom/localization/i18n.dart';
import 'package:phantom/state/bootstrap.dart';
import 'package:phantom/state/providers.dart';
import 'package:phantom/view/nano/theme/nano_theme.dart';
import 'package:phantom/view/nano/widgets/logo_with_orbits.dart';
import 'package:phantom/view/shared/dialogs/error_dialog.dart';
import 'package:phantom/view/shared/presentation/links.dart';

/// Nano 专属启动页（星轨立体徽章与柔光环境背景）
class NanoSplashPage extends ConsumerStatefulWidget {
  const NanoSplashPage({super.key});

  @override
  ConsumerState<NanoSplashPage> createState() => _NanoSplashPageState();
}

class _NanoSplashPageState extends ConsumerState<NanoSplashPage> {
  String? _errorMessage;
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
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _errorMessage = t.splash.initErr;
        _canEnterOfflineMode = bootstrap.state.canEnterOffline;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = ref.watch(globalStoreProvider);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.dark,
        statusBarBrightness: Brightness.light,
        systemNavigationBarColor: Colors.transparent,
        systemNavigationBarIconBrightness: Brightness.dark,
      ),
      child: Scaffold(
        backgroundColor: const Color(0xFFFAF9FE),
        floatingActionButton:
            (_errorMessage != null && store.chatUrl.isNotEmpty)
                ? FloatingActionButton(
                    tooltip: t.menu.more.support.cs,
                    backgroundColor: NanoColors.storeBtn1,
                    foregroundColor: Colors.white,
                    elevation: 3,
                    onPressed: () => openExternalLink(store.customerServiceUri),
                    child: const Icon(Icons.support_agent_rounded),
                  )
                : null,
        body: Stack(
          children: [
            // ── 背景微紫柔和漫反射环境光晕 ──
            Positioned(
              top: -80,
              left: -80,
              child: Container(
                width: 280,
                height: 280,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: const Color(0xFF6F32E8).withValues(alpha: 0.06),
                ),
              ),
            ),
            Positioned(
              bottom: -60,
              right: -60,
              child: Container(
                width: 280,
                height: 280,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: const Color(0xFF6F32E8).withValues(alpha: 0.05),
                ),
              ),
            ),

            // ── 核心内容 ──
            SafeArea(
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 32),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const LogoWithOrbits(size: 160),
                      const SizedBox(height: 20),
                      Text(
                        BrandConfig.nano.appName,
                        style: const TextStyle(
                          fontSize: 28,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF1E1E3F),
                          letterSpacing: -0.5,
                        ),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Next Generation Network Service',
                        style: TextStyle(
                          fontSize: 13,
                          color: Color(0xFF8E8EA9),
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 36),

                      if (_errorMessage != null) ...[
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 20,
                            vertical: 12,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: Colors.redAccent.withValues(alpha: 0.2),
                            ),
                            boxShadow: const [
                              BoxShadow(
                                color: Color(0x0A000000),
                                blurRadius: 10,
                                offset: Offset(0, 4),
                              ),
                            ],
                          ),
                          child: Text(
                            _errorMessage!,
                            style: const TextStyle(
                              color: Colors.redAccent,
                              fontSize: 13,
                              height: 1.4,
                              fontWeight: FontWeight.w500,
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ),
                        const SizedBox(height: 20),
                        Wrap(
                          alignment: WrapAlignment.center,
                          spacing: 12,
                          runSpacing: 10,
                          children: [
                            _buildActionButton(
                              width: _canEnterOfflineMode ? 136 : 144,
                              isPrimary: true,
                              icon: Icons.refresh_rounded,
                              label: t.general.retry,
                              onPressed: () {
                                setState(() {
                                  _errorMessage = null;
                                  _canEnterOfflineMode = false;
                                });
                                _navigateToNextScreen(useRetryUrls: true);
                              },
                            ),
                            if (_canEnterOfflineMode)
                              _buildActionButton(
                                width: 136,
                                isPrimary: false,
                                icon: Icons.cloud_off_rounded,
                                label: t.splash.offlineMode,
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
                              ),
                          ],
                        ),
                      ] else
                        const SizedBox(
                          width: 28,
                          height: 28,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.5,
                            color: NanoColors.primaryPurple,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),

            // ── 右上角常见问题入口（位于顶部安全区内，避免遮挡状态栏或截断背景光晕） ──
            if (_errorMessage != null)
              SafeArea(
                child: Align(
                  alignment: Alignment.topRight,
                  child: Padding(
                    padding: const EdgeInsets.only(top: 4, right: 8),
                    child: IconButton(
                      tooltip: t.questions.pageTitle,
                      onPressed: () => context.push('/questions'),
                      icon: const Icon(
                        Icons.help_outline_rounded,
                        color: NanoColors.primaryPurple,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildActionButton({
    required double width,
    double height = 44,
    double borderRadius = 999,
    required bool isPrimary,
    required IconData icon,
    required String label,
    required VoidCallback onPressed,
  }) {
    final radius = BorderRadius.circular(borderRadius);

    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        gradient: isPrimary ? NanoColors.storeBtnGradient : null,
        color: isPrimary ? null : Colors.white,
        borderRadius: radius,
        border: isPrimary
            ? null
            : Border.all(
                color: const Color(0xFF7B70F6).withValues(alpha: 0.35),
                width: 1.2,
              ),
        boxShadow: [
          if (isPrimary)
            BoxShadow(
              color: const Color(0xFF7B70F6).withValues(alpha: 0.32),
              blurRadius: 12,
              offset: const Offset(0, 4),
            )
          else
            BoxShadow(
              color: const Color(0xFF6F32E8).withValues(alpha: 0.05),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: radius,
          onTap: onPressed,
          child: Center(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  icon,
                  size: 18,
                  color: isPrimary ? Colors.white : NanoColors.primaryPurple,
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color:
                          isPrimary ? Colors.white : NanoColors.primaryPurple,
                      fontSize: 14.5,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0.3,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
