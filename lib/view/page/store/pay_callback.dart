import 'dart:async';
import 'package:flutter/material.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:phantom/data/const.dart';
import 'package:phantom/gen/translations.g.dart';
import 'package:phantom/services/apis/order.dart';
import 'package:phantom/store/providers.dart';
import 'package:phantom/types/order.dart' as order;
import 'package:phantom/types/plan.dart';

final orderService = OrderService();

class PayCallback extends ConsumerStatefulWidget {
  const PayCallback({super.key, required this.tradeNo});

  final String tradeNo;

  @override
  ConsumerState<PayCallback> createState() => _PayCallbackState();
}

class _PayCallbackState extends ConsumerState<PayCallback> {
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

  @override
  void dispose() {
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
        appBar: AppBar(
          title: Text(t.order.callback.status(
              status: _order.status == 2
                  ? t.order.callback.cancelled
                  : t.order.callback.completed)),
        ),
        body: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [_buildOrderInfo(context), _buildBtn(context)],
            ),
          ),
        ));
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
            borderRadius: const BorderRadius.vertical(top: Radius.circular(8)),
            child: Container(
              color: theme.colorScheme.surfaceContainer,
              padding: const EdgeInsets.all(18),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    o.plan.name,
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
                _buildOrderItem(t.order.info.tradeNo, o.tradeNo, null),
                _buildOrderItem(
                    t.order.info.createTime,
                    DateTime.fromMillisecondsSinceEpoch((o.createdAt) * 1000)
                        .toString()
                        .split('.')[0],
                    null),
                _buildOrderItem(
                    t.order.info.period, periodText[o.period] ?? '', null),
                _buildOrderItem(t.order.info.traffic,
                    '${o.plan.transferEnable.toString()} G', null),
                _buildOrderItem(
                    t.order.info.speed,
                    (o.plan.speedLimit ?? 0) > 0
                        ? '${o.plan.speedLimit.toString()} Mbps'
                        : t.store.unlimited,
                    null),
                _buildOrderItem(
                    t.order.info.amount,
                    '${(o.totalAmount / 100).toStringAsFixed(2)} ${uC?.currencySymbol}',
                    null),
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
                        '${((o.totalAmount / 100)).toStringAsFixed(2)} ${uC?.currencySymbol}',
                        style: TextStyle(
                            color: theme.colorScheme.primary,
                            fontSize: theme.textTheme.displaySmall?.fontSize)),
                  ],
                ),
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
        onPressed: () {
          Navigator.of(context).pop();
        },
        style: FilledButton.styleFrom(
          backgroundColor: theme.colorScheme.primary,
        ),
        child: Text(t.general.back),
      ),
    );
  }
}
