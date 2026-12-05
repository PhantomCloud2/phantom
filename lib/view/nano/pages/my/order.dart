import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:phantom/gen/translations.g.dart';
import 'package:phantom/models/order.dart';
import 'package:phantom/state/commerce.dart';
import 'package:phantom/state/providers.dart';
import 'package:phantom/utils/platform_utils.dart';
import 'package:phantom/view/nano/pages/store/payment.dart';
import 'package:phantom/view/nano/pages/store/widget/store_theme.dart';
import 'package:phantom/view/nano/theme/nano_theme.dart';
import 'package:phantom/view/nano/widgets/nano_desktop_background.dart';
import 'package:phantom/view/nano/widgets/nano_floating_toast.dart';
import 'package:phantom/view/nano/widgets/nano_scale_tap.dart';
import 'package:phantom/view/nano/widgets/nano_snackbar.dart';
import 'package:phantom/view/nano/widgets/nano_status_dialog.dart';
import 'package:phantom/view/shared/dialogs/error_dialog.dart';
import 'package:phantom/view/shared/presentation/errors.dart';
import 'package:phantom/view/shared/presentation/formatters.dart';

/// 缓存票据卡片裁剪路径，彻底避免同尺寸反复进行曲线计算
final Map<String, Path> _ticketPathCache = {};

/// 在两点之间绘制虚线分割线（纵向与横向票据复用）
void _drawDashedLine(
  Canvas canvas,
  Offset start,
  Offset end,
  Paint paint, {
  double dashWidth = 5.0,
  double dashSpace = 4.5,
}) {
  final delta = end - start;
  final totalLength = delta.distance;
  if (totalLength <= 0) return;
  final direction = delta / totalLength;
  double current = 0.0;
  while (current < totalLength) {
    final next = (current + dashWidth).clamp(0.0, totalLength);
    canvas.drawLine(
      start + direction * current,
      start + direction * next,
      paint,
    );
    current += dashWidth + dashSpace;
  }
}

/// 移动端竖版票据裁剪路径（对齐 HTML 中的 -webkit-mask radial-gradient 侧边凹槽与圆角）
Path buildTicketPath({
  required Size size,
  double cutY = 80.0,
  double notchRadius = 10.0,
  double cornerRadius = 24.0,
}) {
  final key =
      'V:${size.width.toStringAsFixed(1)}x${size.height.toStringAsFixed(1)}_${cutY.toStringAsFixed(1)}_${notchRadius.toStringAsFixed(1)}_${cornerRadius.toStringAsFixed(1)}';
  final cached = _ticketPathCache[key];
  if (cached != null) return cached;

  if (_ticketPathCache.length > 50) {
    _ticketPathCache.clear();
  }

  final path = Path();
  final w = size.width;
  final h = size.height;
  final r = cornerRadius;
  final nr = notchRadius;
  final cy = cutY;

  // 1. 顶部边缘与右上圆角
  path.moveTo(r, 0);
  path.lineTo(w - r, 0);
  path.arcToPoint(Offset(w, r), radius: Radius.circular(r));

  // 2. 右侧边缘至右凹槽（逆时针向内凹进卡片内部）
  path.lineTo(w, cy - nr);
  path.arcToPoint(
    Offset(w, cy + nr),
    radius: Radius.circular(nr),
    clockwise: false,
  );

  // 3. 右下侧边缘与右下圆角
  path.lineTo(w, h - r);
  path.arcToPoint(Offset(w - r, h), radius: Radius.circular(r));

  // 4. 底部边缘与左下圆角
  path.lineTo(r, h);
  path.arcToPoint(Offset(0, h - r), radius: Radius.circular(r));

  // 5. 左侧边缘至左凹槽（逆时针向内凹进卡片内部）
  path.lineTo(0, cy + nr);
  path.arcToPoint(
    Offset(0, cy - nr),
    radius: Radius.circular(nr),
    clockwise: false,
  );

  // 6. 左上侧边缘与左上圆角闭合
  path.lineTo(0, r);
  path.arcToPoint(Offset(r, 0), radius: Radius.circular(r));

  path.close();
  _ticketPathCache[key] = path;
  return path;
}

/// 桌面端横版票据裁剪路径（上下对称凹槽形成左票根右详情视觉结构）
Path buildHorizontalTicketPath({
  required Size size,
  required double cutX,
  double notchRadius = 8.5,
  double cornerRadius = 20.0,
}) {
  final key =
      'H:${size.width.toStringAsFixed(1)}x${size.height.toStringAsFixed(1)}_${cutX.toStringAsFixed(1)}_${notchRadius.toStringAsFixed(1)}_${cornerRadius.toStringAsFixed(1)}';
  final cached = _ticketPathCache[key];
  if (cached != null) return cached;

  if (_ticketPathCache.length > 50) {
    _ticketPathCache.clear();
  }

  final path = Path();
  final w = size.width;
  final h = size.height;
  final r = cornerRadius;
  final nr = notchRadius;
  final cx = cutX;

  // 1. 顶部边缘至顶凹槽（逆时针向下内凹）
  path.moveTo(r, 0);
  path.lineTo(cx - nr, 0);
  path.arcToPoint(
    Offset(cx + nr, 0),
    radius: Radius.circular(nr),
    clockwise: false,
  );
  path.lineTo(w - r, 0);
  path.arcToPoint(Offset(w, r), radius: Radius.circular(r));

  // 2. 右侧边缘与右下圆角
  path.lineTo(w, h - r);
  path.arcToPoint(Offset(w - r, h), radius: Radius.circular(r));

  // 3. 底部边缘至底凹槽（逆时针向上内凹）
  path.lineTo(cx + nr, h);
  path.arcToPoint(
    Offset(cx - nr, h),
    radius: Radius.circular(nr),
    clockwise: false,
  );
  path.lineTo(r, h);
  path.arcToPoint(Offset(0, h - r), radius: Radius.circular(r));

  // 4. 左侧边缘与左上圆角闭合
  path.lineTo(0, r);
  path.arcToPoint(Offset(r, 0), radius: Radius.circular(r));

  path.close();
  _ticketPathCache[key] = path;
  return path;
}

/// 优惠券票据卡片裁剪器（竖版）
class TicketCardClipper extends CustomClipper<Path> {
  final double cutY;
  final double notchRadius;
  final double cornerRadius;

  const TicketCardClipper({
    this.cutY = 80.0,
    this.notchRadius = 10.0,
    this.cornerRadius = 24.0,
  });

  @override
  Path getClip(Size size) {
    return buildTicketPath(
      size: size,
      cutY: cutY,
      notchRadius: notchRadius,
      cornerRadius: cornerRadius,
    );
  }

  @override
  bool shouldReclip(covariant TicketCardClipper oldClipper) =>
      oldClipper.cutY != cutY ||
      oldClipper.notchRadius != notchRadius ||
      oldClipper.cornerRadius != cornerRadius;
}

/// 桌面端横版票据卡片裁剪器
class HorizontalTicketCardClipper extends CustomClipper<Path> {
  final double cutX;
  final double notchRadius;
  final double cornerRadius;

  const HorizontalTicketCardClipper({
    required this.cutX,
    this.notchRadius = 8.5,
    this.cornerRadius = 20.0,
  });

  @override
  Path getClip(Size size) {
    return buildHorizontalTicketPath(
      size: size,
      cutX: cutX,
      notchRadius: notchRadius,
      cornerRadius: cornerRadius,
    );
  }

  @override
  bool shouldReclip(covariant HorizontalTicketCardClipper oldClipper) =>
      oldClipper.cutX != cutX ||
      oldClipper.notchRadius != notchRadius ||
      oldClipper.cornerRadius != cornerRadius;
}

/// 竖版票据卡片背景与虚线分割线绘制器（内部复用全局 Path 缓存）
class TicketCardPainter extends CustomPainter {
  final Color cardColor;
  final Color shadowColor;
  final Color dividerColor;
  final Color? borderColor;
  final double cutY;
  final double notchRadius;
  final double cornerRadius;

  TicketCardPainter({
    required this.cardColor,
    required this.shadowColor,
    required this.dividerColor,
    this.borderColor,
    this.cutY = 80.0,
    this.notchRadius = 10.0,
    this.cornerRadius = 24.0,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final path = buildTicketPath(
      size: size,
      cutY: cutY,
      notchRadius: notchRadius,
      cornerRadius: cornerRadius,
    );

    // 1. 绘制贴合卡片形状的高级弥散阴影
    final shadowPaint = Paint()
      ..color = shadowColor
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 16.0);
    canvas.save();
    canvas.translate(0, 8.0);
    canvas.drawPath(path, shadowPaint);
    canvas.restore();

    // 2. 绘制纯白/暗色卡片背景
    canvas.drawPath(
      path,
      Paint()
        ..color = cardColor
        ..style = PaintingStyle.fill,
    );

    // 3. 绘制微弱描边
    if (borderColor != null) {
      canvas.drawPath(
        path,
        Paint()
          ..color = borderColor!
          ..strokeWidth = 1.0
          ..style = PaintingStyle.stroke,
      );
    }

    // 4. 在切口处绘制虚线分割线
    final dashPaint = Paint()
      ..color = dividerColor
      ..strokeWidth = 1.6
      ..style = PaintingStyle.stroke;
    _drawDashedLine(
      canvas,
      Offset(notchRadius + 6.0, cutY),
      Offset(size.width - notchRadius - 6.0, cutY),
      dashPaint,
    );
  }

  @override
  bool shouldRepaint(covariant TicketCardPainter oldDelegate) =>
      oldDelegate.cardColor != cardColor ||
      oldDelegate.shadowColor != shadowColor ||
      oldDelegate.dividerColor != dividerColor ||
      oldDelegate.borderColor != borderColor ||
      oldDelegate.cutY != cutY ||
      oldDelegate.notchRadius != notchRadius ||
      oldDelegate.cornerRadius != cornerRadius;
}

/// 桌面端横版票据绘制器（左票根淡紫微底 + 上下缺口 + 垂直虚线 + 悬浮阴影与边框过渡）
class HorizontalTicketCardPainter extends CustomPainter {
  final Color cardColor;
  final Color stubTintColor;
  final Color shadowColor;
  final Color dividerColor;
  final Color borderColor;
  final double cutX;
  final double notchRadius;
  final double cornerRadius;
  final double blurRadius;
  final double elevationOffset;

  HorizontalTicketCardPainter({
    required this.cardColor,
    required this.stubTintColor,
    required this.shadowColor,
    required this.dividerColor,
    required this.borderColor,
    required this.cutX,
    this.notchRadius = 8.5,
    this.cornerRadius = 20.0,
    this.blurRadius = 14.0,
    this.elevationOffset = 6.0,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final path = buildHorizontalTicketPath(
      size: size,
      cutX: cutX,
      notchRadius: notchRadius,
      cornerRadius: cornerRadius,
    );

    // 1. 弥散阴影
    final shadowPaint = Paint()
      ..color = shadowColor
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, blurRadius);
    canvas.save();
    canvas.translate(0, elevationOffset);
    canvas.drawPath(path, shadowPaint);
    canvas.restore();

    // 2. 卡片底色
    canvas.drawPath(
      path,
      Paint()
        ..color = cardColor
        ..style = PaintingStyle.fill,
    );

    // 3. 左侧票根柔和微底色（裁剪于卡片轮廓内，无需额外布局测量）
    canvas.save();
    canvas.clipPath(path);
    canvas.drawRect(
      Rect.fromLTWH(0, 0, cutX, size.height),
      Paint()..color = stubTintColor,
    );
    canvas.restore();

    // 4. 边框描边
    canvas.drawPath(
      path,
      Paint()
        ..color = borderColor
        ..strokeWidth = 1.0
        ..style = PaintingStyle.stroke,
    );

    // 5. 垂直虚线撕裂分割线
    final dashPaint = Paint()
      ..color = dividerColor
      ..strokeWidth = 1.5
      ..style = PaintingStyle.stroke;
    _drawDashedLine(
      canvas,
      Offset(cutX, notchRadius + 5.0),
      Offset(cutX, size.height - notchRadius - 5.0),
      dashPaint,
    );
  }

  @override
  bool shouldRepaint(covariant HorizontalTicketCardPainter oldDelegate) =>
      oldDelegate.cardColor != cardColor ||
      oldDelegate.stubTintColor != stubTintColor ||
      oldDelegate.shadowColor != shadowColor ||
      oldDelegate.dividerColor != dividerColor ||
      oldDelegate.borderColor != borderColor ||
      oldDelegate.cutX != cutX ||
      oldDelegate.notchRadius != notchRadius ||
      oldDelegate.cornerRadius != cornerRadius ||
      oldDelegate.blurRadius != blurRadius ||
      oldDelegate.elevationOffset != elevationOffset;
}

/// 梦幻紫白径向光晕背景（100% 对齐 HTML 中的 radial-gradient 组合）
class OrderBackgroundPainter extends CustomPainter {
  final Color bg;
  final Color glow1;
  final Color glow2;

  const OrderBackgroundPainter({
    required this.bg,
    required this.glow1,
    required this.glow2,
  });

  @override
  void paint(Canvas canvas, Size size) {
    // 基础底色
    canvas.drawRect(Offset.zero & size, Paint()..color = bg);

    // 右上方光晕 (380px 300px at 105% -4%)
    if (glow2.a > 0) {
      final glow2Paint = Paint()
        ..shader =
            RadialGradient(
              colors: [glow2, glow2.withValues(alpha: 0.0)],
              stops: const [0.0, 0.7],
            ).createShader(
              Rect.fromCircle(
                center: Offset(size.width * 1.05, -12),
                radius: 380,
              ),
            );
      canvas.drawRect(Offset.zero & size, glow2Paint);
    }

    // 左侧偏上光晕 (420px 340px at -10% 6%)
    if (glow1.a > 0) {
      final glow1Paint = Paint()
        ..shader =
            RadialGradient(
              colors: [glow1, glow1.withValues(alpha: 0.0)],
              stops: const [0.0, 0.7],
            ).createShader(
              Rect.fromCircle(
                center: Offset(-size.width * 0.10, size.height * 0.06),
                radius: 420,
              ),
            );
      canvas.drawRect(Offset.zero & size, glow1Paint);
    }
  }

  @override
  bool shouldRepaint(covariant OrderBackgroundPainter oldDelegate) =>
      oldDelegate.bg != bg ||
      oldDelegate.glow1 != glow1 ||
      oldDelegate.glow2 != glow2;
}

/// Nano 专属「我的订单」页面（移动端还原 HTML 竖版票据，桌面端采用单列横版票根卡片）
class NanoMyOrderPage extends ConsumerStatefulWidget {
  const NanoMyOrderPage({super.key});

  @override
  ConsumerState<NanoMyOrderPage> createState() => _NanoMyOrderPageState();
}

class _NanoMyOrderPageState extends ConsumerState<NanoMyOrderPage> {
  String _query = '';
  String _selectedTab = 'all'; // 'all', 'month', 'year', 'traffic'
  late final TextEditingController _searchController;
  late final FocusNode _searchFocusNode;
  final NanoFloatingToastController _toastController =
      NanoFloatingToastController();

  bool get isLoading => ref.read(orderListControllerProvider).state.loading;

  @override
  void initState() {
    super.initState();
    _searchController = TextEditingController();
    _searchFocusNode = FocusNode();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) fetchOrders();
    });
  }

  @override
  void dispose() {
    _toastController.dispose();
    _searchController.dispose();
    _searchFocusNode.dispose();
    super.dispose();
  }

  Future<void> fetchOrders() async {
    try {
      await ref.read(orderListControllerProvider).refresh();
    } catch (error) {
      if (mounted) {
        showNanoSnackBar(context, describeError(error), isError: true);
      }
    }
  }

  /// 判定订单是否为流量包
  bool _isTrafficPack(Order order) {
    final name = order.plan.name.toLowerCase();
    final period = order.period.toLowerCase();
    final label = order.periodLabel.toLowerCase();
    return name.contains('流量') ||
        name.contains('traffic') ||
        name.contains('data') ||
        period == 'reset_price' ||
        period == 'onetime_price' ||
        label.contains('流量') ||
        label.contains('重置') ||
        label.contains('一次性') ||
        label.contains('reset') ||
        label.contains('one time');
  }

  /// 过滤后的订单列表
  List<Order> get _filteredOrders {
    final list = ref.read(orderListControllerProvider).search(_query);
    if (_selectedTab == 'all') return list;

    return list.where((o) {
      final period = o.period.toLowerCase();
      final label = o.periodLabel.toLowerCase();
      switch (_selectedTab) {
        case 'month':
          return !_isTrafficPack(o) &&
              (period == 'month_price' ||
                  label == '月付' ||
                  label.contains('month'));
        case 'year':
          return !_isTrafficPack(o) &&
              (period == 'year_price' ||
                  period.contains('year') ||
                  label.contains('年') ||
                  label.contains('annu'));
        case 'traffic':
          return _isTrafficPack(o);
        default:
          return true;
      }
    }).toList();
  }

  /// 复制订单号并弹出轻量 Toast
  void _copyTradeNo(String tradeNo) {
    Clipboard.setData(ClipboardData(text: tradeNo));
    HapticFeedback.lightImpact();
    _toastController.show(
      t.order.orderNoCopied,
      duration: const Duration(milliseconds: 1400),
    );
  }

  /// 取消订单前安全确认弹窗
  Future<void> _confirmCancelOrder(String tradeNo) async {
    final confirm = await NanoStatusAlertDialog.show(
      context: context,
      icon: Icons.warning_amber_rounded,
      title: t.general.warn,
      message: t.order.cancelWarning,
      confirmText: t.general.confirm,
      cancelText: t.general.cancel,
      isDestructive: true,
    );

    if (confirm != true) return;

    try {
      await ref.read(orderListControllerProvider).cancel(tradeNo);
      await fetchOrders();
      if (mounted) {
        showNanoSnackBar(context, t.order.cancelSuccess);
      }
    } catch (error) {
      if (mounted) showErrorDialog(context, error: error);
    }
  }

  /// 跳转支付页面
  void _payOrder(Order order) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => NanoPaymentPage(
          tradeNo: order.tradeNo,
          plan: order.plan,
          cycleLabel: order.periodLabel,
          basePrice: order.goodsAmountInYuan,
          couponDiscount:
              order.discountAmount != null ? order.discountAmountInYuan : null,
          totalAmount: order.amountInYuan,
        ),
      ),
    ).then((_) {
      if (mounted) fetchOrders();
    });
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(orderListControllerProvider);
    final currencySymbol = ref.watch(
      globalStoreProvider.select((s) => s.uC?.currencySymbol ?? ''),
    );

    final palette = _OrderPalette.fromBrightness(Theme.of(context).brightness);
    final orders = _filteredOrders;
    final showDesktopBg = NanoDesktopBackgroundScope.isActiveOf(context);

    return Scaffold(
      backgroundColor: showDesktopBg ? Colors.transparent : palette.bg,
      body: Stack(
        children: [
          // ── 背景径向光晕（独立 RepaintBoundary 缓存为 GPU 纹理，深色模式下取消） ──
          if (!palette.isDark)
            Positioned.fill(
              child: RepaintBoundary(
                child: CustomPaint(
                  painter: OrderBackgroundPainter(
                    bg: showDesktopBg ? Colors.transparent : palette.bg,
                    glow1: palette.glow1,
                    glow2: palette.glow2,
                  ),
                ),
              ),
            ),

          // ── 主内容滚动区域 ──
          SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final isDesktop =
                    PlatformUtils.isDesktop || constraints.maxWidth >= 600;
                final useHorizontalTicket =
                    isDesktop && constraints.maxWidth >= 540;

                final horizontalPadding = isDesktop ? 28.0 : 18.0;
                final maxContentWidth = isDesktop ? 780.0 : 480.0;

                return RefreshIndicator(
                  color: palette.primary,
                  onRefresh: fetchOrders,
                  child: Align(
                    alignment: Alignment.topCenter,
                    child: ConstrainedBox(
                      constraints: BoxConstraints(maxWidth: maxContentWidth),
                      child: CustomScrollView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        slivers: [
                          SliverPadding(
                            padding: EdgeInsets.fromLTRB(
                              horizontalPadding,
                              isDesktop ? 16 : 12,
                              horizontalPadding,
                              18,
                            ),
                            sliver: SliverToBoxAdapter(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  // ── 顶部极简导航栏（与其余页面统一的单行居中标题栏） ──
                                  _buildHeader(context, palette),
                                  SizedBox(height: isDesktop ? 16 : 12),

                                  // ── 搜索框与筛选 Tabs（桌面端 46px 等高并排，移动端竖向堆叠） ──
                                  if (useHorizontalTicket)
                                    Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.center,
                                      children: [
                                        Expanded(
                                          child: _buildSearchBar(
                                            palette,
                                            height: 46,
                                          ),
                                        ),
                                        const SizedBox(width: 14),
                                        _buildTabs(
                                          palette,
                                          height: 46,
                                          horizontalTabPadding: 16,
                                        ),
                                      ],
                                    )
                                  else ...[
                                    _buildSearchBar(palette, height: 50),
                                    const SizedBox(height: 14),
                                    Align(
                                      alignment: Alignment.centerLeft,
                                      child: _buildTabs(
                                        palette,
                                        horizontalTabPadding: 18,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ),
                          if (isLoading && orders.isEmpty)
                            SliverToBoxAdapter(
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 80,
                                ),
                                child: Center(
                                  child: CircularProgressIndicator(
                                    color: palette.primary,
                                  ),
                                ),
                              ),
                            )
                          else if (orders.isEmpty)
                            SliverPadding(
                              padding: EdgeInsets.fromLTRB(
                                horizontalPadding,
                                0,
                                horizontalPadding,
                                56,
                              ),
                              sliver: SliverToBoxAdapter(
                                child: _buildEmptyState(palette.sub),
                              ),
                            )
                          else
                            SliverPadding(
                              padding: EdgeInsets.fromLTRB(
                                horizontalPadding,
                                0,
                                horizontalPadding,
                                56,
                              ),
                              sliver: _buildOrderSliverList(
                                orders,
                                currencySymbol,
                                palette,
                                useHorizontalTicket,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),

          // ── 浮动复制成功 Toast（对齐 HTML .toast） ──
          NanoFloatingToast(
            controller: _toastController,
            bottomPadding: 32.0,
            horizontalMargin: 0.0,
            backgroundColor: palette.ink,
            textColor: palette.bg,
          ),
        ],
      ),
    );
  }

  /// 极简顶栏（移动与桌面统一为 56px 单行居中标题栏）
  Widget _buildHeader(BuildContext context, _OrderPalette p) {
    final canPop = Navigator.canPop(context);

    return SizedBox(
      height: 56,
      child: Stack(
        alignment: Alignment.center,
        children: [
          if (canPop)
            Positioned(
              left: 0,
              child: Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: p.cardBg,
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: p.shadowColor,
                      blurRadius: 14,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(19),
                    onTap: () => Navigator.maybePop(context),
                    child: Icon(
                      Icons.arrow_back_ios_new_rounded,
                      size: 17,
                      color: p.ink,
                    ),
                  ),
                ),
              ),
            ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 56),
            child: Text(
              t.order.pageTitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: p.ink,
                fontSize: 18,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// 圆角浮动搜索栏（支持聚焦态边框发光，桌面端等高 46px 对齐筛选栏）
  Widget _buildSearchBar(_OrderPalette p, {double height = 50}) {
    return ListenableBuilder(
      listenable: _searchFocusNode,
      builder: (context, child) {
        final isFocused = _searchFocusNode.hasFocus;
        return Container(
          height: height,
          decoration: BoxDecoration(
            color: p.cardBg,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: isFocused
                  ? p.p2
                  : (_query.isNotEmpty
                        ? p.p2.withValues(alpha: 0.6)
                        : Colors.transparent),
              width: 1.5,
            ),
            boxShadow: [
              BoxShadow(
                color: p.shadowColor,
                blurRadius: 22,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          padding: EdgeInsets.symmetric(horizontal: height <= 46 ? 16 : 18),
          child: child,
        );
      },
      child: Row(
        children: [
          Icon(
            Icons.search_rounded,
            color: p.primary,
            size: height <= 46 ? 20 : 22,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: TextField(
              controller: _searchController,
              focusNode: _searchFocusNode,
              style: TextStyle(color: p.ink, fontSize: 15),
              decoration: InputDecoration(
                hintText: t.order.searchHint,
                hintStyle: TextStyle(color: p.sub, fontSize: 15),
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                isDense: true,
                contentPadding: EdgeInsets.zero,
              ),
              onChanged: (val) {
                setState(() => _query = val.trim());
              },
              onSubmitted: (_) {
                FocusScope.of(context).unfocus();
              },
            ),
          ),
          if (_query.isNotEmpty)
            NanoFocusable(
              focusShape: BoxShape.circle,
              onTap: () {
                _searchController.clear();
                setState(() => _query = '');
              },
              child: Padding(
                padding: const EdgeInsets.all(4.0),
                child: Icon(Icons.clear_rounded, color: p.sub, size: 18),
              ),
            ),
        ],
      ),
    );
  }

  /// 筛选 Tabs 胶囊控件（桌面端 46px 等高对齐搜索框并带悬浮高亮；移动端对齐 HTML .tabs）
  Widget _buildTabs(
    _OrderPalette p, {
    double? height,
    double horizontalTabPadding = 18,
  }) {
    final tabs = [
      ('all', t.order.filterAll),
      ('month', t.order.filterMonth),
      ('year', t.order.filterYear),
      ('traffic', t.order.filterTraffic),
    ];

    return Container(
      height: height,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: p.tint,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: tabs.map((tab) {
          final (key, label) = tab;
          final isSelected = _selectedTab == key;
          return AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            decoration: BoxDecoration(
              color: isSelected ? p.cardBg : Colors.transparent,
              borderRadius: BorderRadius.circular(999),
              boxShadow: isSelected
                  ? [
                      BoxShadow(
                        color: p.shadowColor,
                        blurRadius: 10,
                        offset: const Offset(0, 3),
                      ),
                    ]
                  : null,
            ),
            child: Material(
              color: Colors.transparent,
              borderRadius: BorderRadius.circular(999),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                hoverColor: isSelected
                    ? Colors.transparent
                    : p.primary.withValues(alpha: 0.08),
                onTap: () {
                  if (_selectedTab != key) {
                    setState(() => _selectedTab = key);
                  }
                },
                child: Container(
                  alignment: Alignment.center,
                  padding: EdgeInsets.symmetric(
                    horizontal: horizontalTabPadding,
                    vertical: height == null ? 7 : 0,
                  ),
                  child: Text(
                    label,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: isSelected
                          ? FontWeight.w700
                          : FontWeight.w500,
                      color: isSelected ? p.primary : p.sub,
                    ),
                  ),
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  /// 单列订单列表（懒加载按需构建可视区域票据卡片，桌面端渲染横版票根，移动端保留竖版票据）
  Widget _buildOrderSliverList(
    List<Order> orders,
    String currencySymbol,
    _OrderPalette p,
    bool useHorizontalTicket,
  ) {
    final bottomSpacing = useHorizontalTicket ? 14.0 : 16.0;

    return SliverList.builder(
      itemCount: orders.length,
      itemBuilder: (context, index) {
        final order = orders[index];
        final isTraffic = _isTrafficPack(order);
        // 解析套餐星座图标（除了流量包以外，与首页套餐信息如白羊座完全一致）
        final iconChar = isTraffic
            ? 'traffic_pack'
            : NanoPlanMeta.resolveIconChar(order.plan, order.plan.name);
        final statusInfo = _resolveStatus(order.orderStatus, p);

        return Padding(
          padding: EdgeInsets.only(bottom: bottomSpacing),
          child: useHorizontalTicket
              ? _DesktopTicketCard(
                  key: ValueKey('${order.tradeNo}_${order.createdAt}'),
                  order: order,
                  iconChar: iconChar,
                  statusInfo: statusInfo,
                  currencySymbol: currencySymbol,
                  palette: p,
                  onCopyTradeNo: () => _copyTradeNo(order.tradeNo),
                  onCancelOrder: () => _confirmCancelOrder(order.tradeNo),
                  onPayOrder: () => _payOrder(order),
                )
              : _buildMobileTicketCard(
                  order: order,
                  iconChar: iconChar,
                  statusInfo: statusInfo,
                  currencySymbol: currencySymbol,
                  palette: p,
                ),
        );
      },
    );
  }

  /// 移动端竖版票据卡片组件（100% 还原 HTML 布局）
  Widget _buildMobileTicketCard({
    required Order order,
    required String iconChar,
    required _OrderStatusDisplay statusInfo,
    required String currencySymbol,
    required _OrderPalette palette,
  }) {
    final p = palette;

    return RepaintBoundary(
      child: CustomPaint(
        painter: TicketCardPainter(
          cardColor: p.cardBg,
          shadowColor: p.shadowColor,
          dividerColor: p.line,
          borderColor: p.line.withValues(alpha: 0.3),
        ),
        child: ClipPath(
          clipper: const TicketCardClipper(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // 1. 卡片上半部 (height: 80px，严格对齐切口位置)
              SizedBox(
                height: 80,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Row(
                    children: [
                      _PlanIconBadge(iconChar: iconChar),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              order.plan.name,
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w700,
                                color: p.ink,
                                height: 1.25,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 3),
                            _PeriodPill(label: order.periodLabel, palette: p),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      _StatusPill(statusInfo: statusInfo),
                    ],
                  ),
                ),
              ),

              // 2. 卡片下半部（虚线以下区域）
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // 订单号行（支持整行点击一键复制）
                    NanoFocusable(
                      focusBorderRadius: BorderRadius.circular(8),
                      onTap: () => _copyTradeNo(order.tradeNo),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            t.order.info.tradeNo,
                            style: TextStyle(fontSize: 12, color: p.sub),
                          ),
                          const SizedBox(height: 3),
                          _TradeNoCopyRow(
                            tradeNo: order.tradeNo,
                            palette: p,
                            fontSize: 14,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),

                    // 时间与金额底部行
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                t.order.info.createTime,
                                style: TextStyle(fontSize: 12, color: p.sub),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                order.formattedCreatedAt,
                                style: TextStyle(
                                  fontSize: 13,
                                  color: p.ink,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        _AmountDisplay(
                          order: order,
                          currencySymbol: currencySymbol,
                          palette: p,
                          amountFontSize: 30,
                        ),
                      ],
                    ),

                    // 待支付订单的操作按钮栏
                    if (order.isPending)
                      _PendingActionsBar(
                        palette: p,
                        onCancel: () => _confirmCancelOrder(order.tradeNo),
                        onPay: () => _payOrder(order),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// 优雅空状态展示
  Widget _buildEmptyState(Color sub) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 64),
      child: Center(
        child: Column(
          children: [
            Icon(
              Icons.receipt_long_rounded,
              size: 56,
              color: sub.withValues(alpha: 0.5),
            ),
            const SizedBox(height: 14),
            Text(
              _query.isNotEmpty
                  ? '${t.order.searchEmpty} “$_query”'
                  : t.order.noOrdersFound,
              style: TextStyle(
                color: sub,
                fontSize: 15,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 桌面端横版票根卡片（左紫根 + 上下缺口垂直虚线 + 右完整详情 + 悬浮动画高亮）
class _DesktopTicketCard extends StatefulWidget {
  final Order order;
  final String iconChar;
  final _OrderStatusDisplay statusInfo;
  final String currencySymbol;
  final _OrderPalette palette;
  final VoidCallback onCopyTradeNo;
  final VoidCallback onCancelOrder;
  final VoidCallback onPayOrder;

  const _DesktopTicketCard({
    super.key,
    required this.order,
    required this.iconChar,
    required this.statusInfo,
    required this.currencySymbol,
    required this.palette,
    required this.onCopyTradeNo,
    required this.onCancelOrder,
    required this.onPayOrder,
  });

  @override
  State<_DesktopTicketCard> createState() => _DesktopTicketCardState();
}

class _DesktopTicketCardState extends State<_DesktopTicketCard> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final p = widget.palette;
    final order = widget.order;
    final baseBorder = p.line.withValues(alpha: 0.45);
    final hoverBorder = p.primary.withValues(alpha: 0.45);
    final hoverShadow = p.isDark
        ? const Color(0x73000000)
        : const Color(0x386E46E6);

    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: RepaintBoundary(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final stubWidth = constraints.maxWidth >= 680 ? 232.0 : 204.0;

            final cardContent = ClipPath(
              clipper: HorizontalTicketCardClipper(cutX: stubWidth),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  // 左侧淡紫票根区
                  SizedBox(
                    width: stubWidth,
                    child: Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: stubWidth >= 232 ? 20 : 16,
                        vertical: 18,
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          _PlanIconBadge(iconChar: widget.iconChar),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  order.plan.name,
                                  style: TextStyle(
                                    fontSize: 16.5,
                                    fontWeight: FontWeight.w700,
                                    color: p.ink,
                                    height: 1.25,
                                  ),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const SizedBox(height: 6),
                                _PeriodPill(
                                  label: order.periodLabel,
                                  palette: p,
                                  bgColor: p.primary.withValues(
                                    alpha: p.isDark ? 0.22 : 0.11,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  // 右侧订单详情区
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(22, 18, 22, 18),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // 顶行：订单号标签 + 状态徽标
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              Text(
                                t.order.info.tradeNo,
                                style: TextStyle(fontSize: 12, color: p.sub),
                              ),
                              _StatusPill(statusInfo: widget.statusInfo),
                            ],
                          ),
                          const SizedBox(height: 4),

                          // 完整订单号（不截断）+ 复制胶囊
                          NanoFocusable(
                            focusBorderRadius: BorderRadius.circular(8),
                            onTap: widget.onCopyTradeNo,
                            child: _TradeNoCopyRow(
                              tradeNo: order.tradeNo,
                              palette: p,
                              fontSize: 14,
                            ),
                          ),
                          const SizedBox(height: 16),

                          // 底部行：创建时间 + 醒目价格
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      t.order.info.createTime,
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: p.sub,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      order.formattedCreatedAt,
                                      style: TextStyle(
                                        fontSize: 13,
                                        color: p.ink,
                                        fontFeatures: const [
                                          FontFeature.tabularFigures(),
                                        ],
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 12),
                              _AmountDisplay(
                                order: order,
                                currencySymbol: widget.currencySymbol,
                                palette: p,
                                amountFontSize: 28,
                              ),
                            ],
                          ),

                          // 待支付订单专属底栏操作区
                          if (order.isPending)
                            _PendingActionsBar(
                              palette: p,
                              onCancel: widget.onCancelOrder,
                              onPay: widget.onPayOrder,
                            ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            );

            return TweenAnimationBuilder<double>(
              tween: Tween<double>(end: _hovered ? 1.0 : 0.0),
              duration: const Duration(milliseconds: 160),
              curve: Curves.easeOutCubic,
              child: cardContent,
              builder: (context, anim, child) {
                return CustomPaint(
                  painter: HorizontalTicketCardPainter(
                    cardColor: p.cardBg,
                    stubTintColor: p.tint.withValues(
                      alpha: p.isDark ? 0.50 : 0.42,
                    ),
                    shadowColor: Color.lerp(p.shadowColor, hoverShadow, anim)!,
                    dividerColor: p.line,
                    borderColor: Color.lerp(baseBorder, hoverBorder, anim)!,
                    cutX: stubWidth,
                    blurRadius: 14.0 + 6.0 * anim,
                    elevationOffset: 6.0 + 2.5 * anim,
                  ),
                  child: child,
                );
              },
            );
          },
        ),
      ),
    );
  }
}

/// 46x46 渐变套餐星座/闪电图标徽标
class _PlanIconBadge extends StatelessWidget {
  final String iconChar;

  const _PlanIconBadge({required this.iconChar});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 46,
      height: 46,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFA98BFF), Color(0xFF7A4DF0)],
        ),
        borderRadius: BorderRadius.circular(16),
        boxShadow: const [
          BoxShadow(
            color: Color(0x306E46E6),
            blurRadius: 12,
            offset: Offset(0, 4),
          ),
        ],
      ),
      alignment: Alignment.center,
      child: NanoPlanIconWidget(
        iconChar: iconChar,
        color: Colors.white,
        size: 24,
      ),
    );
  }
}

/// 套餐周期标签胶囊
class _PeriodPill extends StatelessWidget {
  final String label;
  final _OrderPalette palette;
  final Color? bgColor;

  const _PeriodPill({required this.label, required this.palette, this.bgColor});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 2),
      decoration: BoxDecoration(
        color: bgColor ?? palette.tint,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: palette.primary,
        ),
      ),
    );
  }
}

/// 订单状态圆点胶囊
class _StatusPill extends StatelessWidget {
  final _OrderStatusDisplay statusInfo;

  const _StatusPill({required this.statusInfo});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: statusInfo.bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(
              color: statusInfo.color.withValues(alpha: 0.7),
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 6),
          Text(
            statusInfo.label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: statusInfo.color,
            ),
          ),
        ],
      ),
    );
  }
}

/// 订单号 + 复制小胶囊行
class _TradeNoCopyRow extends StatelessWidget {
  final String tradeNo;
  final _OrderPalette palette;
  final double fontSize;

  const _TradeNoCopyRow({
    required this.tradeNo,
    required this.palette,
    required this.fontSize,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Flexible(
          child: Text(
            tradeNo,
            style: TextStyle(
              fontSize: fontSize,
              fontWeight: FontWeight.w600,
              color: palette.ink,
              letterSpacing: 0.25,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        const SizedBox(width: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
          decoration: BoxDecoration(
            color: palette.tint,
            borderRadius: BorderRadius.circular(6),
          ),
          child: Text(
            t.general.copy.name,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: palette.primary,
            ),
          ),
        ),
      ],
    );
  }
}

/// 醒目金额展示
class _AmountDisplay extends StatelessWidget {
  final Order order;
  final String currencySymbol;
  final _OrderPalette palette;
  final double amountFontSize;

  const _AmountDisplay({
    required this.order,
    required this.currencySymbol,
    required this.palette,
    this.amountFontSize = 30,
  });

  @override
  Widget build(BuildContext context) {
    final amountColor = order.isCancelled ? palette.chipInk : palette.amt;

    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        Text(
          currencySymbol.isEmpty ? '¥' : currencySymbol,
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w600,
            color: amountColor,
          ),
        ),
        const SizedBox(width: 2),
        Text(
          order.amountInYuan.toStringAsFixed(2),
          style: TextStyle(
            fontSize: amountFontSize,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.5,
            height: 1.0,
            color: amountColor,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}

/// 待支付订单操作按钮栏
class _PendingActionsBar extends StatelessWidget {
  final _OrderPalette palette;
  final VoidCallback onCancel;
  final VoidCallback onPay;

  const _PendingActionsBar({
    required this.palette,
    required this.onCancel,
    required this.onPay,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 14),
        Divider(color: palette.line.withValues(alpha: 0.5), height: 1),
        const SizedBox(height: 12),
        Wrap(
          alignment: WrapAlignment.end,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 12,
          runSpacing: 8,
          children: [
            Container(
              height: 36,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(999),
                border: Border.all(
                  color: const Color(0xFFE54D42).withValues(alpha: 0.35),
                  width: 1,
                ),
              ),
              child: Material(
                color: Colors.transparent,
                borderRadius: BorderRadius.circular(999),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  hoverColor: const Color(0xFFE54D42).withValues(alpha: 0.08),
                  onTap: onCancel,
                  child: Center(
                    widthFactor: 1.0,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Text(
                        t.order.cancelOrder,
                        style: const TextStyle(
                          color: Color(0xFFE54D42),
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Container(
              height: 36,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(999),
                gradient: NanoColors.storeBtnGradientOf(context),
                boxShadow: [
                  BoxShadow(
                    color: NanoColors.storeBtnShadowOf(context),
                    blurRadius: 8,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: Material(
                color: Colors.transparent,
                borderRadius: BorderRadius.circular(999),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: onPay,
                  child: Center(
                    widthFactor: 1.0,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 22),
                      child: Text(
                        t.order.pay,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 13.5,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// 订单页面调色板封装（严格对齐 HTML CSS 变量）
class _OrderPalette {
  final bool isDark;
  final Color bg;
  final Color glow1;
  final Color glow2;
  final Color cardBg;
  final Color ink;
  final Color sub;
  final Color line;
  final Color primary;
  final Color p2;
  final Color tint;
  final Color chip;
  final Color chipInk;
  final Color amt;
  final Color shadowColor;

  const _OrderPalette({
    required this.isDark,
    required this.bg,
    required this.glow1,
    required this.glow2,
    required this.cardBg,
    required this.ink,
    required this.sub,
    required this.line,
    required this.primary,
    required this.p2,
    required this.tint,
    required this.chip,
    required this.chipInk,
    required this.amt,
    required this.shadowColor,
  });

  factory _OrderPalette.fromBrightness(Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    return _OrderPalette(
      isDark: isDark,
      bg: isDark ? const Color(0xFF140F22) : const Color(0xFFF5F1FF),
      glow1: isDark ? Colors.transparent : const Color(0xFFE2D6FF),
      glow2: isDark ? Colors.transparent : const Color(0xFFF6E4FF),
      cardBg: isDark ? const Color(0xFF201A33) : Colors.white,
      ink: isDark ? const Color(0xFFF3EFFF) : const Color(0xFF241A45),
      sub: isDark ? const Color(0xFF9A92B8) : const Color(0xFF9188B0),
      line: isDark ? const Color(0xFF3A3157) : const Color(0xFFDDD3F5),
      primary: isDark ? const Color(0xFFA98BFF) : const Color(0xFF7A4DF0),
      p2: isDark ? const Color(0xFF7A4DF0) : const Color(0xFFA98BFF),
      tint: isDark ? const Color(0xFF2D2449) : const Color(0xFFF0EAFF),
      chip: isDark ? const Color(0xFF2B2542) : const Color(0xFFF1EEF7),
      chipInk: isDark ? const Color(0xFF9A92B8) : const Color(0xFF8B84A3),
      amt: isDark ? const Color(0xFFB79CFF) : const Color(0xFF6B3FE0),
      shadowColor: isDark ? const Color(0x59000000) : const Color(0x286E46E6),
    );
  }
}

/// 订单状态文案与配色解析
_OrderStatusDisplay _resolveStatus(OrderStatus status, _OrderPalette p) {
  switch (status) {
    case OrderStatus.completed:
      return _OrderStatusDisplay(
        bg: p.tint,
        color: p.primary,
        label: t.order.orderStatusText.s3,
      );
    case OrderStatus.pending:
      return _OrderStatusDisplay(
        bg: const Color(0x26E0821E),
        color: const Color(0xFFE0821E),
        label: t.order.orderStatusText.s0,
      );
    case OrderStatus.cancelled:
      return _OrderStatusDisplay(
        bg: p.chip,
        color: p.chipInk,
        label: t.order.orderStatusText.s2,
      );
    case OrderStatus.discounted:
      return _OrderStatusDisplay(
        bg: const Color(0x242F8F6B),
        color: const Color(0xFF2F8F6B),
        label: t.order.orderStatusText.s4,
      );
    case OrderStatus.processing:
      return _OrderStatusDisplay(
        bg: p.tint,
        color: p.primary,
        label: t.order.orderStatusText.s1,
      );
    default:
      return _OrderStatusDisplay(
        bg: p.chip,
        color: p.chipInk,
        label: status.name,
      );
  }
}

class _OrderStatusDisplay {
  final Color bg;
  final Color color;
  final String label;

  const _OrderStatusDisplay({
    required this.bg,
    required this.color,
    required this.label,
  });
}
