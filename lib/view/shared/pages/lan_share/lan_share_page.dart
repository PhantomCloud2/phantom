import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:phantom/gen/translations.g.dart';
import 'package:phantom/services/lan_ip_service.dart';
import 'package:phantom/state/providers.dart';
import 'package:phantom/view/shared/pages/lan_share/lan_share_colors.dart';

/// 局域网共享页面（严格对齐 局域网共享.html 视觉规范与交互）
class LanSharePage extends ConsumerStatefulWidget {
  const LanSharePage({super.key});

  @override
  ConsumerState<LanSharePage> createState() => _LanSharePageState();
}

class _LanSharePageState extends ConsumerState<LanSharePage> {
  final ValueNotifier<String?> _toastNotifier = ValueNotifier<String?>(null);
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
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = LanShareColors.of(context);
    final brand = ref.watch(brandConfigProvider);
    final appName = brand.appName;
    final listenPort = ref.watch(
      settingsControllerProvider.select((s) => s.state.connection.listenPort),
    );
    final lanIpAsync = ref.watch(lanIpProvider);
    final lanIp = lanIpAsync.asData?.value ?? '127.0.0.1';
    final isIpLoading = lanIpAsync.isLoading;
    final t = context.t;

    return Scaffold(
      backgroundColor: colors.bg,
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: Navigator.canPop(context)
            ? IconButton(
                icon: Icon(Icons.arrow_back_ios_new_rounded, color: colors.ink),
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
                  soft: colors.soft,
                  bg: colors.bg,
                ),
              ),
            ),
          ),

          // 2. 主体滚动内容
          SafeArea(
            child: Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 560),
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(18, 12, 18, 56),
                  children: [
                    // 状态徽标
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Container(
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
                              t.settings.connection.lanShare.defaultEnabled,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: colors.brand,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),

                    // 标题 (渐变文本)
                    ShaderMask(
                      blendMode: BlendMode.srcIn,
                      shaderCallback: (bounds) => LinearGradient(
                        colors: [colors.ink, colors.brand],
                        stops: const [0.4, 1.0],
                      ).createShader(bounds),
                      child: Text(
                        t.settings.connection.lanShare.title,
                        style: const TextStyle(
                          fontSize: 32,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.5,
                          height: 1.2,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),

                    // 导语
                    Text(
                      t.settings.connection.lanShare.lead(appName: appName),
                      style: TextStyle(
                        fontSize: 15,
                        height: 1.65,
                        color: colors.sub,
                      ),
                    ),
                    const SizedBox(height: 22),

                    // 三大特性亮点列表
                    _FeatureItem(
                      colors: colors,
                      iconBg: colors.soft,
                      iconColor: colors.brand,
                      icon: Icons.devices_rounded,
                      title: t.settings.connection.lanShare.featMultiDeviceTitle,
                      subtitle:
                          t.settings.connection.lanShare.featMultiDeviceDesc,
                    ),
                    const SizedBox(height: 12),
                    _FeatureItem(
                      colors: colors,
                      iconBg: colors.indigoT,
                      iconColor: colors.indigo,
                      icon: Icons.public_rounded,
                      title: t.settings.connection.lanShare.featNoTunTitle,
                      subtitle: t.settings.connection.lanShare.featNoTunDesc,
                    ),
                    const SizedBox(height: 12),
                    _FeatureItem(
                      colors: colors,
                      iconBg: colors.violetT,
                      iconColor: colors.brand,
                      icon: Icons.check_rounded,
                      title: t.settings.connection.lanShare.featCompatibleTitle,
                      subtitle:
                          t.settings.connection.lanShare.featCompatibleDesc,
                    ),
                    const SizedBox(height: 26),

                    // 连接信息面板 (局部管理 protocol 状态，切换时不重构整页)
                    _ConnectionPanel(
                      colors: colors,
                      listenPort: listenPort,
                      lanIp: lanIp,
                      isIpLoading: isIpLoading,
                      onCopyDone: _showToast,
                    ),
                    const SizedBox(height: 32),

                    // 适用的客户端
                    _SectionHeader(
                      colors: colors,
                      title: t.settings.connection.lanShare.applicableApps,
                      subtitle: t
                          .settings.connection.lanShare.applicableAppsSubtitle,
                    ),
                    const SizedBox(height: 14),
                    _AppChips(colors: colors),
                    const SizedBox(height: 32),

                    // 使用方法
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

                    // 底部注意事项
                    Container(
                      padding: const EdgeInsets.all(14),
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
                              t.settings.connection.lanShare.note,
                              style: TextStyle(
                                fontSize: 13.5,
                                height: 1.5,
                                color: colors.sub,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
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
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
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

    // 2. 呼吸柔光光晕（复用单位圆 Shader + 画布缩放，零帧内分配）
    final haloRadius = 6.5 + 1.8 * breath;
    final haloAlpha = animate ? 0.22 + 0.14 * breath : 0.25;
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.scale(haloRadius);
    _haloPaint.color = Color.fromRGBO(255, 255, 255, haloAlpha);
    canvas.drawCircle(Offset.zero, 1.0, _haloPaint);
    canvas.restore();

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
  final Color iconBg;
  final Color iconColor;
  final IconData icon;
  final String title;
  final String subtitle;

  const _FeatureItem({
    required this.colors,
    required this.iconBg,
    required this.iconColor,
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: iconBg,
            borderRadius: BorderRadius.circular(12),
          ),
          alignment: Alignment.center,
          child: Icon(icon, color: iconColor, size: 18),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w700,
                  height: 1.3,
                  color: colors.ink,
                ),
              ),
              const SizedBox(height: 1),
              Text(
                subtitle,
                style: TextStyle(
                  fontSize: 13,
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

class _SectionHeader extends StatelessWidget {
  final LanShareColors colors;
  final String title;
  final String subtitle;

  const _SectionHeader({
    required this.colors,
    required this.title,
    required this.subtitle,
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
              height: 16,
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
            Text(
              title,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: colors.ink,
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          subtitle,
          style: TextStyle(
            fontSize: 13.5,
            color: colors.sub,
          ),
        ),
      ],
    );
  }
}

/// 连接信息面板（协议切换仅在面板内部刷新，不触发整个 ListView 重构）
class _ConnectionPanel extends ConsumerStatefulWidget {
  final LanShareColors colors;
  final int listenPort;
  final String lanIp;
  final bool isIpLoading;
  final void Function(String message) onCopyDone;

  const _ConnectionPanel({
    required this.colors,
    required this.listenPort,
    required this.lanIp,
    required this.isIpLoading,
    required this.onCopyDone,
  });

  @override
  ConsumerState<_ConnectionPanel> createState() => _ConnectionPanelState();
}

class _ConnectionPanelState extends ConsumerState<_ConnectionPanel> {
  String _protocol = 'http';

  void _handleRefresh() {
    ref.read(selectedLanIpProvider.notifier).select(null);
    ref.invalidate(lanStateProvider);
    ref.invalidate(lanCandidatesProvider);
    ref.invalidate(lanIpProvider);
    widget.onCopyDone(context.t.settings.connection.lanShare.ipRefreshed);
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
  Widget build(BuildContext context) {
    final colors = widget.colors;
    final t = context.t;
    final localUrl = '$_protocol://127.0.0.1:${widget.listenPort}';
    final lanUrl = '$_protocol://${widget.lanIp}:${widget.listenPort}';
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
              GestureDetector(
                onTap: () {
                  ref.read(selectedLanIpProvider.notifier).select(cand.ip);
                },
                behavior: HitTestBehavior.opaque,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: cand.ip == widget.lanIp
                        ? colors.brand.withValues(alpha: 0.12)
                        : colors.soft,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: cand.ip == widget.lanIp
                          ? colors.brand
                          : colors.line,
                      width: cand.ip == widget.lanIp ? 1.2 : 1.0,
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
                        color: cand.ip == widget.lanIp
                            ? colors.brand
                            : colors.sub,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        '${_getInterfaceLabel(cand.type, t)} (${cand.interfaceName})',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: cand.ip == widget.lanIp
                              ? FontWeight.w700
                              : FontWeight.w500,
                          color: cand.ip == widget.lanIp
                              ? colors.brand
                              : colors.sub,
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
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 12),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: colors.line),
        boxShadow: colors.cardShadow,
      ),
      child: Column(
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
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: colors.ink,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      t.settings.connection.lanShare.connInfoSubtitle,
                      style: TextStyle(
                        fontSize: 12.5,
                        color: colors.sub,
                      ),
                    ),
                  ],
                ),
              ),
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
                      isSelected: _protocol == 'http',
                      onTap: () => setState(() => _protocol = 'http'),
                    ),
                    _buildSegmentButton(
                      label: 'SOCKS5',
                      isSelected: _protocol == 'socks5',
                      onTap: () => setState(() => _protocol = 'socks5'),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // 本机使用
          _AddressRow(
            colors: colors,
            icon: Icons.computer_rounded,
            iconGradientColors: [colors.brand, colors.brand2],
            tag: t.settings.connection.lanShare.localUse,
            protocol: _protocol,
            host: '127.0.0.1',
            port: widget.listenPort,
            fullUrl: localUrl,
            onCopyDone: widget.onCopyDone,
          ),
          const SizedBox(height: 10),

          // 局域网其他设备使用
          _AddressRow(
            colors: colors,
            icon: Icons.wifi_rounded,
            iconGradientColors: [colors.indigo, colors.brand2],
            tag: t.settings.connection.lanShare.lanUse,
            protocol: _protocol,
            host: widget.isIpLoading
                ? t.settings.connection.lanShare.fetchingIp
                : widget.lanIp,
            port: widget.listenPort,
            fullUrl: lanUrl,
            isHostLoading: widget.isIpLoading,
            onCopyDone: widget.onCopyDone,
            onRefresh: _handleRefresh,
            bottomWidget: lanBottomWidget,
          ),
        ],
      ),
    );
  }

  Widget _buildSegmentButton({
    required String label,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    final colors = widget.colors;
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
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
            fontSize: 13,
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

  const _AppChips({required this.colors});

  @override
  Widget build(BuildContext context) {
    final apps = [
      (
        'Telegram',
        'T',
        const [Color(0xFF86A2FF), Color(0xFF4F6DF5)],
        Color.alphaBlend(
          const Color(0xFF4F6DF5).withValues(alpha: 0.07),
          colors.surface,
        ),
        Color.alphaBlend(
          const Color(0xFF4F6DF5).withValues(alpha: 0.24),
          colors.line,
        ),
      ),
      (
        'Codex',
        'C',
        const [Color(0xFFA384FF), Color(0xFF6D4FF0)],
        Color.alphaBlend(
          const Color(0xFF6D4FF0).withValues(alpha: 0.07),
          colors.surface,
        ),
        Color.alphaBlend(
          const Color(0xFF6D4FF0).withValues(alpha: 0.24),
          colors.line,
        ),
      ),
      (
        'ChatGPT',
        'G',
        const [Color(0xFF7A64F2), Color(0xFF3F2FB8)],
        Color.alphaBlend(
          const Color(0xFF4A38C4).withValues(alpha: 0.07),
          colors.surface,
        ),
        Color.alphaBlend(
          const Color(0xFF4A38C4).withValues(alpha: 0.24),
          colors.line,
        ),
      ),
      (
        'Antigravity',
        'A',
        const [Color(0xFF2DD4BF), Color(0xFF0D9488)],
        Color.alphaBlend(
          const Color(0xFF0D9488).withValues(alpha: 0.07),
          colors.surface,
        ),
        Color.alphaBlend(
          const Color(0xFF0D9488).withValues(alpha: 0.24),
          colors.line,
        ),
      ),
      (
        'Claude Code',
        'C',
        const [Color(0xFFF39878), Color(0xFFD9643B)],
        Color.alphaBlend(
          const Color(0xFFD9643B).withValues(alpha: 0.07),
          colors.surface,
        ),
        Color.alphaBlend(
          const Color(0xFFD9643B).withValues(alpha: 0.24),
          colors.line,
        ),
      ),
    ];

    return Wrap(
      spacing: 10,
      runSpacing: 10,
      children: [
        for (final app in apps)
          Container(
            padding: const EdgeInsets.fromLTRB(8, 8, 14, 8),
            decoration: BoxDecoration(
              color: app.$4,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: app.$5),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: app.$3,
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(9),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    app.$2,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(width: 9),
                Text(
                  app.$1,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: colors.ink,
                  ),
                ),
              ],
            ),
          ),
        Container(
          padding: const EdgeInsets.fromLTRB(10, 8, 14, 8),
          decoration: BoxDecoration(
            color: colors.soft,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: colors.brand.withValues(alpha: 0.4),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.add_rounded, color: colors.brand, size: 20),
              const SizedBox(width: 6),
              Text(
                context.t.settings.connection.lanShare.moreApps,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: colors.brand,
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

  const _UsageSteps({
    required this.colors,
    required this.lanIp,
    required this.isIpLoading,
    required this.listenPort,
    required this.appName,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.t;

    return Column(
      children: [
        // 步骤 1
        _StepCard(
          colors: colors,
          number: '1',
          numberGradient: const [Color(0xFFB6A2FF), Color(0xFF8F73F8)],
          title: t.settings.connection.lanShare.step1Title,
          desc: t.settings.connection.lanShare.step1Desc,
        ),
        const SizedBox(height: 12),

        // 步骤 2 (带动态参数标签)
        _StepCard(
          colors: colors,
          number: '2',
          numberGradient: const [Color(0xFF8A6CF7), Color(0xFF5A3FD6)],
          title: t.settings.connection.lanShare.step2Title,
          desc: t.settings.connection.lanShare.step2Desc,
          extra: Padding(
            padding: const EdgeInsets.only(top: 10),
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
        const SizedBox(height: 12),

        // 步骤 3
        _StepCard(
          colors: colors,
          number: '3',
          numberGradient: const [Color(0xFF5A45D6), Color(0xFF33237F)],
          title: t.settings.connection.lanShare.step3Title,
          desc: t.settings.connection.lanShare.step3Desc(appName: appName),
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

  const _StepCard({
    required this.colors,
    required this.number,
    required this.numberGradient,
    required this.title,
    required this.desc,
    this.extra,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: colors.line),
        boxShadow: colors.cardShadow,
      ),
      clipBehavior: Clip.antiAlias,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              width: 56,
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
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 26,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w700,
                        color: colors.ink,
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      desc,
                      style: TextStyle(
                        fontSize: 13.5,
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

    return Container(
      padding: const EdgeInsets.all(12),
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
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: widget.iconGradientColors,
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(9),
                ),
                alignment: Alignment.center,
                child: Icon(widget.icon, color: Colors.white, size: 16),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  widget.tag,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: colors.ink,
                  ),
                ),
              ),
              if (widget.onRefresh != null) ...[
                GestureDetector(
                  onTap: widget.onRefresh,
                  behavior: HitTestBehavior.opaque,
                  child: Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      color: colors.soft,
                      shape: BoxShape.circle,
                    ),
                    alignment: Alignment.center,
                    child: Icon(
                      Icons.refresh_rounded,
                      size: 16,
                      color: colors.sub,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
              ],
              GestureDetector(
                onTap: _handleCopy,
                behavior: HitTestBehavior.opaque,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  constraints:
                      const BoxConstraints(minWidth: 72, minHeight: 34),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 15, vertical: 7),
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
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: _isCopied ? Colors.white : colors.brand,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),

          // 代理地址卡片
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
            decoration: BoxDecoration(
              color: colors.soft,
              borderRadius: BorderRadius.circular(12),
              border: Border(
                left: BorderSide(color: colors.brand2, width: 3),
              ),
            ),
            child: SelectableText.rich(
              TextSpan(
                style: const TextStyle(
                  fontFamily: 'JetBrains Mono',
                  fontFamilyFallback: ['SFMono-Regular', 'Menlo', 'monospace'],
                  fontSize: 14.5,
                  height: 1.5,
                  letterSpacing: -0.2,
                ),
                children: [
                  TextSpan(
                    text: '${widget.protocol}://',
                    style: TextStyle(
                      color: colors.sub,
                      fontWeight: FontWeight.w400,
                    ),
                  ),
                  TextSpan(
                    text: widget.host,
                    style: TextStyle(
                      color: colors.ink,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  TextSpan(
                    text: ':${widget.port}',
                    style: TextStyle(
                      color: colors.brand,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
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
