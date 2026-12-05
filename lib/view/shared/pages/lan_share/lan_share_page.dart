import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:phantom/gen/translations.g.dart';
import 'package:phantom/services/lan_ip_service.dart';
import 'package:phantom/state/providers.dart';
import 'package:phantom/view/nano/widgets/nano_desktop_background.dart';
import 'package:phantom/view/shared/pages/lan_share/lan_share_colors.dart';

/// 局域网共享页面进入 PC 横向双栏的内容区最小宽度（对齐商店 kNanoStoreSplitBreakpoint = 640）。
const double kLanShareSplitBreakpoint = 640;

/// 局域网共享页面（严格对齐 局域网共享.html 视觉规范与交互，并支持 PC 端横向双栏布局）
class LanSharePage extends ConsumerStatefulWidget {
  const LanSharePage({super.key});

  @override
  ConsumerState<LanSharePage> createState() => _LanSharePageState();
}

class _LanSharePageState extends ConsumerState<LanSharePage> {
  final ValueNotifier<String?> _toastNotifier = ValueNotifier<String?>(null);
  final ValueNotifier<String> _protocolNotifier = ValueNotifier<String>('http');
  Timer? _toastTimer;

  void _showToast(String message) {
    _toastTimer?.cancel();
    _toastNotifier.value = message;
    _toastTimer = Timer(const Duration(milliseconds: 1800), () {
      _toastNotifier.value = null;
    });
  }

  @override
  void dispose() {
    _toastTimer?.cancel();
    _toastNotifier.dispose();
    _protocolNotifier.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = LanShareColors.of(context);
    final appName = ref.watch(brandConfigProvider.select((b) => b.appName));
    final listenPort = ref.watch(
      settingsControllerProvider.select((s) => s.state.connection.listenPort),
    );
    final lanIpAsync = ref.watch(lanIpProvider);
    final lanIp = lanIpAsync.asData?.value ?? '127.0.0.1';
    final isIpLoading = lanIpAsync.isLoading;
    final t = context.t;

    return LayoutBuilder(
      builder: (context, constraints) {
        final isDesktopSplit = constraints.maxWidth >= kLanShareSplitBreakpoint;
        final isCompactSplit = constraints.maxWidth < 760;
        final showDesktopBg = NanoDesktopBackgroundScope.isActiveOf(context);

        return Scaffold(
          backgroundColor: showDesktopBg ? Colors.transparent : colors.bg,
          extendBodyBehindAppBar: !isDesktopSplit,
          appBar: isDesktopSplit
              ? null
              : AppBar(
                  backgroundColor: Colors.transparent,
                  elevation: 0,
                  scrolledUnderElevation: 0,
                  leading: Navigator.canPop(context)
                      ? IconButton(
                          icon: Icon(
                            Icons.arrow_back_ios_new_rounded,
                            color: colors.ink,
                          ),
                          onPressed: () => Navigator.of(context).pop(),
                        )
                      : null,
                ),
          body: Stack(
            children: [
              // 1. 背景光晕层 (RepaintBoundary 隔绝重绘，零性能损耗)
              Positioned.fill(
                child: RepaintBoundary(
                  child: CustomPaint(
                    painter: _LanShareBackgroundPainter(
                      glow1: colors.glow1,
                      glow2: colors.glow2,
                      soft: showDesktopBg
                          ? colors.soft.withValues(alpha: 0.35)
                          : colors.soft,
                      bg: showDesktopBg ? Colors.transparent : colors.bg,
                    ),
                  ),
                ),
              ),

              // 2. 主体内容（PC 宽屏走横向双栏，窄屏保持单列竖排）
              SafeArea(
                child: isDesktopSplit
                    ? _buildDesktopLayout(
                        context: context,
                        colors: colors,
                        t: t,
                        appName: appName,
                        listenPort: listenPort,
                        lanIp: lanIp,
                        isIpLoading: isIpLoading,
                        isCompactSplit: isCompactSplit,
                      )
                    : _buildMobileLayout(
                        colors: colors,
                        t: t,
                        appName: appName,
                        listenPort: listenPort,
                        lanIp: lanIp,
                        isIpLoading: isIpLoading,
                      ),
              ),

              // 3. 浮动 Toast 气泡 (局部刷新，不触发上层页面重新 build)
              _FloatingToast(
                toastNotifier: _toastNotifier,
                colors: colors,
              ),
            ],
          ),
        );
      },
    );
  }

  List<_FeatureSpec> _featureSpecs(LanShareColors colors, Translations t) {
    final lan = t.settings.connection.lanShare;
    return [
      _FeatureSpec(
        iconBg: colors.soft,
        iconColor: colors.brand,
        icon: Icons.devices_rounded,
        title: lan.featMultiDeviceTitle,
        subtitle: lan.featMultiDeviceDesc,
      ),
      _FeatureSpec(
        iconBg: colors.indigoT,
        iconColor: colors.indigo,
        icon: Icons.public_rounded,
        title: lan.featNoTunTitle,
        subtitle: lan.featNoTunDesc,
      ),
      _FeatureSpec(
        iconBg: colors.violetT,
        iconColor: colors.brand,
        icon: Icons.check_rounded,
        title: lan.featCompatibleTitle,
        subtitle: lan.featCompatibleDesc,
      ),
    ];
  }

  Widget _buildMobileLayout({
    required LanShareColors colors,
    required Translations t,
    required String appName,
    required int listenPort,
    required String lanIp,
    required bool isIpLoading,
  }) {
    final features = _featureSpecs(colors, t);

    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 56),
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: _StatusPulseBadge(
                colors: colors,
                label: t.settings.connection.lanShare.defaultEnabled,
              ),
            ),
            const SizedBox(height: 16),

            _PageTitleText(
              colors: colors,
              title: t.settings.connection.lanShare.title,
              fontSize: 28,
            ),
            const SizedBox(height: 12),

            Text(
              t.settings.connection.lanShare.lead(appName: appName),
              style: TextStyle(
                fontSize: 15,
                height: 1.65,
                color: colors.sub,
              ),
            ),
            const SizedBox(height: 22),

            for (int i = 0; i < features.length; i++) ...[
              if (i > 0) const SizedBox(height: 12),
              _FeatureItem(
                colors: colors,
                spec: features[i],
              ),
            ],
            const SizedBox(height: 26),

            _ConnectionPanel(
              colors: colors,
              listenPort: listenPort,
              lanIp: lanIp,
              isIpLoading: isIpLoading,
              protocolNotifier: _protocolNotifier,
              onCopyDone: _showToast,
            ),
            const SizedBox(height: 32),

            _SectionHeader(
              colors: colors,
              title: t.settings.connection.lanShare.applicableApps,
              subtitle: t.settings.connection.lanShare.applicableAppsSubtitle,
            ),
            const SizedBox(height: 14),
            _AppChips(colors: colors),
            const SizedBox(height: 32),

            _SectionHeader(
              colors: colors,
              title: t.settings.connection.lanShare.usageTitle,
              subtitle: t.settings.connection.lanShare.usageSubtitle,
            ),
            const SizedBox(height: 14),
            _UsageSteps(
              colors: colors,
              lanIp: lanIp,
              isIpLoading: isIpLoading,
              listenPort: listenPort,
              appName: appName,
            ),
            const SizedBox(height: 16),

            _NoteBanner(
              colors: colors,
              text: t.settings.connection.lanShare.note,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDesktopLayout({
    required BuildContext context,
    required LanShareColors colors,
    required Translations t,
    required String appName,
    required int listenPort,
    required String lanIp,
    required bool isIpLoading,
    required bool isCompactSplit,
  }) {
    final features = _featureSpecs(colors, t);
    final canPop = Navigator.canPop(context);
    final horizontalPad = isCompactSplit ? 18.0 : 28.0;
    final colGap = isCompactSplit ? 16.0 : 24.0;
    final featureGap = isCompactSplit ? 10.0 : 14.0;

    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1000),
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            horizontalPad,
            isCompactSplit ? 14 : 20,
            horizontalPad,
            32,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // 顶部紧凑 Hero 区（返回按钮内联至标题行，提升默认 PC 窗口首屏利用率）
              Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 12,
                runSpacing: 8,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (canPop) ...[
                        _DesktopBackButton(
                          colors: colors,
                          onTap: () => Navigator.of(context).pop(),
                        ),
                        const SizedBox(width: 10),
                      ],
                      Flexible(
                        child: _PageTitleText(
                          colors: colors,
                          title: t.settings.connection.lanShare.title,
                          fontSize: isCompactSplit ? 23 : 25,
                        ),
                      ),
                    ],
                  ),
                  _StatusPulseBadge(
                    colors: colors,
                    label: t.settings.connection.lanShare.defaultEnabled,
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                t.settings.connection.lanShare.lead(appName: appName),
                style: TextStyle(
                  fontSize: isCompactSplit ? 13.5 : 14.5,
                  height: 1.55,
                  color: colors.sub,
                ),
              ),
              SizedBox(height: isCompactSplit ? 14 : 18),

              // 三大特性横向卡片条
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (int i = 0; i < features.length; i++) ...[
                      if (i > 0) SizedBox(width: featureGap),
                      Expanded(
                        child: _FeatureCard(
                          colors: colors,
                          spec: features[i],
                          compact: isCompactSplit,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              SizedBox(height: isCompactSplit ? 16 : 20),

              // 下方左右双栏：左连接面板 + 适用客户端，右使用步骤 + 注意事项
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    flex: 11,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _ConnectionPanel(
                          colors: colors,
                          listenPort: listenPort,
                          lanIp: lanIp,
                          isIpLoading: isIpLoading,
                          protocolNotifier: _protocolNotifier,
                          onCopyDone: _showToast,
                          compact: isCompactSplit,
                        ),
                        SizedBox(height: isCompactSplit ? 14 : 18),
                        Container(
                          padding: EdgeInsets.all(isCompactSplit ? 14 : 18),
                          decoration: BoxDecoration(
                            color: colors.surface,
                            borderRadius: BorderRadius.circular(22),
                            border: Border.all(color: colors.line),
                            boxShadow: colors.cardShadow,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _SectionHeader(
                                colors: colors,
                                title: t.settings.connection.lanShare.applicableApps,
                                subtitle: t.settings.connection.lanShare
                                    .applicableAppsSubtitle,
                                compact: true,
                              ),
                              const SizedBox(height: 12),
                              _AppChips(
                                colors: colors,
                                compact: isCompactSplit,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(width: colGap),
                  Expanded(
                    flex: 10,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _SectionHeader(
                          colors: colors,
                          title: t.settings.connection.lanShare.usageTitle,
                          subtitle: t.settings.connection.lanShare.usageSubtitle,
                          compact: isCompactSplit,
                        ),
                        const SizedBox(height: 12),
                        _UsageSteps(
                          colors: colors,
                          lanIp: lanIp,
                          isIpLoading: isIpLoading,
                          listenPort: listenPort,
                          appName: appName,
                          compact: isCompactSplit,
                        ),
                        SizedBox(height: isCompactSplit ? 12 : 14),
                        _NoteBanner(
                          colors: colors,
                          text: t.settings.connection.lanShare.note,
                          compact: isCompactSplit,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FeatureSpec {
  final Color iconBg;
  final Color iconColor;
  final IconData icon;
  final String title;
  final String subtitle;

  const _FeatureSpec({
    required this.iconBg,
    required this.iconColor,
    required this.icon,
    required this.title,
    required this.subtitle,
  });
}

class _TapTarget extends StatelessWidget {
  final VoidCallback onTap;
  final Widget child;

  const _TapTarget({
    required this.onTap,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: child,
      ),
    );
  }
}

class _DesktopBackButton extends StatelessWidget {
  final LanShareColors colors;
  final VoidCallback onTap;

  const _DesktopBackButton({
    required this.colors,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return _TapTarget(
      onTap: onTap,
      child: Container(
        width: 34,
        height: 34,
        decoration: BoxDecoration(
          color: colors.surface,
          shape: BoxShape.circle,
          border: Border.all(color: colors.line),
          boxShadow: colors.badgeShadow,
        ),
        alignment: Alignment.center,
        child: Icon(
          Icons.arrow_back_ios_new_rounded,
          color: colors.ink,
          size: 15,
        ),
      ),
    );
  }
}

class _StatusPulseBadge extends StatelessWidget {
  final LanShareColors colors;
  final String label;

  const _StatusPulseBadge({
    required this.colors,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(5, 5, 13, 5),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: colors.line),
        boxShadow: colors.badgeShadow,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _StatusPulseDot(color: colors.brand),
          const SizedBox(width: 3),
          Text(
            label,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: colors.brand,
            ),
          ),
        ],
      ),
    );
  }
}

class _PageTitleText extends StatelessWidget {
  final LanShareColors colors;
  final String title;
  final double fontSize;

  const _PageTitleText({
    required this.colors,
    required this.title,
    required this.fontSize,
  });

  @override
  Widget build(BuildContext context) {
    return Text(
      title,
      style: TextStyle(
        fontSize: fontSize,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.3,
        height: 1.25,
        color: colors.ink,
      ),
    );
  }
}

class _NoteBanner extends StatelessWidget {
  final LanShareColors colors;
  final String text;
  final bool compact;

  const _NoteBanner({
    required this.colors,
    required this.text,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.all(compact ? 12 : 14),
      decoration: BoxDecoration(
        color: colors.soft,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 22,
            height: 22,
            margin: const EdgeInsets.only(top: 1),
            decoration: BoxDecoration(
              color: colors.brand,
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: const Text(
              '!',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w700,
                fontSize: 13,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                fontSize: compact ? 12.5 : 13.5,
                height: 1.5,
                color: colors.sub,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 状态徽标脉冲圆点（双波段扩散波纹 + 呼吸光晕 + 立体高光核心，独立 RepaintBoundary 隔离重绘）
class _StatusPulseDot extends StatefulWidget {
  final Color color;

  const _StatusPulseDot({required this.color});

  @override
  State<_StatusPulseDot> createState() => _StatusPulseDotState();
}

class _StatusPulseDotState extends State<_StatusPulseDot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  bool _disableAnimations = false;
  _StatusPulseDotPainter? _painter;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    );
  }

  void _rebuildPainter() {
    _painter = _StatusPulseDotPainter(
      animation: _controller,
      color: widget.color,
      animate: !_disableAnimations,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final disableAnimations =
        isDark || MediaQuery.disableAnimationsOf(context);
    if (disableAnimations) {
      if (_controller.isAnimating) {
        _controller.stop();
      }
    } else if (!_controller.isAnimating) {
      _controller.repeat();
    }
    if (_painter == null || _disableAnimations != disableAnimations) {
      _disableAnimations = disableAnimations;
      _rebuildPainter();
    }
  }

  @override
  void didUpdateWidget(covariant _StatusPulseDot oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.color != widget.color) {
      _rebuildPainter();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: CustomPaint(
        size: const Size(18, 18),
        painter: _painter,
      ),
    );
  }
}

class _StatusPulseDotPainter extends CustomPainter {
  final Animation<double> animation;
  final Color color;
  final bool animate;

  _StatusPulseDotPainter({
    required this.animation,
    required this.color,
    required this.animate,
  }) : super(repaint: animate ? animation : null) {
    final highlightColor = Color.lerp(color, Colors.white, 0.42)!;
    final unitRect = Rect.fromCircle(center: Offset.zero, radius: 1.0);

    _washPaint.shader = RadialGradient(
      colors: [
        color.withValues(alpha: 0.28),
        color.withValues(alpha: 0.10),
        color.withValues(alpha: 0.0),
      ],
      stops: _waveStops,
    ).createShader(unitRect);

    _haloPaint.shader = RadialGradient(
      colors: [
        color,
        color.withValues(alpha: 0.45),
        color.withValues(alpha: 0.0),
      ],
      stops: _haloStops,
    ).createShader(unitRect);

    _corePaint.shader = RadialGradient(
      center: const Alignment(-0.35, -0.35),
      radius: 0.9,
      colors: [highlightColor, color],
      stops: _coreStops,
    ).createShader(
      Rect.fromCircle(center: Offset.zero, radius: _baseCoreRadius),
    );
  }

  static const double _baseCoreRadius = 3.8;
  static const List<double> _waveStops = [0.0, 0.65, 1.0];
  static const List<double> _haloStops = [0.0, 0.55, 1.0];
  static const List<double> _coreStops = [0.0, 1.0];

  final Paint _washPaint = Paint();
  final Paint _ringPaint = Paint()..style = PaintingStyle.stroke;
  final Paint _haloPaint = Paint();
  final Paint _corePaint = Paint();
  static final Paint _specularPaint = Paint()
    ..color = const Color(0xB8FFFFFF);

  void _paintWave(Canvas canvas, Offset center, double progress) {
    final curved = Curves.easeOutCubic.transform(progress);
    final radius = _baseCoreRadius + curved * 5.2; // 3.8 -> 9.0 (严格落在 18x18 内)
    final waveAlpha = (1.0 - curved) * 0.58;
    if (waveAlpha <= 0.01) return;

    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.scale(radius);
    _washPaint.color = Color.fromRGBO(255, 255, 255, waveAlpha);
    canvas.drawCircle(Offset.zero, 1.0, _washPaint);
    canvas.restore();

    _ringPaint
      ..color = color.withValues(alpha: waveAlpha)
      ..strokeWidth = 1.2 * (1.0 - curved * 0.5);
    canvas.drawCircle(center, radius, _ringPaint);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width * 0.5, size.height * 0.5);
    final t = animate ? animation.value : 0.0;
    final breath = animate ? 0.5 + 0.5 * math.sin(t * math.pi * 2) : 0.5;

    // 1. 双波段错相外放波纹
    if (animate) {
      _paintWave(canvas, center, t);
      _paintWave(canvas, center, (t + 0.5) % 1.0);
    }

    // 2. 呼吸柔光光晕（关闭动效/深色模式下取消）
    if (animate) {
      final haloRadius = 6.5 + 1.8 * breath;
      final haloAlpha = 0.22 + 0.14 * breath;
      canvas.save();
      canvas.translate(center.dx, center.dy);
      canvas.scale(haloRadius);
      _haloPaint.color = Color.fromRGBO(255, 255, 255, haloAlpha);
      canvas.drawCircle(Offset.zero, 1.0, _haloPaint);
      canvas.restore();
    }

    // 3. 立体渐变核心圆点与左上角微高光点
    final coreScale = animate ? 1.0 + 0.09 * breath : 1.0;
    canvas.save();
    canvas.translate(center.dx, center.dy);
    if (coreScale != 1.0) {
      canvas.scale(coreScale);
    }
    canvas.drawCircle(Offset.zero, _baseCoreRadius, _corePaint);
    canvas.drawCircle(const Offset(-1.1, -1.1), 0.95, _specularPaint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _StatusPulseDotPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.animate != animate;
}

class _FeatureItem extends StatelessWidget {
  final LanShareColors colors;
  final _FeatureSpec spec;
  final bool compact;

  const _FeatureItem({
    required this.colors,
    required this.spec,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    final iconSize = compact ? 30.0 : 36.0;
    return Row(
      crossAxisAlignment:
          compact ? CrossAxisAlignment.start : CrossAxisAlignment.center,
      children: [
        Container(
          width: iconSize,
          height: iconSize,
          decoration: BoxDecoration(
            color: spec.iconBg,
            borderRadius: BorderRadius.circular(compact ? 10 : 12),
          ),
          alignment: Alignment.center,
          child: Icon(spec.icon, color: spec.iconColor, size: compact ? 16 : 18),
        ),
        SizedBox(width: compact ? 9 : 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                spec.title,
                style: TextStyle(
                  fontSize: compact ? 13 : 14.5,
                  fontWeight: FontWeight.w700,
                  height: 1.3,
                  color: colors.ink,
                ),
              ),
              const SizedBox(height: 1),
              Text(
                spec.subtitle,
                style: TextStyle(
                  fontSize: compact ? 11.5 : 13,
                  height: 1.35,
                  color: colors.sub,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _FeatureCard extends StatelessWidget {
  final LanShareColors colors;
  final _FeatureSpec spec;
  final bool compact;

  const _FeatureCard({
    required this.colors,
    required this.spec,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.all(compact ? 10 : 14),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(compact ? 16 : 18),
        border: Border.all(color: colors.line),
        boxShadow: colors.cardShadow,
      ),
      child: _FeatureItem(
        colors: colors,
        spec: spec,
        compact: true,
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final LanShareColors colors;
  final String title;
  final String subtitle;
  final bool compact;

  const _SectionHeader({
    required this.colors,
    required this.title,
    required this.subtitle,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 4,
              height: compact ? 14 : 16,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(2),
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [colors.brand, colors.indigo],
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                title,
                style: TextStyle(
                  fontSize: compact ? 16 : 18,
                  fontWeight: FontWeight.w700,
                  color: colors.ink,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 3),
        Text(
          subtitle,
          style: TextStyle(
            fontSize: compact ? 12.5 : 13.5,
            color: colors.sub,
          ),
        ),
      ],
    );
  }
}

/// 连接信息面板（协议切换仅在面板内部刷新，不触发整个 ListView 重构，同时跨断点切换时保持已选协议）
class _ConnectionPanel extends ConsumerWidget {
  final LanShareColors colors;
  final int listenPort;
  final String lanIp;
  final bool isIpLoading;
  final ValueNotifier<String> protocolNotifier;
  final void Function(String message) onCopyDone;
  final bool compact;

  const _ConnectionPanel({
    required this.colors,
    required this.listenPort,
    required this.lanIp,
    required this.isIpLoading,
    required this.protocolNotifier,
    required this.onCopyDone,
    this.compact = false,
  });

  void _handleRefresh(BuildContext context, WidgetRef ref) {
    ref.read(selectedLanIpProvider.notifier).select(null);
    ref.invalidate(lanStateProvider);
    ref.invalidate(lanCandidatesProvider);
    ref.invalidate(lanIpProvider);
    onCopyDone(context.t.settings.connection.lanShare.ipRefreshed);
  }

  String _getInterfaceLabel(LanInterfaceType type, Translations t) {
    switch (type) {
      case LanInterfaceType.wifi:
        return t.settings.connection.lanShare.interfaceWifi;
      case LanInterfaceType.ethernet:
        return t.settings.connection.lanShare.interfaceEthernet;
      case LanInterfaceType.hotspot:
        return t.settings.connection.lanShare.interfaceHotspot;
      case LanInterfaceType.other:
        return t.settings.connection.lanShare.interfaceOther;
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.t;
    final candidates =
        ref.watch(lanCandidatesProvider).asData?.value ?? const [];

    Widget? lanBottomWidget;
    if (candidates.length > 1) {
      lanBottomWidget = Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final cand in candidates)
              _TapTarget(
                onTap: () {
                  ref.read(selectedLanIpProvider.notifier).select(cand.ip);
                },
                child: AnimatedContainer(
                    duration: const Duration(milliseconds: 160),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: cand.ip == lanIp
                          ? colors.brand.withValues(alpha: 0.12)
                          : colors.soft,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: cand.ip == lanIp ? colors.brand : colors.line,
                        width: cand.ip == lanIp ? 1.2 : 1.0,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          cand.type == LanInterfaceType.wifi
                              ? Icons.wifi_rounded
                              : cand.type == LanInterfaceType.hotspot
                                  ? Icons.wifi_tethering_rounded
                                  : cand.type == LanInterfaceType.ethernet
                                      ? Icons.settings_ethernet_rounded
                                      : Icons.lan_rounded,
                          size: 13,
                          color: cand.ip == lanIp ? colors.brand : colors.sub,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          '${_getInterfaceLabel(cand.type, t)} (${cand.interfaceName})',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: cand.ip == lanIp
                                ? FontWeight.w700
                                : FontWeight.w500,
                            color: cand.ip == lanIp ? colors.brand : colors.sub,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
          ],
        ),
      );
    }

    return Container(
      padding: compact
          ? const EdgeInsets.fromLTRB(14, 16, 14, 12)
          : const EdgeInsets.fromLTRB(16, 20, 16, 12),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: colors.line),
        boxShadow: colors.cardShadow,
      ),
      child: ValueListenableBuilder<String>(
        valueListenable: protocolNotifier,
        builder: (context, protocol, _) {
          final localUrl = '$protocol://127.0.0.1:$listenPort';
          final lanUrl = '$protocol://$lanIp:$listenPort';

          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          t.settings.connection.lanShare.connInfoTitle,
                          style: TextStyle(
                            fontSize: compact ? 16.5 : 18,
                            fontWeight: FontWeight.w700,
                            color: colors.ink,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          t.settings.connection.lanShare.connInfoSubtitle,
                          style: TextStyle(
                            fontSize: compact ? 11.5 : 12.5,
                            color: colors.sub,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.all(3),
                    decoration: BoxDecoration(
                      color: colors.surface,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: colors.line),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _buildSegmentButton(
                          label: 'HTTP',
                          isSelected: protocol == 'http',
                          onTap: () => protocolNotifier.value = 'http',
                        ),
                        _buildSegmentButton(
                          label: 'SOCKS5',
                          isSelected: protocol == 'socks5',
                          onTap: () => protocolNotifier.value = 'socks5',
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              SizedBox(height: compact ? 12 : 14),

              // 本机使用
              _AddressRow(
                colors: colors,
                icon: Icons.computer_rounded,
                iconGradientColors: [colors.brand, colors.brand2],
                tag: t.settings.connection.lanShare.localUse,
                protocol: protocol,
                host: '127.0.0.1',
                port: listenPort,
                fullUrl: localUrl,
                onCopyDone: onCopyDone,
                compact: compact,
              ),
              const SizedBox(height: 10),

              // 局域网其他设备使用
              _AddressRow(
                colors: colors,
                icon: Icons.wifi_rounded,
                iconGradientColors: [colors.indigo, colors.brand2],
                tag: t.settings.connection.lanShare.lanUse,
                protocol: protocol,
                host: isIpLoading
                    ? t.settings.connection.lanShare.fetchingIp
                    : lanIp,
                port: listenPort,
                fullUrl: lanUrl,
                isHostLoading: isIpLoading,
                onCopyDone: onCopyDone,
                onRefresh: () => _handleRefresh(context, ref),
                bottomWidget: lanBottomWidget,
                compact: compact,
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildSegmentButton({
    required String label,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return _TapTarget(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: EdgeInsets.symmetric(
          horizontal: compact ? 10 : 14,
          vertical: compact ? 5 : 6,
        ),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(999),
          gradient: isSelected
              ? LinearGradient(
                  colors: [colors.brand, colors.brand2],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                )
              : null,
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: colors.brand.withValues(alpha: 0.3),
                    blurRadius: 10,
                    offset: const Offset(0, 3),
                  ),
                ]
              : null,
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: compact ? 12 : 13,
            fontWeight: FontWeight.w600,
            color: isSelected ? Colors.white : colors.sub,
          ),
        ),
      ),
    );
  }
}

class _AppChips extends StatelessWidget {
  final LanShareColors colors;
  final bool compact;

  const _AppChips({
    required this.colors,
    this.compact = false,
  });

  static const _apps = [
    (
      name: 'Telegram',
      initial: 'T',
      gradient: [Color(0xFF86A2FF), Color(0xFF4F6DF5)],
      tint: Color(0xFF4F6DF5),
    ),
    (
      name: 'Codex',
      initial: 'C',
      gradient: [Color(0xFFA384FF), Color(0xFF6D4FF0)],
      tint: Color(0xFF6D4FF0),
    ),
    (
      name: 'ChatGPT',
      initial: 'G',
      gradient: [Color(0xFF7A64F2), Color(0xFF3F2FB8)],
      tint: Color(0xFF4A38C4),
    ),
    (
      name: 'Antigravity',
      initial: 'A',
      gradient: [Color(0xFF2DD4BF), Color(0xFF0D9488)],
      tint: Color(0xFF0D9488),
    ),
    (
      name: 'Claude Code',
      initial: 'C',
      gradient: [Color(0xFFF39878), Color(0xFFD9643B)],
      tint: Color(0xFFD9643B),
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final chipPadding = compact
        ? const EdgeInsets.fromLTRB(7, 6, 11, 6)
        : const EdgeInsets.fromLTRB(8, 8, 14, 8);
    final badgeSize = compact ? 24.0 : 28.0;
    final fontSize = compact ? 12.5 : 14.0;

    return Wrap(
      spacing: compact ? 8 : 10,
      runSpacing: compact ? 8 : 10,
      children: [
        for (final app in _apps)
          Container(
            padding: chipPadding,
            decoration: BoxDecoration(
              color: Color.alphaBlend(
                app.tint.withValues(alpha: 0.07),
                colors.surface,
              ),
              borderRadius: BorderRadius.circular(compact ? 12 : 14),
              border: Border.all(
                color: Color.alphaBlend(
                  app.tint.withValues(alpha: 0.24),
                  colors.line,
                ),
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: badgeSize,
                  height: badgeSize,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: app.gradient,
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(compact ? 7 : 9),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    app.initial,
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: compact ? 11.5 : 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                SizedBox(width: compact ? 7 : 9),
                Flexible(
                  child: Text(
                    app.name,
                    style: TextStyle(
                      fontSize: fontSize,
                      fontWeight: FontWeight.w600,
                      color: colors.ink,
                    ),
                  ),
                ),
              ],
            ),
          ),
        Container(
          padding: compact
              ? const EdgeInsets.fromLTRB(8, 6, 11, 6)
              : const EdgeInsets.fromLTRB(10, 8, 14, 8),
          decoration: BoxDecoration(
            color: colors.soft,
            borderRadius: BorderRadius.circular(compact ? 12 : 14),
            border: Border.all(
              color: colors.brand.withValues(alpha: 0.4),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.add_rounded, color: colors.brand, size: compact ? 17 : 20),
              SizedBox(width: compact ? 4 : 6),
              Flexible(
                child: Text(
                  context.t.settings.connection.lanShare.moreApps,
                  style: TextStyle(
                    fontSize: fontSize,
                    fontWeight: FontWeight.w600,
                    color: colors.brand,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _UsageSteps extends StatelessWidget {
  final LanShareColors colors;
  final String lanIp;
  final bool isIpLoading;
  final int listenPort;
  final String appName;
  final bool compact;

  const _UsageSteps({
    required this.colors,
    required this.lanIp,
    required this.isIpLoading,
    required this.listenPort,
    required this.appName,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final stepGap = compact ? 10.0 : 12.0;

    return Column(
      children: [
        // 步骤 1
        _StepCard(
          colors: colors,
          number: '1',
          numberGradient: const [Color(0xFFB6A2FF), Color(0xFF8F73F8)],
          title: t.settings.connection.lanShare.step1Title,
          desc: t.settings.connection.lanShare.step1Desc,
          compact: compact,
        ),
        SizedBox(height: stepGap),

        // 步骤 2 (带动态参数标签)
        _StepCard(
          colors: colors,
          number: '2',
          numberGradient: const [Color(0xFF8A6CF7), Color(0xFF5A3FD6)],
          title: t.settings.connection.lanShare.step2Title,
          desc: t.settings.connection.lanShare.step2Desc,
          compact: compact,
          extra: Padding(
            padding: EdgeInsets.only(top: compact ? 8 : 10),
            child: Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                _ParamTag(
                  colors: colors,
                  label: t.settings.connection.lanShare.egType,
                  value: 'HTTP / SOCKS5',
                ),
                _ParamTag(
                  colors: colors,
                  label: t.settings.connection.lanShare.egLocal,
                  value: '127.0.0.1',
                ),
                _ParamTag(
                  colors: colors,
                  label: t.settings.connection.lanShare.interfaceOther,
                  value: isIpLoading ? '...' : lanIp,
                ),
                _ParamTag(
                  colors: colors,
                  label: t.settings.connection.lanShare.egPort,
                  value: listenPort.toString(),
                ),
              ],
            ),
          ),
        ),
        SizedBox(height: stepGap),

        // 步骤 3
        _StepCard(
          colors: colors,
          number: '3',
          numberGradient: const [Color(0xFF5A45D6), Color(0xFF33237F)],
          title: t.settings.connection.lanShare.step3Title,
          desc: t.settings.connection.lanShare.step3Desc(appName: appName),
          compact: compact,
        ),
      ],
    );
  }
}

class _StepCard extends StatelessWidget {
  final LanShareColors colors;
  final String number;
  final List<Color> numberGradient;
  final String title;
  final String desc;
  final Widget? extra;
  final bool compact;

  const _StepCard({
    required this.colors,
    required this.number,
    required this.numberGradient,
    required this.title,
    required this.desc,
    this.extra,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(compact ? 18 : 20),
        border: Border.all(color: colors.line),
        boxShadow: colors.cardShadow,
      ),
      clipBehavior: Clip.antiAlias,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              width: compact ? 46 : 56,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: numberGradient,
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
              ),
              alignment: Alignment.center,
              child: Text(
                number,
                style: TextStyle(
                  color: Colors.white,
                  fontSize: compact ? 22 : 26,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            Expanded(
              child: Padding(
                padding: EdgeInsets.all(compact ? 13 : 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: compact ? 14.5 : 15.5,
                        fontWeight: FontWeight.w700,
                        color: colors.ink,
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      desc,
                      style: TextStyle(
                        fontSize: compact ? 12.5 : 13.5,
                        color: colors.sub,
                        height: 1.5,
                      ),
                    ),
                    ?extra,
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ParamTag extends StatelessWidget {
  final LanShareColors colors;
  final String label;
  final String value;

  const _ParamTag({
    required this.colors,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(
        color: colors.soft,
        borderRadius: BorderRadius.circular(10),
      ),
      child: RichText(
        text: TextSpan(
          style: TextStyle(fontSize: 12.5, color: colors.sub),
          children: [
            TextSpan(text: label),
            const TextSpan(text: ' '),
            TextSpan(
              text: value,
              style: TextStyle(
                fontWeight: FontWeight.w600,
                color: colors.brand,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 独立的单条地址行与复制组件（细粒度局部状态，避免父组件不必要刷新）
class _AddressRow extends StatefulWidget {
  final LanShareColors colors;
  final IconData icon;
  final List<Color> iconGradientColors;
  final String tag;
  final String protocol;
  final String host;
  final int port;
  final String fullUrl;
  final bool isHostLoading;
  final void Function(String message) onCopyDone;
  final VoidCallback? onRefresh;
  final Widget? bottomWidget;
  final bool compact;

  const _AddressRow({
    required this.colors,
    required this.icon,
    required this.iconGradientColors,
    required this.tag,
    required this.protocol,
    required this.host,
    required this.port,
    required this.fullUrl,
    this.isHostLoading = false,
    required this.onCopyDone,
    this.onRefresh,
    this.bottomWidget,
    this.compact = false,
  });

  @override
  State<_AddressRow> createState() => _AddressRowState();
}

class _AddressRowState extends State<_AddressRow> {
  bool _isCopied = false;
  Timer? _copiedTimer;

  void _handleCopy() async {
    if (widget.isHostLoading) {
      widget.onCopyDone(context.t.settings.connection.lanShare.fetchingIp);
      return;
    }
    try {
      await Clipboard.setData(ClipboardData(text: widget.fullUrl));
      try {
        await HapticFeedback.lightImpact();
      } catch (_) {}
      if (!mounted) return;
      setState(() {
        _isCopied = true;
      });
      widget.onCopyDone(context.t.settings.connection.lanShare.copiedToast);
      _copiedTimer?.cancel();
      _copiedTimer = Timer(const Duration(milliseconds: 1600), () {
        if (mounted) {
          setState(() {
            _isCopied = false;
          });
        }
      });
    } catch (_) {
      if (mounted) {
        widget.onCopyDone(context.t.settings.connection.lanShare.copyFailed);
      }
    }
  }

  @override
  void dispose() {
    _copiedTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = widget.colors;
    final t = context.t;

    final compact = widget.compact;

    return Container(
      padding: EdgeInsets.all(compact ? 10 : 12),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: colors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: compact ? 26 : 28,
                height: compact ? 26 : 28,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: widget.iconGradientColors,
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(compact ? 8 : 9),
                ),
                alignment: Alignment.center,
                child: Icon(
                  widget.icon,
                  color: Colors.white,
                  size: compact ? 14.5 : 16,
                ),
              ),
              SizedBox(width: compact ? 8 : 9),
              Expanded(
                child: Text(
                  widget.tag,
                  style: TextStyle(
                    fontSize: compact ? 12.5 : 13.5,
                    fontWeight: FontWeight.w600,
                    color: colors.ink,
                  ),
                ),
              ),
              if (widget.onRefresh != null) ...[
                _TapTarget(
                  onTap: widget.onRefresh!,
                  child: Container(
                    width: compact ? 30 : 32,
                    height: compact ? 30 : 32,
                    decoration: BoxDecoration(
                      color: colors.soft,
                      shape: BoxShape.circle,
                    ),
                    alignment: Alignment.center,
                    child: Icon(
                      Icons.refresh_rounded,
                      size: compact ? 15 : 16,
                      color: colors.sub,
                    ),
                  ),
                ),
                SizedBox(width: compact ? 6 : 8),
              ],
              _TapTarget(
                onTap: _handleCopy,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  constraints: BoxConstraints(
                    minWidth: compact ? 60 : 72,
                    minHeight: compact ? 30 : 34,
                  ),
                  padding: EdgeInsets.symmetric(
                    horizontal: compact ? 11 : 15,
                    vertical: compact ? 6 : 7,
                  ),
                  decoration: BoxDecoration(
                    color: _isCopied ? colors.brand : colors.soft,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    _isCopied
                        ? t.settings.connection.lanShare.copied
                        : t.settings.connection.lanShare.copy,
                    style: TextStyle(
                      fontSize: compact ? 12 : 13,
                      fontWeight: FontWeight.w700,
                      color: _isCopied ? Colors.white : colors.brand,
                    ),
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: compact ? 8 : 10),

          // 代理地址卡片
          Container(
            padding: EdgeInsets.symmetric(
              horizontal: compact ? 10 : 12,
              vertical: compact ? 9 : 11,
            ),
            decoration: BoxDecoration(
              color: colors.soft,
              borderRadius: BorderRadius.circular(12),
              border: Border(
                left: BorderSide(color: colors.brand2, width: 3),
              ),
            ),
            child: SelectableText(
              '${widget.protocol}://${widget.host}:${widget.port}',
              style: TextStyle(
                fontFamily: 'JetBrains Mono',
                fontFamilyFallback: const [
                  'SFMono-Regular',
                  'Menlo',
                  'monospace',
                ],
                fontSize: compact ? 13.5 : 14.5,
                height: 1.5,
                letterSpacing: -0.2,
                color: colors.addressText,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          if (widget.bottomWidget != null) widget.bottomWidget!,
        ],
      ),
    );
  }
}

/// 底部悬浮 Toast 气泡（局部监听，避免触发上层重构）
class _FloatingToast extends StatelessWidget {
  final ValueNotifier<String?> toastNotifier;
  final LanShareColors colors;

  const _FloatingToast({
    required this.toastNotifier,
    required this.colors,
  });

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<String?>(
      valueListenable: toastNotifier,
      builder: (context, message, _) {
        final isVisible = message != null;
        return AnimatedPositioned(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOutCubic,
          left: 20,
          right: 20,
          bottom: isVisible ? 36 : 16,
          child: IgnorePointer(
            ignoring: true,
            child: AnimatedOpacity(
              duration: const Duration(milliseconds: 200),
              opacity: isVisible ? 1.0 : 0.0,
              child: Center(
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                  decoration: BoxDecoration(
                    color: colors.ink,
                    borderRadius: BorderRadius.circular(999),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x33000000),
                        blurRadius: 16,
                        offset: Offset(0, 6),
                      ),
                    ],
                  ),
                  child: Text(
                    message ?? '',
                    style: TextStyle(
                      color: colors.bg,
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// 绘制顶部径向光晕与背景渐变的 CustomPainter
///
/// 严格 1:1 对齐 HTML 浏览器渲染标准：
///   background: radial-gradient(420px 260px at 90% 0, glow1, transparent 70%),
///               radial-gradient(380px 240px at 0 120px, glow2, transparent 70%),
///               linear-gradient(180deg, soft 0, bg 360px);
///   background-color: bg;
///
/// 关键渲染细节：
/// 1. 线性渐变：从 y=0 (soft) 平滑过渡到 y=360px (bg)，超出 360px 范围通过
///    TileMode.clamp 保持为纯净的 bg 底色，杜绝任何分界硬线。
/// 2. 椭圆光晕：通过 translate + scale 矩阵构建真正的椭圆坐标系，并在 70% 处
///    平滑淡出到透明（TileMode.clamp）。绘制覆盖整个有效衰减区域，绝不调用
///    drawOval 硬剪裁，杜绝边缘突变阴影。
class _LanShareBackgroundPainter extends CustomPainter {
  final Color glow1;
  final Color glow2;
  final Color soft;
  final Color bg;

  const _LanShareBackgroundPainter({
    required this.glow1,
    required this.glow2,
    required this.soft,
    required this.bg,
  });

  @override
  void paint(Canvas canvas, Size size) {
    // ── 1. 线性渐变（180deg, soft 0 → bg 360px，下方全屏铺展纯 bg）────────────
    final linearShader = ui.Gradient.linear(
      const Offset(0, 0),
      const Offset(0, 360),
      [soft, bg],
      const [0.0, 1.0],
      TileMode.clamp,
    );
    canvas.drawRect(
      Rect.fromLTWH(0, 0, size.width, size.height),
      Paint()..shader = linearShader,
    );

    // 绘制无硬边缘、平滑淡出至透明的椭圆光晕
    void drawEllipticalGlow({
      required Offset center,
      required double rx,
      required double ry,
      required Color color,
      double fadeFraction = 0.7,
    }) {
      if (color.a == 0) return;
      canvas.save();
      canvas.translate(center.dx, center.dy);
      canvas.scale(rx, ry);
      final paint = Paint()
        ..shader = ui.Gradient.radial(
          Offset.zero,
          fadeFraction,
          [color, color.withValues(alpha: 0)],
          const [0.0, 1.0],
          TileMode.clamp,
        );
      canvas.drawRect(
        const Rect.fromLTWH(-1.5, -1.5, 3.0, 3.0),
        paint,
      );
      canvas.restore();
    }

    // ── 2. Glow 2（左侧光晕：380px 240px at 0 120px）─────────────────────────
    drawEllipticalGlow(
      center: const Offset(0, 120),
      rx: 380,
      ry: 240,
      color: glow2,
    );

    // ── 3. Glow 1（右上角光晕：420px 260px at 90% 0）────────────────────────
    drawEllipticalGlow(
      center: Offset(size.width * 0.9, 0),
      rx: 420,
      ry: 260,
      color: glow1,
    );
  }

  @override
  bool shouldRepaint(covariant _LanShareBackgroundPainter oldDelegate) {
    return oldDelegate.glow1 != glow1 ||
        oldDelegate.glow2 != glow2 ||
        oldDelegate.soft != soft ||
        oldDelegate.bg != bg;
  }
}
