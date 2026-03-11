import 'dart:async';
import 'package:flutter/material.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:phantom/gen/translations.g.dart';
import 'package:phantom/services/apis/order.dart';
import 'package:phantom/store/providers.dart';
import 'package:phantom/types/order.dart' as order;
import 'package:phantom/types/plan.dart';
import 'package:phantom/view/page/store/pay_callback.dart';
import 'package:url_launcher/url_launcher.dart';

final orderService = OrderService();

class Payment extends ConsumerStatefulWidget {
  const Payment({super.key, required this.tradeNo});

  final String tradeNo;

  @override
  ConsumerState<Payment> createState() => _PaymentState();
}

class _PaymentState extends ConsumerState<Payment> {
  bool isLoading = true;
  order.Payment _selectedPayment = order.Payment(
      id: 0,
      name: '',
      payment: '',
      handlingFeeFixed: 0,
      handlingFeePercent: '0');
  List<order.Payment> _paymentMethods = [];
  Timer? _timer;

  double handingFee = 0;

  order.Order _order = order.Order(
    planId: 0,
    type: 0,
    period: '',
    tradeNo: '',
    totalAmount: 0,
    status: 0,
    commissionStatus: 0,
    commissionBalance: 0,
    createdAt: 0,
    updatedAt: 0,
    plan: Plan(
      id: 0,
      name: '',
      groupId: 0,
      transferEnable: 0,
      show: 0,
      sort: 0,
      renew: 0,
      content: '',
      resetTrafficMethod: 0,
      createdAt: 0,
      updatedAt: 0,
    ),
  );

  @override
  void initState() {
    super.initState();
    getPaymentMethods();
    startOrderDetailTimer();
  }

  @override
  void didChangeDependencies() async {
    super.didChangeDependencies();
    await getOrderDetail();
  }

  Future<void> getOrderDetail() async {
    try {
      final res = await orderService.getOrderDetail(widget.tradeNo);
      setState(() {
        _order = res.data;
      });

      // Recalculate handling fee once order detail arrives and a payment method is selected.
      if (_selectedPayment.id != 0) {
        calculateHandingFee();
      }

      if (res.data.status != 0) {
        _timer?.cancel();
        if (mounted) {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => PayCallback(
                tradeNo: widget.tradeNo,
              ),
            ),
          ).then((_) => Navigator.of(context).pop());
        }
      }
    } catch (e) {
      if (mounted) {
        showDialog(
          context: context,
          builder: (context) => AlertDialog(
            title: Text(t.order.getOrderFailed),
            content: Text(e.toString()),
          ),
        );
      }
    }
  }

  Future<void> getPaymentMethods() async {
    try {
      isLoading = true;
      final res = await orderService.getPaymentMethod();
      setState(() {
        _selectedPayment = res.data[0];
        _paymentMethods = (res.data);
      });

      // Initialize handling fee based on first payment method and current order info.
      if (_order.totalAmount > 0) {
        calculateHandingFee();
      }
    } catch (e) {
      if (mounted) {
        showDialog(
          context: context,
          builder: (context) => AlertDialog(
            title: Text(t.order.payment.getPaymentFailed),
            content: Text(e.toString()),
          ),
        );
      }
    } finally {
      setState(() {
        isLoading = false;
      });
    }
  }

  calculateHandingFee() {
    final o = _order;
    final p = _selectedPayment;
    var fixed = (p.handlingFeeFixed ?? 0) / 100;
    var percent = double.parse(p.handlingFeePercent ?? '0') / 100;
    var total = o.totalAmount / 100;

    setState(() {
      handingFee = (fixed + total * percent);
    });
  }

  void startOrderDetailTimer() {
    _timer = Timer.periodic(const Duration(seconds: 3), (timer) async {
      final res = await orderService.getOrderDetail(widget.tradeNo);

      if (res.data.status != 0) {
        _timer?.cancel();
        if (mounted) {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => PayCallback(
                tradeNo: widget.tradeNo,
              ),
            ),
          ).then((_) =>
              Navigator.canPop(context) ? Navigator.of(context).pop() : null);
        }
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
        appBar: AppBar(
          title: Text(t.order.payment.pageTitle),
        ),
        body: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _buildOrderInfo(context),
                _buildPayment(context),
                const SizedBox(
                  height: 8,
                ),
                _buildBtn(context),
              ],
            ),
          ),
        ));
  }

  Widget _buildPayment(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 8),
      elevation: 0.0,
      child: Column(
        children: [
          ClipRRect(
            borderRadius:
                const BorderRadius.vertical(top: Radius.circular(8)), // 设置圆角半径
            child: Container(
              color: theme.colorScheme.surfaceContainer,
              padding: const EdgeInsets.all(18),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    t.order.payment.payment,
                    style: TextStyle(
                      fontSize: theme.textTheme.titleMedium?.fontSize,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4.0),
            child: Column(
              children: [
                ..._paymentMethods.map(
                  (item) => RadioListTile(
                    title: Text(item.name),
                    value: item,
                    groupValue: _selectedPayment,
                    onChanged: (value) {
                      setState(() {
                        _selectedPayment = item;
                      });
                      calculateHandingFee();
                    },
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildOrderInfo(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final o = _order;
    final store = ref.watch(globalStoreProvider);
    final uC = store.uC;
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 8),
      elevation: 0.0,
      child: Column(
        children: [
          ClipRRect(
            borderRadius:
                const BorderRadius.vertical(top: Radius.circular(8)), // 设置圆角半径
            child: Container(
              color: theme.colorScheme.surfaceContainer,
              padding: const EdgeInsets.all(18),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    t.order.detail,
                    style: TextStyle(
                      fontSize: theme.textTheme.titleMedium?.fontSize,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(14.0),
            child: Column(
              children: [
                // const Divider(),
                // _buildOrderItem('订单号', o.tradeNo, null),

                _buildOrderItem(
                    o.plan.name,
                    '${(o.totalAmount / 100).toStringAsFixed(2)} ${uC?.currencySymbol}',
                    null),

                _buildOrderItem(
                    t.order.info.balancePay,
                    '-${((o.balanceAmount ?? 0) / 100).toStringAsFixed(2)} ${uC?.currencySymbol}',
                    Colors.green),

                _buildOrderItem(
                    t.order.info.handingFee,
                    '+${handingFee.toStringAsFixed(2)} ${uC?.currencySymbol}',
                    Colors.red),
                const Divider(),
                Row(
                  children: [
                    Text(t.order.create.total,
                        style: TextStyle(
                          fontSize: theme.textTheme.bodyMedium?.fontSize,
                          fontWeight: FontWeight.w600,
                        )),
                    const Spacer(),
                  ],
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    const Spacer(),
                    Text(
                        '${(handingFee + (o.totalAmount / 100)).toStringAsFixed(2)} ${uC?.currencySymbol}',
                        style: TextStyle(
                            color: theme.colorScheme.primary,
                            fontSize: theme.textTheme.displaySmall?.fontSize)),
                  ],
                ),

                // _buildOrderItem('状态', o.status.toString(), null),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildOrderItem(String label, String value, Color? color) {
    final ThemeData theme = Theme.of(context);
    return Row(
      children: [
        Text(
          label,
          style: const TextStyle(fontWeight: FontWeight.w500),
        ),
        const Spacer(),
        Text(
          value,
          style: TextStyle(color: color ?? theme.colorScheme.outline),
        )
      ],
    );
  }

  Widget _buildBtn(BuildContext context) {
    final theme = Theme.of(context);
    return SizedBox(
      width: double.infinity,
      height: 40,
      child: FilledButton(
        onPressed: () async {
          await checkOrder();
        },
        style: FilledButton.styleFrom(
          backgroundColor: theme.colorScheme.primary,
        ),
        child: isLoading
            ? SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(
                    strokeWidth: 2, color: theme.colorScheme.onPrimary),
              )
            : Text(t.order.payment.pay),
      ),
    );
  }

  Future checkOrder() async {
    try {
      setState(() {
        isLoading = true;
      });
      // await Future.delayed(const Duration(seconds: 3));
      final res =
          await orderService.checkOrder(widget.tradeNo, _selectedPayment.id);
      // debugPrint(res.data);
      if (res.data is String) {
        await launchUrl(Uri.parse(res.data),
            mode: LaunchMode.externalApplication);
      }
    } catch (e) {
      if (mounted) {
        showDialog(
          context: context,
          builder: (BuildContext context) {
            return AlertDialog(
              title: Text(t.general.error),
              content: Text(e.toString()),
              actions: <Widget>[
                TextButton(
                  child: Text(t.general.confirm),
                  onPressed: () {
                    Navigator.of(context).pop();
                  },
                ),
              ],
            );
          },
        );
      }
    } finally {
      setState(() {
        isLoading = false;
      });
    }
  }
}
