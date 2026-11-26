import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:phantom/core/errors/app_exception.dart';
import 'package:phantom/gen/translations.g.dart';
import 'package:phantom/models/plan.dart';
import 'package:phantom/state/commerce.dart';
import 'package:phantom/state/providers.dart';
import 'package:phantom/utils/platform_utils.dart';
import 'package:phantom/view/nano/pages/store/payment.dart';
import 'package:phantom/view/nano/pages/store/widget/rules_sheet.dart';
import 'package:phantom/view/nano/pages/store/widget/store_split_layout.dart';
import 'package:phantom/view/nano/pages/store/widget/store_theme.dart';
import 'package:phantom/view/nano/widgets/nano_snackbar.dart';
import 'package:phantom/view/nano/widgets/nano_status_dialog.dart';
import 'package:phantom/view/shared/presentation/errors.dart';

/// Nano 确认订单页面（第二步：核对项目、优惠券与费用明细）
/// 深度自适应桌面端与移动端，消除嵌套输入框，动态计算真实折扣
class NanoCreateOrderPage extends ConsumerStatefulWidget {
  final Plan plan;
  final String? initialCycle; // 'year' | 'month'
  final bool isReset;
  final DateTime? now;

  const NanoCreateOrderPage({
    super.key,
    required this.plan,
    this.initialCycle,
    this.isReset = false,
    this.now,
  });

  @override
  ConsumerState<NanoCreateOrderPage> createState() =>
      _NanoCreateOrderPageState();
}

class _NanoCreateOrderPageState extends ConsumerState<NanoCreateOrderPage>
    with SingleTickerProviderStateMixin {
  late String _cycle; // 'year' | 'month'
  late String _pick; // 'year' | 'month' | 'reset'
  late final TextEditingController _couponInputController;
  late AnimationController _pulseController;
  bool _cancellingOldOrders = false;

  CheckoutController get _controller =>
      ref.read(checkoutControllerProvider(widget.plan));
  CheckoutState get _checkout => _controller.state;
  bool get _isLoading =>
      _checkout.creating || _checkout.applyingCoupon || _cancellingOldOrders;

  @override
  void initState() {
    super.initState();
    final hasYear = widget.plan.yearPrice != null && widget.plan.yearPrice! > 0;
    final hasMonth = widget.plan.monthPrice != null && widget.plan.monthPrice! > 0;
    if (widget.initialCycle == 'year' && !hasYear && hasMonth) {
      _cycle = 'month';
    } else if (widget.initialCycle == 'month' && !hasMonth && hasYear) {
      _cycle = 'year';
    } else {
      _cycle = widget.initialCycle ?? (hasYear ? 'year' : 'month');
    }
    _pick = widget.isReset ? 'reset' : _cycle;
    _couponInputController = TextEditingController();

    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    );

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      try {
        _syncPeriodWithController();
      } catch (_) {}
      ref.read(globalStoreProvider).fetchStat().catchError((_) {});
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncPulseAnimation();
  }

  void _syncPulseAnimation() {
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    if (!disableAnimations && _pick == 'reset') {
      if (!_pulseController.isAnimating) {
        _pulseController.repeat(reverse: true);
      }
    } else if (_pulseController.isAnimating) {
      _pulseController.stop();
    }
  }

  @override
  void dispose() {
    _couponInputController.dispose();
    _pulseController.dispose();
    super.dispose();
  }

  String get _targetPeriodKey => switch (_pick) {
    'year' => 'year_price',
    'reset' => 'reset_price',
    _ => 'month_price',
  };

  void _syncPeriodWithController({bool strict = false}) {
    final targetPeriod = _targetPeriodKey;
    final currentState = _controller.state;
    if (currentState.period != targetPeriod &&
        currentState.prices.any((p) => p.periodKey == targetPeriod)) {
      _controller.selectPeriod(targetPeriod);
    }
    if (strict && _controller.state.period != targetPeriod) {
      throw const OperationException(FailureKind.invalidPeriod);
    }
  }

  void _updatePick(String newPick) {
    setState(() {
      _pick = newPick;
      _syncPulseAnimation();
    });
    _syncPeriodWithController();
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(checkoutControllerProvider(widget.plan));
    final sub = ref.watch(globalStoreProvider.select((s) => s.sub));
    final currencySymbol = ref.watch(
      globalStoreProvider.select((s) => s.uC?.currencySymbol),
    );
    final cs = (currencySymbol != null && currencySymbol.isNotEmpty) ? currencySymbol : '¥';
    final meta = NanoPlanMeta.fromPlan(widget.plan);

    final nowSec = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    final isSubActive = sub != null && (sub.expiredAt == null || sub.expiredAt! > nowSec);
    final canReset = isSubActive && (sub.planId == widget.plan.id || sub.plan?.name == widget.plan.name);

    final double basePrice = _pick == 'year'
        ? meta.yearPrice
        : (_pick == 'reset' ? meta.resetPrice : meta.monthPrice);

    double ded = 0;
    if (sub != null && sub.plan != null && sub.planId != widget.plan.id && _pick != 'reset') {
      final subMonthPrice = ((sub.plan?.monthPrice ?? 0) / 100.0);
      final expSec = sub.expiredAt ?? 0;
      // 100% 对齐 Xboard 后端 OrderService::getSurplusValueByPeriod 折抵算法：
      // surplusMonths = (int)(($user->expired_at - time()) / (86400 * 30));
      // surplus_amount = floor(min(surplusMonths * month_price * 0.8, paidValue));
      final surplusMonths = (expSec - nowSec) ~/ (86400 * 30);
      if (surplusMonths > 0 && subMonthPrice > 0) {
        ded = (surplusMonths * subMonthPrice * 0.8).clamp(0.0, basePrice);
      } else if (NanoPlanMeta.isMockPlan(widget.plan.id)) {
        // 离线原型测试模拟抵扣
        ded = (subMonthPrice * 0.8).clamp(0.0, basePrice);
      }
    }

    final double apiDiscount = _checkout.discount / 100.0;
    final double cp = apiDiscount.clamp(0.0, basePrice - ded);

    final double subTotal = (basePrice - ded - cp).clamp(0.0, double.infinity);
    // 二级界面尚未选择支付方式，不展示渠道手续费，手续费在后续支付收银台根据真实渠道联动
    final double total = subTotal;

    return Container(
      decoration: const BoxDecoration(
        gradient: NanoStoreTheme.pageBackground,
      ),
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          scrolledUnderElevation: 0,
          leading: TextButton(
            onPressed: () => Navigator.of(context).pop(),
            style: TextButton.styleFrom(
              padding: const EdgeInsets.only(left: 12),
              alignment: Alignment.centerLeft,
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: Text(
              t.store.orderConfirm.backToEdit,
              maxLines: 1,
              softWrap: false,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: NanoStoreTheme.primaryDeep,
              ),
            ),
          ),
          leadingWidth: 105,
          title: NanoGradientText(
            t.store.orderConfirm.pageTitle,
            style: const TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.bold,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => showNanoStoreRulesSheet(context),
              style: TextButton.styleFrom(
                foregroundColor: NanoStoreTheme.primaryDeep,
                textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
              ),
              child: Text(t.store.rules),
            ),
            const SizedBox(width: 8),
          ],
        ),
        body: LayoutBuilder(
          builder: (context, constraints) {
            final isDesktop = PlatformUtils.isDesktop || constraints.maxWidth >= 540;
            final isSoldOut = widget.plan.isSoldOutFor(currentPlanId: sub?.planId) && _pick != 'reset';
            final submitButton = _buildSubmitButton(
              meta: meta,
              basePrice: basePrice,
              ded: ded,
              cp: cp,
              total: total,
              cs: cs,
              isSoldOut: isSoldOut,
            );

            // PC 宽屏（内容区 ≥ 640px）：左侧核对套餐 / 付款项目 / 优惠券，
            // 右侧展示费用明细，创建订单按钮固定在右栏底部
            if (nanoStoreUseSplit(constraints.maxWidth)) {
              return NanoStoreSplitLayout(
                availableWidth: constraints.maxWidth,
                bottomPadding: 36,
                // 左栏首卡 margin 为 8、右栏账单卡为 12，补 4 使两栏顶部对齐
                leftTopInset: 4,
                left: [
                  _buildSummaryBox(meta),
                  _buildPaymentItemsBox(meta, canReset, cs),
                  _buildCouponBox(cs),
                ],
                right: [_buildBillBox(meta, basePrice, ded, cp, total, cs)],
                footer: submitButton,
              );
            }

            // 移动端 / 窄窗口：竖排单列
            return Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: constraints.maxWidth >= 500 ? 460.0 : 440.0,
                ),
                child: ListView(
                  padding: EdgeInsets.fromLTRB(16, 8, 16, isDesktop ? 36 : 28),
                  children: [
                    _buildSummaryBox(meta),
                    _buildPaymentItemsBox(meta, canReset, cs),
                    _buildCouponBox(cs),
                    _buildBillBox(meta, basePrice, ded, cp, total, cs),
                    const SizedBox(height: 18),
                    submitButton,
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  /// 套餐摘要
  Widget _buildSummaryBox(NanoPlanMeta meta) {
    final title = meta.name.endsWith('套餐') || meta.name.toLowerCase().endsWith('plan')
        ? meta.name
        : t.store.orderConfirm.planSuffix(name: meta.name);
    final cycleChip = _pick == 'year'
        ? t.store.billingPeriods.year
        : (_pick == 'reset' ? t.store.billingPeriods.resetShort : t.store.billingPeriods.month);

    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: NanoStoreTheme.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: NanoStoreTheme.primaryLine, width: 1),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: NanoStoreTheme.text,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  t.store.orderConfirm.summaryDesc(
                    traffic: meta.trafficGB,
                    devices: meta.devices,
                    speed: meta.speedText,
                    tip: meta.tip != null ? t.store.orderConfirm.noWarranty : '',
                  ),
                  style: const TextStyle(
                    fontSize: 12,
                    color: NanoStoreTheme.textSub,
                  ),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: NanoStoreTheme.redBg,
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              cycleChip,
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.bold,
                color: NanoStoreTheme.red,
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// 付款项目卡片
  Widget _buildPaymentItemsBox(NanoPlanMeta meta, bool canReset, String cs) {
    return Container(
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: NanoStoreTheme.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: NanoStoreTheme.primaryLine, width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            t.store.orderConfirm.itemTitle,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.bold,
              color: NanoStoreTheme.text,
            ),
          ),
          const SizedBox(height: 4),

          if (_cycle == 'year' && meta.hasYearPrice) ...[
            _buildOptionRow(
              title: t.store.billingPeriods.year365,
              subtitle: t.store.orderConfirm.yearAvgPerMonth(
                price: '$cs${(meta.yearPrice / 12).toStringAsFixed(2)}',
              ),
              price: meta.yearPrice,
              isSelected: true,
              cs: cs,
              onTap: () {},
            ),
          ] else ...[
            if (_pick != 'reset')
              _buildOptionRow(
                title: t.store.billingPeriods.monthDays(
                  days: NanoPeriodHelper.getDaysInCurrentMonth(widget.now),
                ),
                subtitle: t.store.orderConfirm.renewable,
                price: meta.monthPrice,
                isSelected: _pick == 'month',
                cs: cs,
                onTap: () => _updatePick('month'),
              ),

            // 重置包选项
            if (canReset)
              _buildOptionRow(
                title: t.store.orderConfirm.resetPack,
                pillText: t.store.orderConfirm.resetPill,
                subtitle: t.store.orderConfirm.resetPackDesc(traffic: meta.trafficGB),
                price: meta.resetPrice,
                isSelected: _pick == 'reset',
                cs: cs,
                onTap: () => _updatePick('reset'),
              )
            else
              _buildOptionRow(
                title: t.store.orderConfirm.resetPack,
                pillText: t.store.orderConfirm.resetNotAllowed,
                isPillOff: true,
                subtitle: t.store.orderConfirm.resetOnlyCurrent,
                price: meta.resetPrice,
                isSelected: false,
                isDisabled: true,
                cs: cs,
                onTap: () {
                  showNanoSnackBar(context, t.store.orderConfirm.resetOnlyCurrentToast);
                },
              ),

            // 重置流量包重要警示框
            if (_pick == 'reset') ...[
              Container(
                margin: const EdgeInsets.only(top: 8),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                decoration: BoxDecoration(
                  color: NanoStoreTheme.redBg,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        FadeTransition(
                          opacity: _pulseController,
                          child: Container(
                            width: 8,
                            height: 8,
                            decoration: const BoxDecoration(
                              color: NanoStoreTheme.red,
                              shape: BoxShape.circle,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          t.store.orderConfirm.resetModalTitle,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: NanoStoreTheme.red,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      t.store.orderConfirm.resetModalContent,
                      style: const TextStyle(
                        fontSize: 12,
                        color: NanoStoreTheme.text,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),

              // 带真虚线边框的切换按钮（100% 对齐 HTML .swap）
              CustomPaint(
                painter: const DashedBorderPainter(
                  color: NanoStoreTheme.primary,
                  strokeWidth: 1.5,
                  borderRadius: 12,
                ),
                child: InkWell(
                  onTap: () => _updatePick('month'),
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            t.store.orderConfirm.resetModalCancel,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: NanoStoreTheme.primaryDeep,
                            ),
                          ),
                        ),
                        SizedBox(width: 8),
                        Text(
                          '›',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: NanoStoreTheme.primaryDeep,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }

  Widget _buildOptionRow({
    required String title,
    String? pillText,
    bool isPillOff = false,
    required String subtitle,
    required double price,
    required bool isSelected,
    bool isDisabled = false,
    required String cs,
    required VoidCallback onTap,
  }) {
    return Container(
      margin: const EdgeInsets.only(top: 8),
      decoration: BoxDecoration(
        color: isSelected ? NanoStoreTheme.primarySoft : Colors.transparent,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isSelected ? NanoStoreTheme.primary : NanoStoreTheme.primaryLine,
          width: 1.5,
        ),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Opacity(
          opacity: isDisabled ? 0.45 : 1.0,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        margin: const EdgeInsets.only(top: 2),
                        width: 18,
                        height: 18,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: isSelected
                                ? NanoStoreTheme.primary
                                : NanoStoreTheme.primaryLine,
                            width: isSelected ? 5 : 2,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Wrap(
                              crossAxisAlignment: WrapCrossAlignment.center,
                              spacing: 6,
                              runSpacing: 3,
                              children: [
                                Text(
                                  title,
                                  style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                    color: NanoStoreTheme.text,
                                  ),
                                ),
                                if (pillText != null) ...[
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 6,
                                      vertical: 1,
                                    ),
                                    decoration: BoxDecoration(
                                      color: isPillOff
                                          ? Colors.black.withValues(alpha: 0.08)
                                          : NanoStoreTheme.primary.withValues(alpha: 0.15),
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Text(
                                      pillText,
                                      style: TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.bold,
                                        color: isPillOff
                                            ? NanoStoreTheme.textMute
                                            : NanoStoreTheme.primaryDeep,
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                            const SizedBox(height: 3),
                            Text(
                              subtitle,
                              style: const TextStyle(
                                fontSize: 12,
                                color: NanoStoreTheme.textSub,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  '$cs${price.toStringAsFixed(2)}',
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    color: NanoStoreTheme.text,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// 优惠券输入卡片（彻底解决嵌套双层输入框问题）
  Widget _buildCouponBox(String cs) {
    final coupon = _checkout.coupon;

    return Container(
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: NanoStoreTheme.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: NanoStoreTheme.primaryLine, width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: Text(
                  t.store.coupon.title,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: NanoStoreTheme.text,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  t.store.coupon.optional,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12,
                    color: NanoStoreTheme.textSub,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: 42,
                  child: TextField(
                    controller: _couponInputController,
                    style: const TextStyle(fontSize: 14, color: NanoStoreTheme.text),
                    decoration: InputDecoration(
                      hintText: t.store.coupon.hint,
                      hintStyle: const TextStyle(fontSize: 13, color: NanoStoreTheme.textMute),
                      filled: true,
                      fillColor: NanoStoreTheme.card,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      isDense: true,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: const BorderSide(color: NanoStoreTheme.primaryLine, width: 1.5),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: const BorderSide(color: NanoStoreTheme.primaryLine, width: 1.5),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: const BorderSide(color: NanoStoreTheme.primary, width: 1.5),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              SizedBox(
                height: 42,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: NanoStoreTheme.primarySoft,
                    foregroundColor: NanoStoreTheme.primaryDeep,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    padding: const EdgeInsets.symmetric(horizontal: 18),
                  ),
                  onPressed: _isLoading ? null : _handleApplyCoupon,
                  child: _isLoading
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Text(
                          t.store.coupon.apply,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                ),
              ),
            ],
          ),
          if (coupon != null && _checkout.discount > 0) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                const Icon(Icons.check_circle_rounded, size: 14, color: NanoStoreTheme.green),
                const SizedBox(width: 6),
                Text(
                  t.store.coupon.applied(
                    amount: '$cs${(_checkout.discount / 100.0).toStringAsFixed(2)}',
                  ),
                  style: const TextStyle(
                    fontSize: 12,
                    color: NanoStoreTheme.green,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _handleApplyCoupon() async {
    final code = _couponInputController.text.trim();
    if (code.isEmpty) {
      showNanoSnackBar(context, t.store.coupon.noCouponToast);
      return;
    }

    try {
      _syncPeriodWithController(strict: true);
      await _controller.applyCoupon(code, allowPeriodSwitch: false);
      if (mounted) {
        showNanoSnackBar(context, t.store.coupon.appliedToast);
      }
    } catch (e) {
      if (mounted) {
        final msg = e is OperationException && e.kind == FailureKind.invalidPeriod
            ? t.store.coupon.invalidPeriodToast
            : describeError(e);
        showNanoSnackBar(context, msg, isError: true);
      }
    }
  }

  /// 费用明细（精准展示年付优惠与真实折扣标签）
  Widget _buildBillBox(
    NanoPlanMeta meta,
    double basePrice,
    double ded,
    double cp,
    double total,
    String cs,
  ) {
    final isYear = _pick == 'year';
    final save = meta.yearlySavings;
    final discountChip = meta.discountChipLabel;

    return Container(
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: NanoStoreTheme.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: NanoStoreTheme.primaryLine, width: 1),
      ),
      child: Column(
        children: [
          if (isYear) ...[
            _buildBillLine(
              t.store.bill.originalPriceYear,
              '$cs${(meta.monthPrice * 12).toStringAsFixed(2)}',
              isStrikethrough: save > 0,
            ),
            if (save > 0 && discountChip != null)
              _buildBillLine(
                t.store.bill.yearDiscount,
                '-$cs${save.toStringAsFixed(2)}',
                prefixChip: discountChip,
              ),
            _buildBillLine(
              t.store.bill.discountPrice,
              '$cs${meta.yearPrice.toStringAsFixed(2)}',
              isHighlight: true,
            ),
          ] else ...[
            _buildBillLine(t.store.bill.goodsAmount, '$cs${basePrice.toStringAsFixed(2)}'),
          ],

          if (cp > 0)
            _buildBillLine(t.store.bill.couponDeduct, '-$cs${cp.toStringAsFixed(2)}', isGreen: true),

          if (ded > 0)
            _buildBillLine(t.store.bill.planDeduct, '-$cs${ded.toStringAsFixed(2)}', isGreen: true),

          const Divider(height: 18, color: NanoStoreTheme.primaryLine),

          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                t.store.bill.actualPay,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: NanoStoreTheme.text,
                ),
              ),
              Text(
                '$cs${total.toStringAsFixed(2)}',
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                  color: NanoStoreTheme.primaryDeep,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildBillLine(
    String label,
    String value, {
    bool isStrikethrough = false,
    bool isHighlight = false,
    bool isGreen = false,
    String? prefixChip,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Text(
              label,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 13, color: NanoStoreTheme.textSub),
            ),
          ),
          const SizedBox(width: 8),
          Row(
            children: [
              if (prefixChip != null) ...[
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                  decoration: BoxDecoration(
                    color: NanoStoreTheme.redBg,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    prefixChip,
                    style: const TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                      color: NanoStoreTheme.red,
                    ),
                  ),
                ),
                const SizedBox(width: 4),
              ],
              Text(
                value,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: isHighlight ? FontWeight.w600 : FontWeight.normal,
                  color: isGreen
                      ? NanoStoreTheme.green
                      : (isHighlight ? NanoStoreTheme.text : NanoStoreTheme.textSub),
                  decoration: isStrikethrough ? TextDecoration.lineThrough : null,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// 底部创建订单按钮
  Widget _buildSubmitButton({
    required NanoPlanMeta meta,
    required double basePrice,
    required double ded,
    required double cp,
    required double total,
    required String cs,
    required bool isSoldOut,
  }) {
    return SizedBox(
      width: double.infinity,
      height: 52,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: isSoldOut ? NanoStoreTheme.soldOutBg : null,
          gradient: isSoldOut ? null : NanoStoreTheme.btnGradient,
          borderRadius: const BorderRadius.all(Radius.circular(999)),
          border: isSoldOut
              ? Border.all(color: NanoStoreTheme.soldOutBorder, width: 1.2)
              : null,
          boxShadow: isSoldOut
              ? null
              : [
                  BoxShadow(
                    color: NanoStoreTheme.primary.withValues(alpha: 0.28),
                    blurRadius: 22,
                    offset: const Offset(0, 8),
                  ),
                ],
        ),
        child: ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.transparent,
            shadowColor: Colors.transparent,
            disabledBackgroundColor: Colors.transparent,
            disabledForegroundColor: NanoStoreTheme.soldOutText,
            shape: const RoundedRectangleBorder(
              borderRadius: BorderRadius.all(Radius.circular(999)),
            ),
          ),
          onPressed: (_isLoading || isSoldOut)
              ? null
              : () => _submitOrder(
                    meta: meta,
                    basePrice: basePrice,
                    ded: ded,
                    cp: cp,
                    isSoldOut: isSoldOut,
                  ),
          child: _isLoading
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                )
              : Text(
                  isSoldOut
                      ? t.store.soldOut
                      : t.store.bill.createOrder(
                          amount: '$cs${total.toStringAsFixed(2)}',
                        ),
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    color: isSoldOut ? NanoStoreTheme.soldOutText : Colors.white,
                  ),
                ),
        ),
      ),
    );
  }

  bool _isUnpaidOrderError(String msg) {
    if (msg.isEmpty) return false;
    final lower = msg.toLowerCase();
    return lower.contains('未完成') ||
        lower.contains('未支付') ||
        lower.contains('未付款') ||
        lower.contains('待支付') ||
        lower.contains('开通中') ||
        lower.contains('unpaid') ||
        lower.contains('pending');
  }

  Future<void> _showUnpaidOrderDialog({
    required NanoPlanMeta meta,
    required double basePrice,
    required double ded,
    required double cp,
  }) async {
    final action = await NanoStatusAlertDialog.show(
      context: context,
      icon: Icons.receipt_long_rounded,
      title: t.order.unpaidNotice,
      message: t.order.unpaidPrompt,
      confirmText: t.order.directOrder,
      cancelText: t.order.viewOrders,
    );
    if (!mounted) return;
    if (action == true) {
      await _cancelOldOrdersAndResubmit(
        meta: meta,
        basePrice: basePrice,
        ded: ded,
        cp: cp,
      );
    } else if (action == false) {
      context.push('/order').then((_) {
        if (mounted) {
          ref.read(globalStoreProvider).fetchStat();
        }
      });
    }
  }

  /// 自动取消待支付旧订单并重新提交当前订单
  Future<void> _cancelOldOrdersAndResubmit({
    required NanoPlanMeta meta,
    required double basePrice,
    required double ded,
    required double cp,
  }) async {
    if (_isLoading) return;
    setState(() => _cancellingOldOrders = true);
    try {
      final orderService = ref.read(orderServiceProvider);
      final orders = (await orderService.getOrderList()).data;
      final pendingOrders = orders.where((o) => o.isPending).toList();
      if (pendingOrders.isEmpty && orders.any((o) => o.isProcessing)) {
        if (!mounted) return;
        showNanoSnackBar(
          context,
          t.order.processingCannotAutoCancel,
          isError: true,
        );
        return;
      }
      for (final order in pendingOrders) {
        await orderService.cancelOrder(order.tradeNo);
      }
      ref.read(globalStoreProvider).fetchStat().catchError((_) {});
      if (!mounted) return;
      await _submitOrder(
        meta: meta,
        basePrice: basePrice,
        ded: ded,
        cp: cp,
        allowUnpaidDialog: false,
      );
    } catch (e) {
      if (!mounted) return;
      showNanoSnackBar(context, describeError(e), isError: true);
    } finally {
      if (mounted) {
        setState(() => _cancellingOldOrders = false);
      }
    }
  }

  Future<void> _submitOrder({
    required NanoPlanMeta meta,
    required double basePrice,
    required double ded,
    required double cp,
    bool isSoldOut = false,
    bool allowUnpaidDialog = true,
  }) async {
    if (isSoldOut) {
      showNanoSnackBar(context, t.store.bill.soldOutBlocked, isError: true);
      return;
    }
    try {
      String tradeNo;
      try {
        _syncPeriodWithController(strict: true);
        tradeNo = await _controller.submit();
        ref.read(globalStoreProvider).fetchStat().catchError((_) {});
      } catch (e) {
        if (NanoPlanMeta.isMockPlan(widget.plan.id) &&
            !(e is OperationException && e.kind == FailureKind.invalidPeriod)) {
          tradeNo = 'N${DateTime.now().millisecondsSinceEpoch.toString().substring(3)}';
        } else {
          rethrow;
        }
      }

      if (!mounted) return;
      final cycleLabel = _pick == 'year'
          ? t.store.billingPeriods.year
          : (_pick == 'reset' ? t.store.billingPeriods.resetShort : t.store.billingPeriods.month);
      final double totalAmount = (basePrice - ded - cp).clamp(0.0, double.infinity);
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => NanoPaymentPage(
            tradeNo: tradeNo,
            plan: widget.plan,
            cycleLabel: cycleLabel,
            basePrice: basePrice,
            dedAmount: ded,
            couponDiscount: cp,
            totalAmount: totalAmount,
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      final errorMsg = describeError(e);
      if (allowUnpaidDialog &&
          (_isUnpaidOrderError(errorMsg) ||
              ref.read(globalStoreProvider).unpaidOrdersCount > 0)) {
        ref.read(globalStoreProvider).fetchStat().catchError((_) {});
        _showUnpaidOrderDialog(
          meta: meta,
          basePrice: basePrice,
          ded: ded,
          cp: cp,
        );
      } else {
        showNanoSnackBar(context, errorMsg, isError: true);
      }
    }
  }
}
