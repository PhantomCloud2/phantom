import 'package:material_ui/material_ui.dart';
import 'package:phantom/config/brand_config.dart';
import 'package:phantom/gen/translations.g.dart';
import 'package:phantom/utils/platform_utils.dart';
import 'package:phantom/view/nano/theme/nano_theme.dart';
import 'package:phantom/view/nano/widgets/nano_scale_tap.dart';

/// Opens [NanoFaqSheet] as a centered modal dialog on desktop/wide screens or
/// a bottom sheet on mobile.
Future<void> showNanoFaqSheet(BuildContext context) {
  final isDesktop =
      PlatformUtils.isDesktop || MediaQuery.sizeOf(context).width >= 640;
  if (isDesktop) {
    return showDialog<void>(
      context: context,
      useRootNavigator: false,
      builder: (context) => Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 500, maxHeight: 680),
          child: const Material(
            color: Colors.transparent,
            child: NanoFaqSheet(isDialog: true),
          ),
        ),
      ),
    );
  }
  return showModalBottomSheet<void>(
    context: context,
    useRootNavigator: false,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (context) => const NanoFaqSheet(),
  );
}

/// Circular FAQ entry button matching Nano's purple-white top bar aesthetic.
class NanoFaqButton extends StatelessWidget {
  final VoidCallback? onTap;

  const NanoFaqButton({super.key, this.onTap});

  @override
  Widget build(BuildContext context) {
    final p = NanoPalette.of(context);
    final isDark = p.isDark;
    return Tooltip(
      message: t.connection.faqTitle,
      child: NanoFocusable(
        focusShape: BoxShape.circle,
        onTap: onTap ?? () => showNanoFaqSheet(context),
        child: Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: isDark
                    ? const [Color(0xFF282046), Color(0xFF1E1736)]
                    : const [Colors.white, Color(0xFFF6F2FF)],
              ),
              border: Border.all(
                color: isDark
                    ? const Color(0xFF3E3368)
                    : const Color(0xD9DAD2F5),
                width: 1,
              ),
              boxShadow: [
                BoxShadow(
                  color: isDark
                      ? const Color(0x40000000)
                      : const Color(0x125239A0),
                  blurRadius: 10,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            alignment: Alignment.center,
            child: SizedBox(
              width: 19,
              height: 19,
              child: CustomPaint(
                painter: FaqIconPainter(
                  color: isDark
                      ? const Color(0xFFD0C2FF)
                      : const Color(0xFF7658E8),
                ),
              ),
            ),
          ),
        ),
    );
  }
}

/// Exact SVG Question Mark Icon Painter matching .faq-btn svg in 连接页面V20.html
class FaqIconPainter extends CustomPainter {
  final Color color;
  final double strokeWidth;

  const FaqIconPainter({
    this.color = const Color(0xFF7658E8),
    this.strokeWidth = 1.7,
  });

  static final Paint _paint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;
  static final Paint _dotPaint = Paint()..style = PaintingStyle.fill;
  static final Path _hook = Path();

  @override
  void paint(Canvas canvas, Size size) {
    final sx = size.width / 24.0;
    final sy = size.height / 24.0;

    _paint.color = color;
    _paint.strokeWidth = strokeWidth * sx;

    // Outer circle: cx=12, cy=12, r=9
    canvas.drawCircle(Offset(12 * sx, 12 * sy), 9 * sx, _paint);

    // Question mark curve: M9.6 9a2.5 2.5 0 0 1 4.8.9c0 1.7-2.4 2.1-2.4 3.7
    _hook.reset();
    _hook.moveTo(9.6 * sx, 9.0 * sy);
    _hook.cubicTo(9.6 * sx, 7.62 * sy, 10.67 * sx, 6.5 * sy, 12.0 * sx, 6.5 * sy);
    _hook.cubicTo(13.38 * sx, 6.5 * sy, 14.4 * sx, 7.52 * sy, 14.4 * sx, 8.9 * sy);
    _hook.cubicTo(14.4 * sx, 10.6 * sy, 12.0 * sx, 11.0 * sy, 12.0 * sx, 13.6 * sy);
    canvas.drawPath(_hook, _paint);

    // Dot at M12 17.2
    _dotPaint.color = color;
    canvas.drawCircle(Offset(12 * sx, 17.2 * sy), (strokeWidth * sx) / 2.0, _dotPaint);
  }

  @override
  bool shouldRepaint(covariant FaqIconPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.strokeWidth != strokeWidth;
}

/// FAQ Bottom Sheet matching `.sheet#faq` in 连接页面V20.html
class NanoFaqSheet extends StatefulWidget {
  final bool isDialog;
  const NanoFaqSheet({super.key, this.isDialog = false});

  @override
  State<NanoFaqSheet> createState() => _NanoFaqSheetState();
}

class _NanoFaqSheetState extends State<NanoFaqSheet> {
  final Set<int> _openIndexes = {};

  void _toggleIndex(int index) {
    setState(() {
      if (_openIndexes.contains(index)) {
        _openIndexes.remove(index);
      } else {
        _openIndexes.add(index);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final bottomPadding = MediaQuery.of(context).padding.bottom;
    final faqList = t.questions.faqList;
    final p = NanoPalette.of(context);
    final isDark = p.isDark;

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * (widget.isDialog ? 0.85 : 0.82),
      ),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: widget.isDialog
            ? BorderRadius.circular(24)
            : const BorderRadius.vertical(top: Radius.circular(28)),
        border: isDark ? Border.all(color: p.border, width: 1) : null,
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: isDark
              ? const [Color(0xFF231C3E), Color(0xFF17122B)]
              : const [Color(0xFFFAF8FF), Colors.white],
          stops: const [0.0, 0.4],
        ),
        boxShadow: [
          BoxShadow(
            color: isDark ? const Color(0x80000000) : const Color(0x29342569),
            blurRadius: 40,
            offset: const Offset(0, -12),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (!widget.isDialog) ...[
              const SizedBox(height: 10),
              // Grab handle
              Container(
                width: 38,
                height: 4,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(10),
                  gradient: LinearGradient(
                    colors: isDark
                        ? const [
                            Color(0xFF3E3466),
                            Color(0xFF7B5EE8),
                            Color(0xFF3E3466),
                          ]
                        : const [
                            Color(0xFFDED5F6),
                            Color(0xFFAA93EC),
                            Color(0xFFDED5F6),
                          ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
            ] else
              const SizedBox(height: 18),

            // Header Row
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 43,
                        height: 43,
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: isDark
                                ? const [Color(0xFF33285C), Color(0xFF281F4A)]
                                : const [Color(0xFFEEE8FF), Color(0xFFE1D7FF)],
                          ),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: isDark
                                ? const Color(0xFF4B3D80)
                                : const Color(0xE5D5C7F8),
                            width: 1,
                          ),
                          boxShadow: const [
                            BoxShadow(
                              color: Color(0x1A6542FF),
                              blurRadius: 12,
                              offset: Offset(0, 4),
                            ),
                          ],
                        ),
                        alignment: Alignment.center,
                        child: Icon(
                          Icons.help_outline_rounded,
                          size: 23,
                          color: p.brandPrimary,
                        ),
                      ),
                      const SizedBox(width: 11),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            t.connection.faqTitle,
                            style: TextStyle(
                              fontSize: 19,
                              fontWeight: FontWeight.w700,
                              color: p.textPrimary,
                              letterSpacing: 0.2,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            t.connection.faqSubtitle,
                            style: TextStyle(
                              fontSize: 10,
                              color: p.textMuted,
                              letterSpacing: 0.3,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  NanoFocusable(
                    focusShape: BoxShape.circle,
                    onTap: () => Navigator.of(context).pop(),
                    child: Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: isDark
                            ? const Color(0xFF2A2248)
                            : Colors.white.withValues(alpha: 0.85),
                        border: Border.all(
                          color: isDark
                              ? const Color(0xFF3E3368)
                              : const Color(0xFFE9E3F3),
                          width: 1,
                        ),
                      ),
                      alignment: Alignment.center,
                      child: Icon(
                        Icons.close_rounded,
                        size: 16,
                        color: p.textSecondary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Tip Banner
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: isDark
                        ? const [Color(0xFF29214A), Color(0xFF221B3D)]
                        : const [Color(0xFFF1EDFF), Color(0xFFFAF8FF)],
                  ),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: isDark
                        ? const Color(0xFF3D3268)
                        : const Color(0xFFE9E2FB),
                    width: 1,
                  ),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 20,
                      height: 20,
                      decoration: BoxDecoration(
                        color: isDark
                            ? const Color(0xFF392E66)
                            : const Color(0xFFE7DFFF),
                        borderRadius: BorderRadius.circular(7),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        '✦',
                        style: TextStyle(
                          color: p.brandPrimary,
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        t.connection.faqTip,
                        style: TextStyle(
                          fontSize: 11,
                          color: p.textSecondary,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),

            // Accordion List
            Flexible(
              child: ListView.builder(
                padding: EdgeInsets.fromLTRB(
                  18,
                  0,
                  18,
                  bottomPadding + 16,
                ),
                shrinkWrap: true,
                itemCount: faqList.length + 1,
                itemBuilder: (context, index) {
                  if (index == faqList.length) {
                    return _buildFooter(p);
                  }

                  final faq = faqList[index];
                  final isOpen = _openIndexes.contains(index);

                  return Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    decoration: BoxDecoration(
                      color: isDark
                          ? (isOpen
                                ? const Color(0xFF261F45)
                                : const Color(0xFF1E1836))
                          : (isOpen ? const Color(0xFFFAF7FF) : Colors.white),
                      borderRadius: BorderRadius.circular(15),
                      border: Border.all(
                        color: isDark
                            ? (isOpen
                                  ? const Color(0xFF6B54BA)
                                  : const Color(0xFF332B54))
                            : (isOpen
                                  ? const Color(0xFFD4C7F4)
                                  : const Color(0xFFEBE6F3)),
                        width: 1,
                      ),
                      boxShadow: isDark
                          ? null
                          : [
                              BoxShadow(
                                color: isOpen
                                    ? const Color(0x136542FF)
                                    : const Color(0x0944317D),
                                blurRadius: isOpen ? 15 : 10,
                                offset: const Offset(0, 3),
                              ),
                            ],
                    ),
                    child: Column(
                      children: [
                        InkWell(
                          borderRadius: BorderRadius.circular(15),
                          onTap: () => _toggleIndex(index),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 14,
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                // Q Badge
                                Container(
                                  width: 21,
                                  height: 21,
                                  decoration: BoxDecoration(
                                    gradient: LinearGradient(
                                      colors: isDark
                                          ? const [
                                              Color(0xFF33285C),
                                              Color(0xFF2A214C),
                                            ]
                                          : const [
                                              Color(0xFFF1ECFF),
                                              Color(0xFFE8E0FF),
                                            ],
                                    ),
                                    borderRadius: BorderRadius.circular(7),
                                    border: Border.all(
                                      color: isDark
                                          ? const Color(0xFF4A3D7D)
                                          : const Color(0xFFE4DAFB),
                                      width: 1,
                                    ),
                                  ),
                                  alignment: Alignment.center,
                                  child: Text(
                                    'Q',
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w800,
                                      color: p.brandPrimary,
                                      height: 1.1,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                // Question Text
                                Expanded(
                                  child: Text(
                                    faq.q,
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                      color: isOpen
                                          ? p.brandPrimary
                                          : p.textPrimary,
                                      height: 1.4,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                // + / - toggle button
                                Container(
                                  width: 24,
                                  height: 24,
                                  decoration: BoxDecoration(
                                    gradient: isOpen
                                        ? const LinearGradient(
                                            colors: [
                                              Color(0xFFA38AFF),
                                              Color(0xFF7656DF),
                                            ],
                                          )
                                        : LinearGradient(
                                            colors: isDark
                                                ? const [
                                                    Color(0xFF2E2552),
                                                    Color(0xFF261F45),
                                                  ]
                                                : const [
                                                    Color(0xFFF2EDFF),
                                                    Color(0xFFEAE3FF),
                                                  ],
                                          ),
                                    borderRadius: BorderRadius.circular(8),
                                    border: isOpen
                                        ? null
                                        : Border.all(
                                            color: isDark
                                                ? const Color(0xFF453975)
                                                : const Color(0xCCD8CFFA),
                                            width: 1,
                                          ),
                                  ),
                                  alignment: Alignment.center,
                                  child: Text(
                                    isOpen ? '−' : '+',
                                    style: TextStyle(
                                      fontSize: isOpen ? 16 : 15,
                                      fontWeight: FontWeight.w600,
                                      color: isOpen
                                          ? Colors.white
                                          : (isDark
                                                ? const Color(0xFFB59FFF)
                                                : const Color(0xFF8065D9)),
                                      height: 1.0,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        // Answer collapsible
                        AnimatedCrossFade(
                          firstChild: const SizedBox(width: double.infinity),
                          secondChild: Padding(
                            padding: const EdgeInsets.fromLTRB(14, 0, 15, 14),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                // A Badge
                                Container(
                                  width: 19,
                                  height: 19,
                                  margin: const EdgeInsets.only(top: 2),
                                  decoration: BoxDecoration(
                                    color: p.surfaceSoft,
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  alignment: Alignment.center,
                                  child: Text(
                                    'A',
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w800,
                                      color: p.brandPrimary,
                                      height: 1.1,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    faq.a,
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: p.textSecondary,
                                      height: 1.7,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          crossFadeState: isOpen
                              ? CrossFadeState.showSecond
                              : CrossFadeState.showFirst,
                          duration: const Duration(milliseconds: 250),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFooter(NanoPalette p) {
    return Padding(
      padding: const EdgeInsets.only(top: 14, bottom: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 5,
            height: 5,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              color: Color(0xFF9B82EB),
              boxShadow: [
                BoxShadow(
                  color: Color(0x1F9B82EB),
                  spreadRadius: 3,
                ),
              ],
            ),
          ),
          const SizedBox(width: 7),
          Text(
            '${BrandConfig.appName} · ${t.connection.faqFooter}',
            style: TextStyle(
              fontSize: 10,
              color: p.textMuted,
            ),
          ),
        ],
      ),
    );
  }
}
