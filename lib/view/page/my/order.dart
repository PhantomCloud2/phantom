import 'package:flutter/material.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:phantom/data/const.dart';
import 'package:phantom/gen/translations.g.dart';
import 'package:phantom/services/apis/order.dart';
import 'package:phantom/store/providers.dart';
import 'package:phantom/types/order.dart';
import 'package:phantom/view/page/store/payment.dart' as payment;

final orderService = OrderService();

class MyOrder extends ConsumerStatefulWidget {
  const MyOrder({super.key});

  @override
  ConsumerState<MyOrder> createState() => _MyOrderPageState();
}

class _MyOrderPageState extends ConsumerState<MyOrder> {
  List<Order> orders = [];
  bool isLoading = true;
  late TextEditingController _searchController;

  @override
  void initState() {
    super.initState();
    fetchOrders();
    _searchController = TextEditingController();
  }

  Future<void> fetchOrders({String query = ''}) async {
    try {
      final res = await orderService.getOrderList();
      isLoading = true;
      orders = res.data;

      // 根据订单号搜索查询过滤订单
      if (query.isNotEmpty) {
        orders =
            orders.where((order) => order.tradeNo.contains(query)).toList();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.toString()),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
        appBar: AppBar(
          title: Text(t.order.pageTitle),
        ),
        body: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                TextField(
                  controller: _searchController,
                  decoration: InputDecoration(
                    border: const OutlineInputBorder(),
                    labelText: t.general.search,
                    prefixIcon: const Icon(Icons.search),
                    hintText: t.order.searchHint,
                  ),
                  onSubmitted: (value) {
                    fetchOrders(query: value);
                  },
                ),
                const SizedBox(height: 10),
                if (isLoading)
                  const Center(
                    child: Column(
                      children: [
                        SizedBox(height: 50),
                        CircularProgressIndicator(),
                      ],
                    ),
                  )
                else if (orders.isEmpty)
                  Center(child: Text(t.order.noOrders))
                else
                  ...orders.map((order) => _buildOrderList(order))
              ],
            ),
          ),
        ));
  }

  Widget _buildOrderList(Order order) {
    final ThemeData theme = Theme.of(context);
    final store = ref.watch(globalStoreProvider);
    final uC = store.uC;
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 8.0),
      elevation: 0.0,
      child: Column(
        children: [
          ClipRRect(
            borderRadius:
                const BorderRadius.vertical(top: Radius.circular(8)), // 设置圆角半径
            child: Container(
              color: theme.colorScheme.surfaceContainer,
              padding: const EdgeInsets.all(14),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    order.plan.name,
                    style: TextStyle(
                      fontSize: theme.textTheme.titleSmall?.fontSize,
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
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildOrderItem(t.order.info.tradeNo, order.tradeNo, null),
                _buildOrderItem(
                    t.order.info.createTime,
                    DateTime.fromMillisecondsSinceEpoch(
                            (order.createdAt) * 1000)
                        .toString()
                        .split('.')[0],
                    null),
                _buildOrderItem(
                    t.order.info.period, periodText[order.period] ?? '', null),
                // _buildOrderItem(
                //     '流量', '${order.plan.transferEnable.toString()} G', null),
                // _buildOrderItem(
                //     '速率', '${order.plan.speedLimit.toString()} Mbps', null),
                _buildOrderItem(
                    t.order.info.amount,
                    '${(order.totalAmount / 100).toStringAsFixed(2)} ${uC?.currencySymbol}',
                    null),
                _buildOrderItem(
                    t.order.status,
                    orderStatusText[order.status.toString()] ?? '',
                    order.status == 0
                        ? Colors.orange
                        : order.status == 1
                            ? null
                            : order.status == 2
                                ? null
                                : order.status == 3
                                    ? Colors.green
                                    : null),
                const SizedBox(height: 14),
                if (order.status == 0)
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      FilledButton.icon(
                        // style: TextButton.styleFrom(
                        //   foregroundColor:
                        //       theme.colorScheme.error,
                        // ),
                        style: FilledButton.styleFrom(
                          backgroundColor: theme.colorScheme.error,
                        ),
                        onPressed: () => cancelOrder(order.tradeNo),
                        icon: const Icon(Icons.money_off),
                        iconAlignment: IconAlignment.start,
                        label: Text(t.order.cancelOrder),
                      ),
                      FilledButton.icon(
                        onPressed: () {
                          Navigator.push(
                              context,
                              MaterialPageRoute(
                                  builder: (_) => payment.Payment(
                                        tradeNo: order.tradeNo,
                                      ))).then((_) => fetchOrders());
                        },
                        icon: const Icon(Icons.attach_money),
                        label: Text(t.order.pay),
                      ),
                    ],
                  )
              ],
            ),
          )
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

  Future<void> cancelOrder(String orderId) async {
    try {
      await showDialog(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(t.general.warn),
          content: Text(t.order.cancelWarning),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(t.general.cancel),
            ),
            TextButton(
              onPressed: () async {
                await orderService.cancelOrder(orderId);
                Navigator.of(context).pop();
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(t.order.cancelSuccess),
                  ),
                );
                fetchOrders();
              },
              child: Text(t.general.confirm),
            ),
          ],
        ),
      );
    } catch (err) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(err.toString()),
          ),
        );
      }
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }
}
