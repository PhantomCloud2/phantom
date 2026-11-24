import 'package:phantom/view/shared/presentation/errors.dart';
import 'package:phantom/view/shared/presentation/formatters.dart';
import 'package:material_ui/material_ui.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:phantom/gen/translations.g.dart';
import 'package:phantom/state/commerce.dart';
import 'package:phantom/state/providers.dart';
import 'package:phantom/models/order.dart' as order;
import 'package:phantom/view/shared/widgets/order_item_row.dart';

class PayCallback extends ConsumerStatefulWidget {
  const PayCallback({super.key, required this.tradeNo});

  final String tradeNo;

  @override
  ConsumerState<PayCallback> createState() => _PayCallbackState();
}

class _PayCallbackState extends ConsumerState<PayCallback> {
  order.Order? get _order =>
      ref.read(orderDetailControllerProvider(widget.tradeNo)).state.data;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        getOrderDetail();
      }
    });
  }

  Future<void> getOrderDetail() async {
    try {
      await ref.read(orderDetailControllerProvider(widget.tradeNo)).refresh();
    } catch (e) {
      if (mounted) {
        showDialog(
          context: context,
          builder: (context) => AlertDialog(
            title: Text(t.order.getOrderFailed),
            content: Text(describeError(e)),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(orderDetailControllerProvider(widget.tradeNo));
    final order = _order;
    return Scaffold(
      appBar: AppBar(
        title: Text(
          order != null
              ? t.order.callback.status(
                  status: order.isCancelled
                      ? t.order.callback.cancelled
                      : t.order.callback.completed,
                )
              : t.order.detail,
        ),
      ),
      body: order == null
          ? const Center(
              child: Padding(
                padding: EdgeInsets.all(32.0),
                child: CircularProgressIndicator(),
              ),
            )
          : SingleChildScrollView(
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    _buildOrderInfo(context, order),
                    _buildBtn(context),
                  ],
                ),
              ),
            ),
    );
  }

  Widget _buildOrderInfo(BuildContext context, order.Order o) {
    final ThemeData theme = Theme.of(context);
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
                OrderItemRow(label: t.order.info.tradeNo, value: o.tradeNo),
                OrderItemRow(
                  label: t.order.info.createTime,
                  value: o.formattedCreatedAt,
                ),
                OrderItemRow(label: t.order.info.period, value: o.periodLabel),
                OrderItemRow(
                  label: t.order.info.traffic,
                  value: '${o.plan.transferEnable.toString()} G',
                ),
                OrderItemRow(
                  label: t.order.info.speed,
                  value: (o.plan.speedLimit ?? 0) > 0
                      ? '${o.plan.speedLimit.toString()} Mbps'
                      : t.store.unlimited,
                ),
                OrderItemRow(
                  label: t.order.info.amount,
                  value:
                      '${o.amountInYuan.toStringAsFixed(2)} ${uC?.currencySymbol}',
                ),
                const Divider(),
                Row(
                  children: [
                    Text(
                      t.order.create.total,
                      style: TextStyle(
                        fontSize: theme.textTheme.bodyMedium?.fontSize,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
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
                        fontSize: theme.textTheme.displaySmall?.fontSize,
                      ),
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
