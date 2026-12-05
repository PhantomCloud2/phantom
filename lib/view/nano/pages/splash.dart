import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:phantom/config/brand_config.dart';
import 'package:phantom/gen/translations.g.dart';
import 'package:phantom/localization/i18n.dart';
import 'package:phantom/state/bootstrap.dart';
import 'package:phantom/state/providers.dart';
import 'package:phantom/state/updates.dart';
import 'package:phantom/utils/platform_utils.dart';
import 'package:phantom/view/nano/pages/my/settings/nano_update_dialog.dart';
import 'package:phantom/view/nano/theme/nano_theme.dart';
import 'package:phantom/view/nano/widgets/faq_sheet.dart';
import 'package:phantom/view/nano/widgets/logo_with_orbits.dart';
import 'package:phantom/view/nano/widgets/nano_desktop_background.dart';
import 'package:phantom/view/nano/widgets/nano_update_pill.dart';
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
  ProviderSubscription<UpdateInfo?>? _updateSubscription;
  bool _isForceUpdateDialogShowing = false;

  @override
  void initState() {
    super.initState();
    _updateSubscription = ref.listenManual(
      splashUpdateControllerProvider.select((controller) => controller.state.data),
      (previous, next) {
        if (next?.forceUpdate == true &&
            _errorMessage != null &&
            (previous?.forceUpdate != true ||
                previous?.minVersion != next?.minVersion)) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted && _errorMessage != null) {
              _openUpdateDialog(next!, forceUpdate: true);
            }
          });
        }
      },
      fireImmediately: true,
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _navigateToNextScreen();
      }
    });
  }

  @override
  void dispose() {
    _updateSubscription?.close();
    super.dispose();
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
      unawaited(_checkFallbackUpdate());
    }
  }

  Future<void> _checkFallbackUpdate() async {
    final updates = ref.read(splashUpdateControllerProvider);
    final existing = updates.state.data;
    if (existing != null && (existing.hasUpdate || existing.forceUpdate)) {
      if (existing.forceUpdate) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && _errorMessage != null) {
            _openUpdateDialog(existing, forceUpdate: true);
          }
        });
      }
      return;
    }
    if (updates.state.loading) return;
    try {
      await updates.refresh();
    } catch (_) {
      /* Optional fallback update check on splash failure. */
    }
  }

  Future<void> _openUpdateDialog(
    UpdateInfo info, {
    required bool forceUpdate,
  }) async {
    if (forceUpdate && _isForceUpdateDialogShowing) return;
    if (forceUpdate) _isForceUpdateDialogShowing = true;
    final fallbackVersion =
        ref.read(configurationControllerProvider).state.device?.version ?? '';
    try {
      await NanoUpdateDialog.show(
        context,
        currentVersion: info.currentVersion ?? fallbackVersion,
        newVersion: info.newVersion ?? '',
        downloadUrl: info.downloadUrl ?? '',
        targetUri: info.targetUri,
        forceUpdate: forceUpdate,
      );
    } finally {
      if (forceUpdate) {
        _isForceUpdateDialogShowing = false;
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = ref.watch(globalStoreProvider);
    final updateInfo = ref.watch(
      splashUpdateControllerProvider.select((controller) => controller.state.data),
    );
    final showUpdatePill = updateInfo?.hasUpdate == true;
    final isDesktop =
        PlatformUtils.isDesktop || MediaQuery.sizeOf(context).width >= 540;
    final p = NanoPalette.of(context);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: p.isDark ? Brightness.light : Brightness.dark,
        statusBarBrightness: p.isDark ? Brightness.dark : Brightness.light,
        systemNavigationBarColor: Colors.transparent,
        systemNavigationBarIconBrightness:
            p.isDark ? Brightness.light : Brightness.dark,
      ),
      child: Scaffold(
        backgroundColor: NanoDesktopBackgroundScope.isActiveOf(context)
            ? Colors.transparent
            : p.bgCanvas,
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
                  color: p.brandPrimary.withValues(alpha: p.isDark ? 0.14 : 0.06),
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
                  color: p.brandPrimary.withValues(alpha: p.isDark ? 0.10 : 0.05),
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
                        style: TextStyle(
                          fontSize: 28,
                          fontWeight: FontWeight.w800,
                          color: p.textPrimary,
                          letterSpacing: -0.5,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Next Generation Network Service',
                        style: TextStyle(
                          fontSize: 13,
                          color: p.textMuted,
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
                            color: p.surface,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: p.dangerBorder,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: p.shadowColor,
                                blurRadius: 10,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          child: Text(
                            _errorMessage!,
                            style: TextStyle(
                              color: p.dangerFg,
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
                              p: p,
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
                                p: p,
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
                        SizedBox(
                          width: 28,
                          height: 28,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.5,
                            color: p.brandPrimary,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),

            // ── 顶部提示栏（居中更新胶囊 + 右上角常见问题入口，位于顶部安全区内） ──
            if (_errorMessage != null)
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: SafeArea(
                  bottom: false,
                  child: Padding(
                    padding: EdgeInsets.only(
                      top: isDesktop ? 12 : 14,
                      left: 20,
                      right: 20,
                    ),
                    child: Row(
                      children: [
                        // 左侧占位与右侧问号按钮等宽，确保更新胶囊水平居中
                        const SizedBox(width: 36, height: 36),
                        Expanded(
                          child: Center(
                            child: showUpdatePill
                                ? Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                    ),
                                    child: NanoUpdatePill(
                                      version: updateInfo?.newVersion,
                                      onTap: () => _openUpdateDialog(
                                        updateInfo!,
                                        forceUpdate: updateInfo.forceUpdate,
                                      ),
                                    ),
                                  )
                                : const SizedBox.shrink(),
                          ),
                        ),
                        const NanoFaqButton(),
                      ],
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
    required NanoPalette p,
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
        gradient: isPrimary
            ? (p.isDark
                  ? NanoColors.storeBtnGradientDark
                  : NanoColors.storeBtnGradient)
            : null,
        color: isPrimary ? null : p.surface,
        borderRadius: radius,
        border: isPrimary
            ? null
            : Border.all(
                color: p.isDark
                    ? p.border
                    : const Color(0xFF7B70F6).withValues(alpha: 0.35),
                width: 1.2,
              ),
        boxShadow: [
          if (isPrimary)
            BoxShadow(
              color: p.isDark
                  ? NanoColors.storeBtnShadowDark
                  : const Color(0xFF7B70F6).withValues(alpha: 0.32),
              blurRadius: 12,
              offset: const Offset(0, 4),
            )
          else
            BoxShadow(
              color: p.shadowColor,
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: radius,
          focusColor: isPrimary ? const Color(0x47FFFFFF) : null,
          onTap: onPressed,
          child: Center(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  icon,
                  size: 18,
                  color: isPrimary ? Colors.white : p.brandPrimary,
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: isPrimary ? Colors.white : p.brandPrimary,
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
