import 'package:phantom/view/shared/presentation/errors.dart';
import 'package:phantom/view/shared/presentation/formatters.dart';
import 'package:material_ui/material_ui.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:phantom/gen/translations.g.dart';
import 'package:phantom/state/commerce.dart';
import 'package:phantom/state/providers.dart';
import 'package:phantom/models/order.dart';
import 'package:phantom/view/phantom/pages/store/payment.dart' as payment;
import 'package:phantom/view/shared/widgets/order_item_row.dart';

extension OrderStatusUI on OrderStatus {
  String get label {
    switch (this) {
      case OrderStatus.pending:
        return t.order.orderStatusText.s0;
      case OrderStatus.processing:
        return t.order.orderStatusText.s1;
      case OrderStatus.cancelled:
        return t.order.orderStatusText.s2;
      case OrderStatus.completed:
        return t.order.orderStatusText.s3;
      case OrderStatus.discounted:
        return t.order.orderStatusText.s4;
      case OrderStatus.unknown:
        return '';
    }
  }

  Color? get color {
    switch (this) {
      case OrderStatus.pending:
        return Colors.orange;
      case OrderStatus.completed:
        return Colors.green;
      default:
        return null;
    }
  }
}

class MyOrder extends ConsumerStatefulWidget {
  const MyOrder({super.key});

  @override
  ConsumerState<MyOrder> createState() => _MyOrderPageState();
}

class _MyOrderPageState extends ConsumerState<MyOrder> {
  String _query = '';
  List<Order> get orders =>
      ref.read(orderListControllerProvider).search(_query);
  bool get isLoading => ref.read(orderListControllerProvider).state.loading;
  late TextEditingController _searchController;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        fetchOrders();
      }
    });
    _searchController = TextEditingController();
  }

  Future<void> fetchOrders({String query = ''}) async {
    setState(() => _query = query);
    try {
      await ref.read(orderListControllerProvider).refresh();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(describeError(error))));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(orderListControllerProvider);
    return Scaffold(
      appBar: AppBar(title: Text(t.order.pageTitle)),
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
                ...orders.map((order) => _buildOrderList(order)),
            ],
          ),
        ),
      ),
    );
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
            borderRadius: const BorderRadius.vertical(
              top: Radius.circular(8),
            ), // 设置圆角半径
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
                OrderItemRow(label: t.order.info.tradeNo, value: order.tradeNo),
                OrderItemRow(
                  label: t.order.info.createTime,
                  value: order.formattedCreatedAt,
                ),
                OrderItemRow(
                  label: t.order.info.period,
                  value: order.periodLabel,
                ),
                OrderItemRow(
                  label: t.order.info.amount,
                  value:
                      '${order.amountInYuan.toStringAsFixed(2)} ${uC?.currencySymbol}',
                ),
                OrderItemRow(
                  label: t.order.status,
                  value: order.orderStatus.label,
                  color: order.orderStatus.color,
                ),
                const SizedBox(height: 14),
                if (order.isPending)
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      FilledButton.icon(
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
                              builder: (_) =>
                                  payment.Payment(tradeNo: order.tradeNo),
                            ),
                          ).then((_) => fetchOrders());
                        },
                        icon: const Icon(Icons.attach_money),
                        label: Text(t.order.pay),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ],
      ),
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
                await ref.read(orderListControllerProvider).cancel(orderId);
                if (!context.mounted) return;
                Navigator.of(context).pop();
                ScaffoldMessenger.of(
                  context,
                ).showSnackBar(SnackBar(content: Text(t.order.cancelSuccess)));
              },
              child: Text(t.general.confirm),
            ),
          ],
        ),
      );
    } catch (err) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(describeError(err))));
      }
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }
}
