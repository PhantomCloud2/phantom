import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:phantom/gen/translations.g.dart';
import 'package:phantom/view/nano/theme/nano_theme.dart';
import 'package:phantom/view/nano/widgets/nano_throttled_clock.dart';

/// Live connection statistics bar matching `.stats` in 连接页面V20.html
class ConnectionStatsBar extends StatefulWidget {
  final Duration duration;
  final String uploadSpeed;
  final String downloadSpeed;
  final bool isVisible;
  final bool isActive;
  final double topMargin;
  final double verticalPadding;

  const ConnectionStatsBar({
    super.key,
    required this.duration,
    required this.uploadSpeed,
    required this.downloadSpeed,
    required this.isVisible,
    this.isActive = true,
    this.topMargin = 18.0,
    this.verticalPadding = 14.0,
  });

  @override
  State<ConnectionStatsBar> createState() => _ConnectionStatsBarState();
}

class _ConnectionStatsBarState extends State<ConnectionStatsBar> {
  static const _cardDecorationLight = BoxDecoration(
    gradient: LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [
        Color(0xF7FFFFFF),
        Color(0xF7F9F6FF),
        Color(0xF5F5F1FF),
      ],
    ),
    borderRadius: BorderRadius.all(Radius.circular(18)),
    border: Border.fromBorderSide(
      BorderSide(color: Color(0xD9E0D8F6), width: 1),
    ),
    boxShadow: [
      BoxShadow(
        color: Color(0x0E4F3991),
        blurRadius: 16,
        offset: Offset(0, 5),
      ),
      BoxShadow(
        color: Color(0x094F3991),
        blurRadius: 3,
        offset: Offset(0, 1),
      ),
    ],
  );

  static const _cardDecorationDark = BoxDecoration(
    gradient: LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [Color(0xF21C1732), Color(0xF018132B)],
    ),
    borderRadius: BorderRadius.all(Radius.circular(18)),
    border: Border.fromBorderSide(
      BorderSide(color: Color(0xFF342B59), width: 1),
    ),
    boxShadow: [
      BoxShadow(
        color: Color(0x47000000),
        blurRadius: 16,
        offset: Offset(0, 5),
      ),
    ],
  );

  late final NanoThrottledClock _clock;
  late final _LiveDotPainter _liveDotPainter;
  bool _disableAnimations = false;
  bool _tickersEnabled = true;
  bool _isDark = false;

  @override
  void initState() {
    super.initState();
    _clock = NanoThrottledClock(targetFps: 20);
    _liveDotPainter = _LiveDotPainter(clock: _clock.listenable);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _isDark = NanoPalette.of(context).isDark;
    _disableAnimations = MediaQuery.disableAnimationsOf(context);
    _tickersEnabled = TickerMode.valuesOf(context).enabled;
    _syncClock();
  }

  @override
  void didUpdateWidget(covariant ConnectionStatsBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isVisible != widget.isVisible ||
        oldWidget.isActive != widget.isActive) {
      _syncClock();
    }
  }

  void _syncClock() {
    final shouldAnimate =
        widget.isVisible &&
        widget.isActive &&
        !_disableAnimations &&
        !_isDark &&
        _tickersEnabled;
    _clock.setEnabled(shouldAnimate);
  }

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  String _formatDuration(Duration d) {
    final hours = d.inHours;
    final minutes = (d.inMinutes % 60).toString().padLeft(2, '0');
    final seconds = (d.inSeconds % 60).toString().padLeft(2, '0');
    if (hours > 0) {
      final h = hours.toString().padLeft(2, '0');
      return '$h:$minutes:$seconds';
    }
    return '$minutes:$seconds';
  }

  @override
  Widget build(BuildContext context) {
    final p = NanoPalette.of(context);
    final isDark = p.isDark;
    final screenWidth = MediaQuery.sizeOf(context).width;
    final horizontalPad = (screenWidth * 0.016).clamp(4.0, 8.0);
    final labelGap = (screenWidth * 0.01).clamp(3.0, 6.0);

    return RepaintBoundary(
      child: AnimatedSize(
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeOutCubic,
        child: AnimatedOpacity(
          duration: const Duration(milliseconds: 300),
          opacity: widget.isVisible ? 1.0 : 0.0,
          curve: Curves.easeInOut,
          child: widget.isVisible
            ? Container(
                width: double.infinity,
                margin: EdgeInsets.only(top: widget.topMargin),
                padding: EdgeInsets.symmetric(
                  horizontal: horizontalPad,
                  vertical: widget.verticalPadding,
                ),
                decoration: isDark ? _cardDecorationDark : _cardDecorationLight,
                child: Row(
                  children: [
                    // 1. 连接时长
                    Expanded(
                      child: _buildItem(
                        icon: _buildLiveDot(),
                        label: t.connection.connectionDuration,
                        labelColor: isDark
                            ? const Color(0xFF968EB6)
                            : const Color(0xFF918AA6),
                        value: _formatDuration(widget.duration),
                        valueColor: widget.isActive
                            ? (isDark
                                  ? const Color(0xFFB49AFF)
                                  : const Color(0xFF7050DC))
                            : (isDark
                                  ? const Color(0xFF8B82B0)
                                  : const Color(0xFF8B7EC8)),
                        fontSize: 16,
                        labelGap: labelGap,
                      ),
                    ),
                    _buildDivider(isDark: isDark),
                    // 2. 上传速度
                    Expanded(
                      child: _buildItem(
                        icon: _buildFloatingArrow(
                          isUpload: true,
                          isDark: isDark,
                        ),
                        label: t.connection.uploadSpeed,
                        labelColor: isDark
                            ? const Color(0xFF968EB6)
                            : const Color(0xFF918AA6),
                        value: widget.uploadSpeed.isNotEmpty
                            ? widget.uploadSpeed
                            : '0 B/s',
                        valueColor: widget.isActive
                            ? (isDark
                                  ? const Color(0xFF6EA8FF)
                                  : const Color(0xFF4388E8))
                            : (isDark
                                  ? const Color(0xFF7A94BA)
                                  : const Color(0xFF7A9BCB)),
                        fontSize: 15,
                        labelGap: labelGap,
                      ),
                    ),
                    _buildDivider(isDark: isDark),
                    // 3. 下载速度
                    Expanded(
                      child: _buildItem(
                        icon: _buildFloatingArrow(
                          isUpload: false,
                          isDark: isDark,
                        ),
                        label: t.connection.downloadSpeed,
                        labelColor: isDark
                            ? const Color(0xFF968EB6)
                            : const Color(0xFF918AA6),
                        value: widget.downloadSpeed.isNotEmpty
                            ? widget.downloadSpeed
                            : '0 B/s',
                        valueColor: widget.isActive
                            ? (isDark
                                  ? const Color(0xFFFF858B)
                                  : const Color(0xFFDF666B))
                            : (isDark
                                  ? const Color(0xFFB68388)
                                  : const Color(0xFFC7888C)),
                        fontSize: 15,
                        labelGap: labelGap,
                      ),
                    ),
                  ],
                ),
              )
            : const SizedBox(width: double.infinity, height: 0),
        ),
      ),
    );
  }

  Widget _buildItem({
    required Widget icon,
    required String label,
    required Color labelColor,
    required String value,
    required Color valueColor,
    required double fontSize,
    required double labelGap,
  }) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            icon,
            SizedBox(width: labelGap),
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: labelColor,
                letterSpacing: 0.15,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
        const SizedBox(height: 7),
        Text(
          value,
          style: TextStyle(
            fontSize: fontSize,
            fontWeight: FontWeight.w700,
            color: valueColor,
            letterSpacing: -0.25,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ],
    );
  }

  Widget _buildDivider({required bool isDark}) {
    final midColor = isDark ? const Color(0x3D9D86EE) : const Color(0x2E8B74C4);
    return Container(
      width: 1,
      height: 32,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Colors.transparent,
            midColor,
            midColor,
            Colors.transparent,
          ],
          stops: const [0.0, 0.2, 0.8, 1.0],
        ),
      ),
    );
  }

  Widget _buildLiveDot() {
    if (!widget.isActive) {
      return SizedBox(
        width: 14,
        height: 14,
        child: Center(
          child: Container(
            width: 6,
            height: 6,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              color: Color(0xFFB4A8D9),
            ),
          ),
        ),
      );
    }
    if (_disableAnimations || _isDark) {
      return const SizedBox(
        width: 14,
        height: 14,
        child: Center(
          child: DecoratedBox(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Color(0xFF7958E8),
            ),
            child: SizedBox(width: 6, height: 6),
          ),
        ),
      );
    }
    return RepaintBoundary(
      child: CustomPaint(
        size: const Size(14, 14),
        painter: _liveDotPainter,
      ),
    );
  }

  Widget _buildFloatingArrow({
    required bool isUpload,
    required bool isDark,
  }) {
    if (!widget.isActive) {
      final arrowColor = isUpload
          ? (isDark ? const Color(0xFF7A94BA) : const Color(0xFF7A9BCB))
          : (isDark ? const Color(0xFFB68388) : const Color(0xFFC7888C));
      return Container(
        width: 18,
        height: 18,
        decoration: BoxDecoration(
          color: isDark
              ? (isUpload
                    ? const Color(0xFF182848)
                    : const Color(0xFF3A1C26))
              : (isUpload
                    ? const Color(0xFFEFF5FF)
                    : const Color(0xFFFFF0F1)),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(
            color: isUpload
                ? const Color(0x2E4388E8)
                : const Color(0x2EE05252),
            width: 1,
          ),
        ),
        alignment: Alignment.center,
        child: SizedBox(
          width: 18,
          height: 18,
          child: CustomPaint(
            painter: StatArrowPainter(
              isUpload: isUpload,
              color: arrowColor,
            ),
          ),
        ),
      );
    }

    final arrowColor = isUpload
        ? (isDark ? const Color(0xFF6EA8FF) : const Color(0xFF4388E8))
        : (isDark ? const Color(0xFFFF858B) : const Color(0xFFDF666B));
    final staticBadge = RepaintBoundary(
      child: Container(
        width: 18,
        height: 18,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: const Alignment(-0.6, -0.8),
            end: const Alignment(0.6, 0.8),
            colors: isDark
                ? (isUpload
                      ? const [Color(0xFF1D335B), Color(0xFF162746)]
                      : const [Color(0xFF46202C), Color(0xFF371822)])
                : (isUpload
                      ? const [Color(0xFFEDF5FF), Color(0xFFE5F0FF)]
                      : const [Color(0xFFFFF1F1), Color(0xFFFFEBED)]),
          ),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(
            color: isUpload
                ? const Color(0x336EA8FF)
                : const Color(0x33FF858B),
            width: 1,
          ),
          boxShadow: [
            BoxShadow(
              color: (isUpload
                      ? const Color(0xFF4388E8)
                      : const Color(0xFFE05252))
                  .withValues(alpha: isDark ? 0.24 : 0.14),
              blurRadius: 6.5,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        alignment: Alignment.center,
        child: SizedBox(
          width: 18,
          height: 18,
          child: CustomPaint(
            painter: StatArrowPainter(
              isUpload: isUpload,
              color: arrowColor,
            ),
          ),
        ),
      ),
    );

    if (_disableAnimations || isDark) return staticBadge;

    // 静态缓存图标与阴影，仅做纯 GPU Transform.translate，避免逐帧重建动态 blurRadius
    return ValueListenableBuilder<double>(
      valueListenable: _clock.listenable,
      child: staticBadge,
      builder: (context, sec, child) {
        final phase = sec % 2.0;
        final raw = phase <= 1.0 ? phase : 2.0 - phase;
        final t = Curves.easeInOut.transform(raw);
        final offset = isUpload ? -2.0 * t : 2.0 * t;
        return Transform.translate(
          offset: Offset(0, offset),
          child: child,
        );
      },
    );
  }
}

class _LiveDotPainter extends CustomPainter {
  final ValueListenable<double> clock;

  _LiveDotPainter({required this.clock}) : super(repaint: clock);

  static final Paint _ringPaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.0;
  static final Paint _haloPaint = Paint()..color = const Color(0x337958E8);
  static final Paint _corePaint = Paint()..color = const Color(0xFF7958E8);

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width * 0.5, size.height * 0.5);
    final t = (clock.value / 1.8) % 1.0;
    final rippleRadius = 5.0 * (0.7 + 1.1 * t);
    final rippleOpacity = (1.0 - t).clamp(0.0, 1.0) * 0.7;

    if (rippleOpacity > 0.01) {
      _ringPaint.color = const Color(0xFF7958E8).withValues(alpha: rippleOpacity);
      canvas.drawCircle(center, rippleRadius, _ringPaint);
    }
    canvas.drawCircle(center, 5.0, _haloPaint);
    canvas.drawCircle(center, 3.0, _corePaint);
  }

  @override
  bool shouldRepaint(covariant _LiveDotPainter oldDelegate) =>
      oldDelegate.clock != clock;
}

/// Custom vector painter matching `.stat-arrow` in 连接页面V20.html
class StatArrowPainter extends CustomPainter {
  final bool isUpload;
  final Color color;

  const StatArrowPainter({
    required this.isUpload,
    required this.color,
  });

  static final Paint _paint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;
  static final Path _path = Path();

  @override
  void paint(Canvas canvas, Size size) {
    final double sx = size.width / 18.0;
    final double sy = size.height / 18.0;

    _paint.color = color;
    _paint.strokeWidth = 1.75 * sx;

    final cx = 9.0 * sx;
    final topY = 4.2 * sy;
    final bottomY = 13.8 * sy;
    final wingW = 3.0 * sx;
    final wingH = 3.0 * sy;

    _path.reset();
    if (isUpload) {
      // Upward arrow
      canvas.drawLine(Offset(cx, bottomY), Offset(cx, topY), _paint);
      _path.moveTo(cx - wingW, topY + wingH);
      _path.lineTo(cx, topY);
      _path.lineTo(cx + wingW, topY + wingH);
      canvas.drawPath(_path, _paint);
    } else {
      // Downward arrow
      canvas.drawLine(Offset(cx, topY), Offset(cx, bottomY), _paint);
      _path.moveTo(cx - wingW, bottomY - wingH);
      _path.lineTo(cx, bottomY);
      _path.lineTo(cx + wingW, bottomY - wingH);
      canvas.drawPath(_path, _paint);
    }
  }

  @override
  bool shouldRepaint(covariant StatArrowPainter oldDelegate) {
    return isUpload != oldDelegate.isUpload || color != oldDelegate.color;
  }
}
