import 'package:material_ui/material_ui.dart';
import 'package:phantom/gen/translations.g.dart';
import 'package:phantom/services/singbox/model/singbox_outbound.dart';
import 'package:phantom/utils/index.dart';
import 'package:phantom/view/nano/theme/nano_theme.dart';
import 'package:phantom/view/nano/widgets/nano_delay_widgets.dart';
import 'package:phantom/view/nano/widgets/nano_scale_tap.dart';
import 'package:phantom/view/shared/widgets/country_flag_icon.dart';

/// Smart Home Icon Painter matching the SVG in 连接页面V20.html
class SmartHomeIconPainter extends CustomPainter {
  const SmartHomeIconPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final double sx = size.width / 48;
    final double sy = size.height / 48;

    final strokePaint1 = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4 * sx;

    final strokePaint2 = Paint()
      ..color = Colors.white.withValues(alpha: 0.48)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.3 * sx;

    // Concentric circles
    canvas.drawCircle(Offset(24 * sx, 24 * sy), 16.5 * sx, strokePaint1);
    canvas.drawCircle(Offset(24 * sx, 24 * sy), 11.5 * sx, strokePaint2);

    final fillPaint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.fill;

    final starPath = Path()
      ..moveTo(25.7 * sx, 8.5 * sy)
      ..lineTo(27.1 * sx, 13.1 * sy)
      ..lineTo(31.7 * sx, 14.5 * sy)
      ..lineTo(27.1 * sx, 15.9 * sy)
      ..lineTo(25.7 * sx, 20.5 * sy)
      ..lineTo(24.3 * sx, 15.9 * sy)
      ..lineTo(19.7 * sx, 14.5 * sy)
      ..lineTo(24.3 * sx, 13.1 * sy)
      ..close();
    canvas.drawPath(starPath, fillPaint);

    // Lightning path
    final lightningStroke = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8 * sx
      ..strokeJoin = StrokeJoin.round;

    final lightningPath = Path()
      ..moveTo(23 * sx, 17.5 * sy)
      ..lineTo(16.9 * sx, 27.1 * sy)
      ..lineTo(23 * sx, 27.1 * sy)
      ..lineTo(21.8 * sx, 34.5 * sy)
      ..lineTo(31.2 * sx, 23.2 * sy)
      ..lineTo(25.2 * sx, 23.2 * sy)
      ..lineTo(27 * sx, 17.5 * sy)
      ..close();
    canvas.drawPath(lightningPath, fillPaint);
    canvas.drawPath(lightningPath, lightningStroke);
  }

  @override
  bool shouldRepaint(covariant SmartHomeIconPainter oldDelegate) => false;
}

/// Nano 首页节点展示卡片 matching `.node-card` in 连接页面V20.html
class HomeNodeCard extends StatefulWidget {
  final String selectedNode;
  final int nodeDelay;
  final bool isRunning;
  final VoidCallback onTap;
  final double verticalPadding;
  final double minHeight;

  const HomeNodeCard({
    super.key,
    required this.selectedNode,
    required this.nodeDelay,
    required this.isRunning,
    required this.onTap,
    this.verticalPadding = 10.0,
    this.minHeight = 70.0,
  });

  @override
  State<HomeNodeCard> createState() => _HomeNodeCardState();
}

class _HomeNodeCardState extends State<HomeNodeCard> {
  bool _isPressed = false;

  @override
  Widget build(BuildContext context) {
    final p = NanoPalette.of(context);
    final isDark = p.isDark;
    final isSmart = widget.selectedNode.isEmpty ||
        isAutoSelectNodeTag(widget.selectedNode) ||
        widget.selectedNode == t.connection.smartSelect ||
        widget.selectedNode == t.proxies.unSelect;

    final displayName = isSmart
        ? t.connection.smartSelect
        : removeFlagEmojis(widget.selectedNode).trim();

    // 仅智能首选展示副标题（描述信息），物理节点不展示连接状态副标题
    final subtitle = isSmart ? t.connection.smartSelectDesc : null;

    // 仅物理节点需要解析延迟；智能首选直接展示“自动”徽章
    final delayInfo = isSmart ? null : resolveDelay(widget.nodeDelay);

    return RepaintBoundary(
      child: NanoFocusable(
        focusBorderRadius: BorderRadius.circular(18),
        onTap: widget.onTap,
        onPressedChanged: (v) => setState(() => _isPressed = v),
        child: AnimatedScale(
        scale: _isPressed ? 0.985 : 1.0,
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOutCubic,
        child: Container(
          constraints: BoxConstraints(minHeight: widget.minHeight),
          padding: EdgeInsets.symmetric(
            horizontal: 12,
            vertical: widget.verticalPadding,
          ),
          decoration: BoxDecoration(
            gradient: isDark
                ? (_isPressed
                      ? const LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [Color(0xFF251E42), Color(0xFF2C2350)],
                        )
                      : const LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [Color(0xFF1C1732), Color(0xFF221B3D)],
                        ))
                : (_isPressed
                      ? const LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [Color(0xFFFAF8FF), Color(0xFFF1EBFF)],
                        )
                      : const LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                            Colors.white,
                            Color(0xFFFDFBFF),
                            Color(0xFFF8F5FF),
                          ],
                          stops: [0.0, 0.55, 1.0],
                        )),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: isDark
                  ? (_isPressed
                        ? const Color(0xFF6B54BA)
                        : const Color(0xFF352C5A))
                  : (_isPressed
                        ? const Color(0xFFCFC0F5)
                        : const Color(0xFFE4DCF7)),
              width: 1,
            ),
            boxShadow: isDark
                ? const [
                    BoxShadow(
                      color: Color(0x40000000),
                      blurRadius: 12,
                      offset: Offset(0, 4),
                    ),
                  ]
                : const [
                    BoxShadow(
                      color: Color(0x0E4B3491),
                      blurRadius: 10,
                      offset: Offset(0, 3),
                    ),
                    BoxShadow(
                      color: Color(0x094B3491),
                      blurRadius: 3,
                      offset: Offset(0, 1),
                    ),
                  ],
          ),
          child: Row(
            children: [
              // ── Left: Flag / Smart Badge ──
              if (isSmart)
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: const LinearGradient(
                      begin: Alignment(-0.7, -0.7),
                      end: Alignment(0.7, 0.7),
                      colors: [
                        Color(0xFFA38AFF),
                        Color(0xFF7958E8),
                        Color(0xFF5835D5),
                      ],
                      stops: [0.0, 0.52, 1.0],
                    ),
                    border: Border.all(
                      color: isDark
                          ? const Color(0x52D6C7FF)
                          : Colors.white.withValues(alpha: 0.9),
                      width: 2,
                    ),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x386542FF),
                        blurRadius: 12,
                        offset: Offset(0, 4),
                      ),
                      BoxShadow(
                        color: Color(0x148968F4),
                        spreadRadius: 3,
                      ),
                    ],
                  ),
                  child: const Center(
                    child: SizedBox(
                      width: 25,
                      height: 25,
                      child: CustomPaint(
                        painter: SmartHomeIconPainter(),
                      ),
                    ),
                  ),
                )
              else
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: isDark
                        ? const Color(0xFF292147)
                        : const Color(0xFFF3EFFF),
                    border: Border.all(
                      color: isDark
                          ? const Color(0xFF3E3368)
                          : const Color(0xFFE7E0F6),
                      width: 1,
                    ),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Center(
                    child: CountryFlagIcon(
                      nodeTag: widget.selectedNode,
                      height: 28,
                      width: 28,
                    ),
                  ),
                ),
              const SizedBox(width: 10),

              // ── Node Info ──
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      displayName,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: p.textPrimary,
                        letterSpacing: -0.2,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (subtitle != null) ...[
                      const SizedBox(height: 3),
                      Text(
                        subtitle,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w400,
                          color: isDark
                              ? const Color(0xFF968EB6)
                              : const Color(0xFF9188AD),
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),

              // ── Right: Signal + Ping + Chevron ──
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (delayInfo != null) ...[
                    NanoSignalBars(level: delayInfo.level, isDark: isDark),
                    const SizedBox(width: 6),
                    NanoLatencyBadge(
                      info: delayInfo,
                      height: 27,
                      minWidth: 55,
                      splitUnit: false,
                      isDark: isDark,
                    ),
                  ] else
                    _buildSmartBadge(isDark: isDark),
                  const SizedBox(width: 7),

                  // Arrow Next Button
                  Container(
                    width: 26,
                    height: 26,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: _isPressed
                          ? (isDark
                                ? const Color(0xFF342A5E)
                                : const Color(0xFFEAE3FF))
                          : null,
                      gradient: _isPressed
                          ? null
                          : LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: isDark
                                  ? const [
                                      Color(0xFF292147),
                                      Color(0xFF201A39),
                                    ]
                                  : const [Colors.white, Color(0xFFF0EBFF)],
                            ),
                      border: Border.all(
                        color: isDark
                            ? const Color(0xFF3E3368)
                            : const Color(0xE5DCD3F6),
                        width: 1,
                      ),
                      boxShadow: isDark
                          ? null
                          : const [
                              BoxShadow(
                                color: Color(0x146542FF),
                                blurRadius: 6,
                                offset: Offset(0, 2),
                              ),
                            ],
                    ),
                    alignment: Alignment.center,
                    child: Icon(
                      Icons.chevron_right_rounded,
                      size: 16,
                      color: isDark
                          ? const Color(0xFFB59FFF)
                          : const Color(0xFF8066DF),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

  Widget _buildSmartBadge({required bool isDark}) {
    return Container(
      height: 27,
      constraints: const BoxConstraints(minWidth: 55),
      padding: const EdgeInsets.symmetric(horizontal: 8),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF2B224C) : const Color(0xFFF3F0FF),
        borderRadius: BorderRadius.circular(9),
        border: Border.all(
          color: isDark ? const Color(0xFF42366F) : const Color(0xFFE7E0FB),
          width: 1,
        ),
      ),
      alignment: Alignment.center,
      child: Text(
        t.connection.smartSelectAuto,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: isDark ? const Color(0xFFC4B2FF) : const Color(0xFF7259D4),
          letterSpacing: -0.15,
        ),
      ),
    );
  }
}
