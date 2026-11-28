import 'package:material_ui/material_ui.dart';
import 'package:phantom/gen/translations.g.dart';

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

class _ConnectionStatsBarState extends State<ConnectionStatsBar>
    with TickerProviderStateMixin {
  late final AnimationController _liveDotController;
  late final AnimationController _floatArrowController;
  late final Animation<double> _floatArrowAnimation;

  @override
  void initState() {
    super.initState();
    _liveDotController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    );

    _floatArrowController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    );
    _floatArrowAnimation = CurvedAnimation(
      parent: _floatArrowController,
      curve: Curves.easeInOut,
    );

    final shouldAnimate = widget.isVisible && widget.isActive;
    if (shouldAnimate) {
      _liveDotController.repeat();
      _floatArrowController.repeat(reverse: true);
    }
  }

  @override
  void didUpdateWidget(covariant ConnectionStatsBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    final shouldAnimate = widget.isVisible && widget.isActive;
    final wasAnimating = oldWidget.isVisible && oldWidget.isActive;
    if (shouldAnimate != wasAnimating) {
      if (shouldAnimate) {
        _liveDotController.repeat();
        _floatArrowController.repeat(reverse: true);
      } else {
        _liveDotController.stop();
        _floatArrowController.stop();
      }
    }
  }

  @override
  void dispose() {
    _liveDotController.dispose();
    _floatArrowController.dispose();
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
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      Color(0xF7FFFFFF),
                      Color(0xF7F9F6FF),
                      Color(0xF5F5F1FF),
                    ],
                  ),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: const Color(0xD9E0D8F6),
                    width: 1,
                  ),
                  boxShadow: const [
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
                ),
                child: Row(
                  children: [
                    // 1. 连接时长
                    Expanded(
                      child: _buildItem(
                        icon: _buildLiveDot(),
                        label: t.connection.connectionDuration,
                        value: _formatDuration(widget.duration),
                        valueColor: widget.isActive
                            ? const Color(0xFF7050DC)
                            : const Color(0xFF8B7EC8),
                        fontSize: 16,
                        labelGap: labelGap,
                      ),
                    ),
                    _buildDivider(),
                    // 2. 上传速度
                    Expanded(
                      child: _buildItem(
                        icon: _buildFloatingArrow(isUpload: true),
                        label: t.connection.uploadSpeed,
                        value: widget.uploadSpeed.isNotEmpty
                            ? widget.uploadSpeed
                            : '0 B/s',
                        valueColor: widget.isActive
                            ? const Color(0xFF4388E8)
                            : const Color(0xFF7A9BCB),
                        fontSize: 15,
                        labelGap: labelGap,
                      ),
                    ),
                    _buildDivider(),
                    // 3. 下载速度
                    Expanded(
                      child: _buildItem(
                        icon: _buildFloatingArrow(isUpload: false),
                        label: t.connection.downloadSpeed,
                        value: widget.downloadSpeed.isNotEmpty
                            ? widget.downloadSpeed
                            : '0 B/s',
                        valueColor: widget.isActive
                            ? const Color(0xFFDF666B)
                            : const Color(0xFFC7888C),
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
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: Color(0xFF918AA6),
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

  Widget _buildDivider() {
    return Container(
      width: 1,
      height: 32,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Colors.transparent,
            Color(0x2E8B74C4),
            Color(0x2E8B74C4),
            Colors.transparent,
          ],
          stops: [0.0, 0.2, 0.8, 1.0],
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
    return AnimatedBuilder(
      animation: _liveDotController,
      builder: (context, _) {
        final t = _liveDotController.value;
        final rippleScale = 0.7 + 1.1 * t;
        final rippleOpacity = (1.0 - t).clamp(0.0, 1.0) * 0.7;

        return SizedBox(
          width: 14,
          height: 14,
          child: Stack(
            alignment: Alignment.center,
            children: [
              // Ripple ring
              Transform.scale(
                scale: rippleScale,
                child: Container(
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: const Color(0xFF7958E8).withValues(alpha: rippleOpacity),
                      width: 1.0,
                    ),
                  ),
                ),
              ),
              // Core dot
              Container(
                width: 6,
                height: 6,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  color: Color(0xFF7958E8),
                  boxShadow: [
                    BoxShadow(
                      color: Color(0x337958E8),
                      spreadRadius: 2,
                    ),
                    BoxShadow(
                      color: Color(0x597958E8),
                      blurRadius: 5,
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildFloatingArrow({
    required bool isUpload,
  }) {
    if (!widget.isActive) {
      final arrowColor = isUpload
          ? const Color(0xFF7A9BCB)
          : const Color(0xFFC7888C);
      return Container(
        width: 18,
        height: 18,
        decoration: BoxDecoration(
          color: isUpload ? const Color(0xFFEFF5FF) : const Color(0xFFFFF0F1),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(
            color: isUpload ? const Color(0x214388E8) : const Color(0x21E05252),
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
    return AnimatedBuilder(
      animation: _floatArrowAnimation,
      builder: (context, _) {
        final double t = _floatArrowAnimation.value;
        final double offset = isUpload ? -2.0 * t : 2.0 * t;
        final double blur = 5.0 + 4.0 * t;
        final double shadowOffsetY = 2.0 + 2.0 * t;
        final double shadowAlpha = 0.10 + 0.10 * t;
        final shadowColor = (isUpload
                ? const Color(0xFF4388E8)
                : const Color(0xFFE05252))
            .withValues(alpha: shadowAlpha);
        final arrowColor = isUpload
            ? const Color(0xFF4388E8)
            : const Color(0xFFDF666B);

        return Transform.translate(
          offset: Offset(0, offset),
          child: Container(
            width: 18,
            height: 18,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: const Alignment(-0.6, -0.8),
                end: const Alignment(0.6, 0.8),
                colors: isUpload
                    ? const [Color(0xFFEDF5FF), Color(0xFFE5F0FF)]
                    : const [Color(0xFFFFF1F1), Color(0xFFFFEBED)],
              ),
              borderRadius: BorderRadius.circular(6),
              border: Border.all(
                color: isUpload
                    ? const Color(0x214388E8)
                    : const Color(0x21E05252),
                width: 1,
              ),
              boxShadow: [
                BoxShadow(
                  color: shadowColor,
                  blurRadius: blur,
                  offset: Offset(0, shadowOffsetY),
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
      },
    );
  }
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
