import 'dart:async';
import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:phantom/gen/translations.g.dart';
import 'package:phantom/models/order.dart';
import 'package:phantom/models/plan.dart';
import 'package:phantom/state/commerce.dart';
import 'package:phantom/state/providers.dart';
import 'package:phantom/utils/platform_utils.dart';
import 'package:phantom/view/nano/pages/store/widget/store_split_layout.dart';
import 'package:phantom/view/nano/pages/store/widget/store_theme.dart';
import 'package:phantom/view/nano/widgets/nano_empty_state.dart';
import 'package:phantom/view/nano/widgets/nano_snackbar.dart';
import 'package:phantom/view/shared/presentation/errors.dart';
import 'package:url_launcher/url_launcher.dart';

/// Nano 订购中心收银台（第三步：支付与提交）
/// 高性能局部刷新倒计时，深度自适应桌面端与移动端，动态计算真实折扣
class NanoPaymentPage extends ConsumerStatefulWidget {
  final String tradeNo;
  final Plan? plan;
  final String? cycleLabel;
  final double? basePrice;
  final double? couponDiscount;
  final double? totalAmount;

  const NanoPaymentPage({
    super.key,
    required this.tradeNo,
    this.plan,
    this.cycleLabel,
    this.basePrice,
    this.couponDiscount,
    this.totalAmount,
  });

  @override
  ConsumerState<NanoPaymentPage> createState() => _NanoPaymentPageState();
}

class _NanoPaymentPageState extends ConsumerState<NanoPaymentPage> {
  PaymentController get _controller =>
      ref.read(paymentControllerProvider(widget.tradeNo));
  PaymentState get _payment => _controller.state;
  bool get _isLoading => _payment.loading || _payment.submitting;

  // 使用 ValueNotifier 实现倒计时高性能局部刷新，防止每秒触发整页重构
  late final ValueNotifier<int> _countdownNotifier;
  Timer? _countdownTimer;
  bool _showFeeTip = false;

  ProviderSubscription<PaymentState>? _subscription;
  final GlobalKey _payButtonKey = GlobalKey();
  bool _navigated = false;
  bool _initialized = false;

  @override
  void initState() {
    super.initState();
    _countdownNotifier = ValueNotifier<int>(900); // 15:00

    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_countdownNotifier.value > 0) {
        _countdownNotifier.value--;
      } else {
        timer.cancel();
      }
    });

    _subscription = ref.listenManual(
      paymentControllerProvider(widget.tradeNo)
          .select((controller) => controller.state),
      (previous, next) {
        if (!mounted || _navigated || next.order == null || next.order!.isPending) {
          return;
        }
        _navigated = true;
        _showSuccessSheet();
      },
    );

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _initializePayment();
      }
    });
  }

  Future<void> _initializePayment() async {
    await _controller.initialize();
    if (mounted && !_initialized) {
      setState(() => _initialized = true);
    }
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    _countdownNotifier.dispose();
    _subscription?.close();
    super.dispose();
  }

  ({
    NanoPlanMeta? meta,
    String cycle,
    bool isYear,
    double fee,
    String feePercentText,
    double total,
    String cs,
  }) _resolveBillingSnapshot(String? currencySymbol) {
    final cs = (currencySymbol != null && currencySymbol.isNotEmpty)
        ? currencySymbol
        : '¥';

    final currentOrder = _payment.order;
    final plan = widget.plan ?? currentOrder?.plan;
    final meta = plan != null ? NanoPlanMeta.fromPlan(plan) : null;
    final String cycle = (currentOrder != null && currentOrder.period.isNotEmpty)
        ? NanoPeriodHelper.getLabel(currentOrder.period)
        : (widget.cycleLabel ?? t.store.billingPeriods.year);
    final isYear = cycle == t.store.billingPeriods.year ||
        cycle == '年付' ||
        cycle == 'year' ||
        (currentOrder != null && currentOrder.period == 'year_price');

    // 动态计算手续费与费率显示（100% 依据选中的支付渠道实时联动）
    final feePercentStr = _payment.selected?.handlingFeePercent;
    final double? parsedPercent =
        (feePercentStr != null && double.tryParse(feePercentStr) != null)
            ? double.parse(feePercentStr)
            : null;
    final double feePercentVal = parsedPercent ?? 0.0;
    final String feePercentText = feePercentVal > 0
        ? (feePercentVal.truncateToDouble() == feePercentVal
            ? '${feePercentVal.toInt()}%'
            : '${feePercentVal.toStringAsFixed(1)}%')
        : '0%';

    // 基础订单金额：优先使用服务端真实订单金额，其次按规格与折扣计算
    final double orderBase = currentOrder != null
        ? currentOrder.amountInYuan
        : (widget.totalAmount ??
            (((widget.basePrice ??
                        (meta == null
                            ? 0.0
                            : (isYear ? meta.yearPrice : meta.monthPrice))) -
                    (widget.couponDiscount ?? 0.0))
                .clamp(0.0, double.infinity)));

    final double fixedFeeInYuan =
        ((_payment.selected?.handlingFeeFixed ?? 0.0) / 100.0);

    // 真实手续费：已支付订单优先使用服务端记录的 handlingAmount，待支付订单依据已选渠道实时计算
    final double fee;
    if (currentOrder != null &&
        !currentOrder.isPending &&
        currentOrder.handlingAmount != null) {
      fee = currentOrder.handlingAmount! / 100.0;
    } else if (_payment.feeInCents > 0) {
      fee = _payment.feeInCents / 100.0;
    } else if (currentOrder?.handlingAmount != null &&
        currentOrder!.handlingAmount! > 0) {
      fee = currentOrder.handlingAmount! / 100.0;
    } else {
      fee = (((orderBase * (feePercentVal / 100.0) * 100).round() / 100.0) +
          fixedFeeInYuan);
    }

    final double total = orderBase + fee;
    return (
      meta: meta,
      cycle: cycle,
      isYear: isYear,
      fee: fee,
      feePercentText: feePercentText,
      total: total,
      cs: cs,
    );
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(paymentControllerProvider(widget.tradeNo));

    final currencySymbol = ref.watch(
      globalStoreProvider.select((s) => s.uC?.currencySymbol),
    );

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
              t.store.cashier.backToOrder,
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
            t.store.cashier.title,
            style: const TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.bold,
            ),
          ),
          actions: [
            Center(
              child: Padding(
                padding: const EdgeInsets.only(right: 16),
                child: Text(
                  t.store.steps.step3,
                  style: const TextStyle(fontSize: 12, color: NanoStoreTheme.textSub),
                ),
              ),
            ),
          ],
        ),
        body: LayoutBuilder(
          builder: (context, constraints) {
            final currentOrder = _payment.order;
            if (currentOrder == null &&
                widget.plan == null &&
                widget.basePrice == null &&
                widget.totalAmount == null) {
              if (_payment.loading || (!_initialized && _payment.error == null)) {
                return const Center(
                  child: CircularProgressIndicator(
                    color: NanoStoreTheme.primaryDeep,
                  ),
                );
              }
              return Center(
                child: NanoEmptyState(
                  icon: Icons.wifi_off_rounded,
                  title: t.general.loadFailed,
                  subtitle: _payment.error != null
                      ? describeError(_payment.error)
                      : null,
                  action: NanoStoreRetryButton(
                    label: t.general.retry,
                    onPressed: _payment.loading ? null : _initializePayment,
                  ),
                ),
              );
            }

            final billing = _resolveBillingSnapshot(currencySymbol);
            final cs = billing.cs;
            final meta = billing.meta;
            final cycle = billing.cycle;
            final isYear = billing.isYear;
            final fee = billing.fee;
            final feePercentText = billing.feePercentText;
            final total = billing.total;

            final isDesktop = PlatformUtils.isDesktop || constraints.maxWidth >= 540;
            final payButton = _buildPayButton(total, cs);

            // PC 宽屏（内容区 ≥ 640px）：横跨双栏的顶部倒计时通知，
            // 左侧订单摘要 / 支付方式，右侧费用明细，支付按钮固定在右栏底部
            if (nanoStoreUseSplit(constraints.maxWidth)) {
              return NanoStoreSplitLayout(
                availableWidth: constraints.maxWidth,
                bottomPadding: 36,
                header: _buildCountdownBanner(isSplit: true),
                left: [
                  _buildOrderSummaryCard(meta, cycle),
                  _buildPaymentMethodsCard(),
                ],
                right: [_buildFeeCard(meta, isYear, total, fee, feePercentText, cs)],
                footer: payButton,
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
                    _buildCountdownBanner(),
                    _buildOrderSummaryCard(meta, cycle),
                    _buildPaymentMethodsCard(),
                    _buildFeeCard(meta, isYear, total, fee, feePercentText, cs),
                    const SizedBox(height: 18),
                    payButton,
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  /// 倒计时与订单号横幅（采用局部刷新机制，不重绘页面其他组件）
  Widget _buildCountdownBanner({bool isSplit = false}) {
    return Container(
      margin: isSplit ? const EdgeInsets.only(bottom: 4) : const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [
            NanoStoreTheme.primarySoft,
            Color(0x298E65F7), // rgba(142,101,247, 0.16)
          ],
        ),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: NanoStoreTheme.primaryLine, width: 1),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.access_time_rounded,
                size: 15,
                color: NanoStoreTheme.primaryDeep,
              ),
              const SizedBox(width: 6),
              ValueListenableBuilder<int>(
                valueListenable: _countdownNotifier,
                builder: (context, seconds, _) {
                  final text = seconds <= 0
                      ? t.store.cashier.expired
                      : '${(seconds ~/ 60).toString().padLeft(2, '0')}:${(seconds % 60).toString().padLeft(2, '0')}';

                  return RichText(
                    text: TextSpan(
                      style: const TextStyle(fontSize: 13, color: NanoStoreTheme.text),
                      children: [
                        TextSpan(text: t.store.cashier.payWithinPrefix),
                        TextSpan(
                          text: text,
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            color: NanoStoreTheme.primaryDeep,
                          ),
                        ),
                        TextSpan(text: t.store.cashier.payWithinSuffix),
                      ],
                    ),
                  );
                },
              ),
            ],
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              t.store.cashier.tradeNo(tradeNo: widget.tradeNo),
              textAlign: TextAlign.end,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 12,
                color: NanoStoreTheme.textSub,
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// 订单摘要
  Widget _buildOrderSummaryCard(NanoPlanMeta? meta, String cycle) {
    final currentOrder = _payment.order;
    final itemDesc = NanoPeriodHelper.getOrderDescription(currentOrder?.period ?? cycle);
    final planName = meta?.name ?? t.store.currentPlan.defaultName;
    final title = planName.endsWith('套餐') || planName.toLowerCase().endsWith('plan')
        ? planName
        : t.store.orderConfirm.planSuffix(name: planName);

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
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Row(
                  children: [
                    NanoPlanIconCard(
                      iconChar: meta?.iconChar ?? 'star',
                      size: 28,
                      iconSize: 14,
                      borderRadius: 9,
                      isSelected: true,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.bold,
                              color: NanoStoreTheme.text,
                            ),
                          ),
                          Text(
                            itemDesc,
                            overflow: TextOverflow.ellipsis,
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
              _buildOrderStatusChip(currentOrder),
            ],
          ),
          if (meta != null) ...[
            const SizedBox(height: 12),
            const Divider(height: 1, color: NanoStoreTheme.primaryLine),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _buildParamBox('${meta.trafficGB}GB', t.store.card.trafficMonthly),
                ),
                Expanded(
                  child: _buildParamBox(t.store.card.devicesCount(n: meta.devices), t.store.card.onlineDevices),
                ),
                Expanded(
                  child: _buildParamBox(meta.speedText, t.store.card.maxSpeed),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildOrderStatusChip(Order? order) {
    if (order == null || order.isPending) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        decoration: BoxDecoration(
          color: NanoStoreTheme.redBg,
          borderRadius: BorderRadius.circular(6),
        ),
        child: Text(
          t.store.cashier.statusPending,
          style: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.bold,
            color: NanoStoreTheme.red,
          ),
        ),
      );
    } else if (order.isProcessing) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        decoration: BoxDecoration(
          color: NanoStoreTheme.primarySoft,
          borderRadius: BorderRadius.circular(6),
        ),
        child: Text(
          t.store.cashier.statusProcessing,
          style: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.bold,
            color: NanoStoreTheme.primaryDeep,
          ),
        ),
      );
    } else if (order.isCompleted) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        decoration: BoxDecoration(
          color: const Color(0xFFE8F7F0),
          borderRadius: BorderRadius.circular(6),
        ),
        child: Text(
          t.store.cashier.statusCompleted,
          style: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.bold,
            color: NanoStoreTheme.green,
          ),
        ),
      );
    } else {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.05),
          borderRadius: BorderRadius.circular(6),
        ),
        child: Text(
          order.isCancelled ? t.store.cashier.statusCancelled : t.store.cashier.statusHandling,
          style: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.bold,
            color: NanoStoreTheme.textSub,
          ),
        ),
      );
    }
  }

  Widget _buildParamBox(String val, String label) {
    return Column(
      children: [
        Text(
          val,
          style: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.bold,
            color: NanoStoreTheme.text,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: const TextStyle(fontSize: 12, color: NanoStoreTheme.textSub),
        ),
      ],
    );
  }

  /// 费用明细卡片（真实反映年付折扣与实付金额）
  Widget _buildFeeCard(
    NanoPlanMeta? meta,
    bool isYear,
    double total,
    double fee,
    String feePercentText,
    String cs,
  ) {
    final currentOrder = _payment.order;
    final double ded = currentOrder?.surplusAmountInYuan ?? 0.0;
    final double cp = currentOrder?.discountAmount != null
        ? currentOrder!.discountAmountInYuan
        : (widget.couponDiscount ?? 0.0);
    final double bal = currentOrder?.balanceAmountInYuan ?? 0.0;
    final double refund = currentOrder?.refundAmountInYuan ?? 0.0;

    final NanoPlanMeta? yearMeta =
        (isYear && meta != null && meta.hasYearPrice) ? meta : null;
    final double goodsAmount = yearMeta != null
        ? yearMeta.yearPrice
        : (currentOrder != null
            ? (currentOrder.goodsAmountInYuan ??
                widget.basePrice ??
                (currentOrder.amountInYuan +
                        cp +
                        ded +
                        bal -
                        refund)
                    .clamp(0.0, double.infinity))
            : (widget.basePrice ??
                widget.totalAmount ??
                (meta == null
                    ? 0.0
                    : (isYear ? meta.yearPrice : meta.monthPrice))));

    final save = meta?.yearlySavings ?? 0.0;
    final discountChip = meta?.discountChipLabel;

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
            t.store.cashier.feeDetails,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: NanoStoreTheme.text,
            ),
          ),
          const SizedBox(height: 6),

          if (yearMeta != null) ...[
            _buildBillRow(
              t.store.bill.originalPriceYear,
              '$cs${(yearMeta.monthPrice * 12).toStringAsFixed(2)}',
              isStrikethrough: save > 0,
            ),
            if (save > 0 && discountChip != null)
              _buildBillRow(
                t.store.bill.yearDiscount,
                '-$cs${save.toStringAsFixed(2)}',
                prefixChip: discountChip,
              ),
            _buildBillRow(
              t.store.bill.discountPrice,
              '$cs${yearMeta.yearPrice.toStringAsFixed(2)}',
              isHighlight: true,
            ),
          ] else ...[
            _buildBillRow(t.store.bill.goodsAmount, '$cs${goodsAmount.toStringAsFixed(2)}'),
          ],

          if (ded > 0)
            _buildBillRow(t.store.bill.planDeduct, '-$cs${ded.toStringAsFixed(2)}', isGreen: true),

          if (cp > 0)
            _buildBillRow(t.store.bill.couponDeduct, '-$cs${cp.toStringAsFixed(2)}', isGreen: true),

          if (bal > 0)
            _buildBillRow(
              t.store.bill.balanceDeduct,
              '-$cs${bal.toStringAsFixed(2)}',
              isGreen: true,
            ),

          if (refund > 0)
            _buildBillRow(
              t.store.bill.refundToBalance,
              '+$cs${refund.toStringAsFixed(2)}',
              isGreen: true,
            ),

          // 支付手续费行（带解释问号）
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Text(
                      fee > 0
                          ? t.store.cashier.payFee(percent: feePercentText)
                          : t.store.cashier.payFeeFree,
                      style: const TextStyle(fontSize: 13, color: NanoStoreTheme.textSub),
                    ),
                    const SizedBox(width: 4),
                    InkWell(
                      onTap: () => setState(() => _showFeeTip = !_showFeeTip),
                      child: Container(
                        width: 16,
                        height: 16,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(color: NanoStoreTheme.textMute, width: 1),
                        ),
                        alignment: Alignment.center,
                        child: const Text(
                          '?',
                          style: TextStyle(
                            fontSize: 11,
                            color: NanoStoreTheme.textMute,
                            height: 1.1,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                Text(
                  '$cs${fee.toStringAsFixed(2)}',
                  style: const TextStyle(fontSize: 13, color: NanoStoreTheme.textSub),
                ),
              ],
            ),
          ),

          if (_showFeeTip)
            Container(
              margin: const EdgeInsets.only(top: 2, bottom: 4),
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: NanoStoreTheme.primarySoft,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                t.store.cashier.feeNotice,
                style: const TextStyle(fontSize: 12, color: NanoStoreTheme.textSub),
              ),
            ),

          const Divider(height: 16, color: NanoStoreTheme.primaryLine),

          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                t.store.bill.actualPay,
                style: const TextStyle(
                  fontSize: 15,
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

  Widget _buildBillRow(
    String label,
    String value, {
    bool isStrikethrough = false,
    bool isHighlight = false,
    bool isGreen = false,
    String? prefixChip,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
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
            mainAxisSize: MainAxisSize.min,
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

  /// 选择支付方式
  Widget _buildPaymentMethodsCard() {
    final apiMethods = _payment.methods;
    final isMethodsPending = apiMethods.isEmpty &&
        (_payment.loading || (!_initialized && _payment.error == null));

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
            t.store.cashier.selectPayMethod,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.bold,
              color: NanoStoreTheme.text,
            ),
          ),
          const SizedBox(height: 4),

          if (apiMethods.isNotEmpty)
            ...apiMethods.map((m) {
              final isSel = _payment.selected?.id == m.id;
              final name = m.name;
              final paymentType = m.payment.toLowerCase();

              Color color;
              String char;
              if (name.contains('支付宝') || paymentType.contains('alipay')) {
                color = const Color(0xFF1677FF);
                char = '支';
              } else if (name.contains('微信') || paymentType.contains('wechat') || paymentType.contains('wxpay')) {
                color = const Color(0xFF07C160);
                char = '微';
              } else if (name.contains('银联') || name.contains('银行') || paymentType.contains('union')) {
                color = const Color(0xFFD6403F);
                char = '银';
              } else if (name.contains('余额') || paymentType.contains('balance')) {
                color = const Color(0xFF722ED1);
                char = '余';
              } else if (name.contains('USDT') || name.contains('币') || paymentType.contains('crypto')) {
                color = const Color(0xFF13C2C2);
                char = '币';
              } else if (name.contains('卡') || paymentType.contains('stripe')) {
                color = const Color(0xFF2F54EB);
                char = '卡';
              } else {
                color = const Color(0xFF8A5AF6);
                char = name.isNotEmpty ? name.characters.first : '付';
              }

              String note = '';
              if (name.contains('支付宝') || paymentType.contains('alipay')) {
                note = t.store.cashier.recommended;
              } else {
                final feeVal = double.tryParse(m.handlingFeePercent ?? '');
                if (feeVal != null && feeVal == 0 && (m.handlingFeeFixed == null || m.handlingFeeFixed == 0)) {
                  note = t.store.cashier.freeFee;
                }
              }

              return _buildPaymentOptionItem(
                name: m.name,
                char: char,
                color: color,
                note: note,
                isSelected: isSel,
                onTap: () => _controller.selectMethod(m),
              );
            })
          else if (isMethodsPending)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 18),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: NanoStoreTheme.primaryDeep,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    t.store.cashier.loadingPayMethods,
                    style: const TextStyle(
                      fontSize: 13,
                      color: NanoStoreTheme.textSub,
                    ),
                  ),
                ],
              ),
            )
          else
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      _payment.error != null
                          ? describeError(_payment.error)
                          : t.store.cashier.noPayMethods,
                      style: const TextStyle(
                        fontSize: 13,
                        color: NanoStoreTheme.textSub,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: _payment.loading ? null : _initializePayment,
                    child: Text(t.general.retry),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildPaymentOptionItem({
    required String name,
    required String char,
    required Color color,
    required String note,
    required bool isSelected,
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
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Row(
                  children: [
                    Container(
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
                    Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: color,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        char,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        name,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          color: NanoStoreTheme.text,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              if (note.isNotEmpty) ...[
                const SizedBox(width: 8),
                Text(
                  note,
                  style: const TextStyle(
                    fontSize: 12,
                    color: NanoStoreTheme.textSub,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  /// 底部提交支付按钮
  Widget _buildPayButton(double total, String cs) {
    return SizedBox(
      key: _payButtonKey,
      width: double.infinity,
      height: 52,
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: NanoStoreTheme.btnGradient,
          borderRadius: BorderRadius.circular(999),
          boxShadow: [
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
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(999),
            ),
          ),
          onPressed: _isLoading ? null : _submitPayment,
          child: _isLoading
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                )
              : Text(
                  t.store.cashier.submitPay(
                    amount: '$cs${total.toStringAsFixed(2)}',
                  ),
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
        ),
      ),
    );
  }

  double _resolvePayButtonSnackBarMargin() {
    const double minBottomMargin = 104.0;
    final buttonContext = _payButtonKey.currentContext;
    if (buttonContext == null) return minBottomMargin;

    final buttonBox = buttonContext.findRenderObject() as RenderBox?;
    final scaffoldBox =
        Scaffold.maybeOf(buttonContext)?.context.findRenderObject()
            as RenderBox?;
    if (buttonBox == null ||
        scaffoldBox == null ||
        !buttonBox.hasSize ||
        !scaffoldBox.hasSize) {
      return minBottomMargin;
    }

    final viewPaddingBottom = MediaQuery.viewPaddingOf(buttonContext).bottom;
    final snackBarBaseY = scaffoldBox.size.height - viewPaddingBottom;
    final buttonTopY =
        buttonBox.localToGlobal(Offset.zero, ancestor: scaffoldBox).dy;
    final desiredMargin = snackBarBaseY - (buttonTopY - 16.0);
    final maxSafeMargin = math.max(minBottomMargin, snackBarBaseY - 120.0);
    return desiredMargin.clamp(minBottomMargin, maxSafeMargin);
  }

  void _showCashierSnackBar(String message, {bool isError = false}) {
    showNanoSnackBar(
      context,
      message,
      isError: isError,
      bottomMargin: _resolvePayButtonSnackBarMargin(),
    );
  }

  Future<void> _submitPayment() async {
    if (_payment.methods.isEmpty || !_payment.canPay) {
      _showCashierSnackBar(
        _payment.error != null
            ? describeError(_payment.error)
            : t.store.cashier.noPayMethods,
        isError: true,
      );
      return;
    }

    _showCashierSnackBar(t.store.cashier.submittingRedirect);

    try {
      final uri = await _controller.checkout();
      if (uri != null) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      }
    } catch (e) {
      if (mounted) {
        _showCashierSnackBar(describeError(e), isError: true);
      }
    }
  }

  /// 支付成功弹层（对齐原型 #ok）
  void _showSuccessSheet() {
    _countdownTimer?.cancel();

    final billing = _resolveBillingSnapshot(
      ref.read(globalStoreProvider).uC?.currencySymbol,
    );
    final activePlan = billing.meta;
    final planName = activePlan?.name ?? t.store.currentPlan.defaultName;
    final cycleText = billing.cycle;
    final payTotal = billing.total;
    final sign = billing.cs;

    showModalBottomSheet(
      context: context,
      isDismissible: false,
      enableDrag: false,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        final orderPaymentId = _payment.order?.paymentId;
        Payment? matchedMethod;
        if (orderPaymentId != null) {
          for (final m in _payment.methods) {
            if (m.id == orderPaymentId) {
              matchedMethod = m;
              break;
            }
          }
        }
        matchedMethod ??= _payment.selected;
        final methodName = matchedMethod?.name;

        return Container(
          constraints: BoxConstraints(
            maxWidth: 440,
            maxHeight: MediaQuery.sizeOf(context).height * 0.9,
          ),
          decoration: const BoxDecoration(
            color: NanoStoreTheme.card,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: SafeArea(
            top: false,
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 56,
                    height: 56,
                    decoration: const BoxDecoration(
                      gradient: NanoStoreTheme.btnGradient,
                      shape: BoxShape.circle,
                    ),
                    alignment: Alignment.center,
                    child: const Text(
                      '✓',
                      style: TextStyle(
                        fontSize: 28,
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    t.store.cashier.paySuccess,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: NanoStoreTheme.text,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: NanoStoreTheme.primarySoft,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          t.store.cashier.orderNoLabel(tradeNo: widget.tradeNo),
                          style: const TextStyle(fontSize: 12.5, color: NanoStoreTheme.textSub),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          t.store.cashier.orderedPlan(name: planName, cycle: cycleText),
                          style: const TextStyle(fontSize: 12.5, color: NanoStoreTheme.textSub),
                        ),
                        if (methodName != null) ...[
                          const SizedBox(height: 4),
                          Text(
                            t.store.cashier.payMethodLabel(method: methodName),
                            style: const TextStyle(fontSize: 12.5, color: NanoStoreTheme.textSub),
                          ),
                        ],
                        const SizedBox(height: 4),
                        RichText(
                          text: TextSpan(
                            style: const TextStyle(fontSize: 12.5, color: NanoStoreTheme.textSub),
                            children: [
                              TextSpan(text: t.store.cashier.actualPaidLabel),
                              TextSpan(
                                text: '$sign${payTotal.toStringAsFixed(2)}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: NanoStoreTheme.text,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: NanoStoreTheme.btnGradient,
                        borderRadius: BorderRadius.circular(999),
                        boxShadow: [
                          BoxShadow(
                            color: NanoStoreTheme.primary.withValues(alpha: 0.25),
                            blurRadius: 16,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.transparent,
                          shadowColor: Colors.transparent,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(999),
                          ),
                        ),
                        onPressed: () {
                          Navigator.of(context).pop();
                          context.go('/store');
                        },
                        child: Text(
                          t.store.cashier.backToStore,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
