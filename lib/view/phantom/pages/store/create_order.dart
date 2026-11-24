import 'package:phantom/view/shared/presentation/errors.dart';
import 'package:phantom/view/shared/presentation/formatters.dart';
import 'package:material_ui/material_ui.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:phantom/gen/translations.g.dart';
import 'package:phantom/state/commerce.dart';
import 'package:phantom/state/providers.dart';
import 'package:phantom/models/plan.dart';
import 'package:phantom/view/phantom/pages/my/order.dart';
import 'package:phantom/view/phantom/pages/store/payment.dart';
import 'package:phantom/view/phantom/pages/store/widget/use_coupon.dart';

class CreateOrder extends ConsumerStatefulWidget {
  const CreateOrder({super.key, required this.plan});
  final Plan plan;

  @override
  ConsumerState<CreateOrder> createState() => _CreateOrderState();
}

class _CreateOrderState extends ConsumerState<CreateOrder> {
  CheckoutController get _controller =>
      ref.read(checkoutControllerProvider(widget.plan));
  CheckoutState get _checkout => _controller.state;
  bool get _isLoading => _checkout.creating || _checkout.applyingCoupon;
  String get _selectedPeriod => _checkout.period;
  double get totalPrice => _checkout.total / 100;
  double get periodPrice => _checkout.subtotal / 100;

  @override
  Widget build(BuildContext context) {
    ref.watch(checkoutControllerProvider(widget.plan));
    return Scaffold(
      appBar: AppBar(title: Text(t.order.create.pageTitle)),
      body: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              payPeriod(context),
              UseCoupon(onApply: useCoupon),
              _buildPrice(context),
            ],
          ),
        ),
      ),
    );
  }

  Widget payPeriod(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final store = ref.watch(globalStoreProvider);
    final uC = store.uC;
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 8),
      elevation: 0.0,
      child: Column(
        children: [
          ClipRRect(
            borderRadius: const BorderRadius.vertical(
              top: Radius.circular(8),
            ), // 设置圆角半径
            child: Container(
              color: theme.colorScheme.surfaceContainer,
              padding: const EdgeInsets.all(18),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    t.order.create.py,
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
                ...filterPeriod(widget.plan).map(
                  (item) => RadioGroup<String>(
                    groupValue: _selectedPeriod,
                    onChanged: (value) {
                      if (_isLoading || value == null) return;
                      _controller.selectPeriod(value);
                    },
                    child: RadioListTile<String>(
                      value: item.periodKey,
                      enabled: !_isLoading,
                      title: Row(
                        children: [
                          Text(item.label),
                          const Spacer(),
                          Text(
                            '${item.priceInYuan.toStringAsFixed(2)} ${uC?.currencySymbol}',
                            style: TextStyle(color: theme.colorScheme.primary),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPrice(BuildContext context) {
    final p = widget.plan;
    final store = ref.watch(globalStoreProvider);
    final uC = store.uC;
    final theme = Theme.of(context);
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
                    t.order.create.oTotal,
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
            padding: const EdgeInsets.all(18.0),
            child: Column(
              children: [
                Row(
                  children: [
                    Text(
                      t.order.create.name,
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
                    Text(p.name),
                    const Spacer(),
                    Text(
                      '${periodPrice.toStringAsFixed(2)} ${uC?.currencySymbol}',
                    ),
                  ],
                ),
                const Divider(),
                if (_checkout.coupon != null) ...[
                  Row(
                    children: [
                      Text(
                        t.order.create.discount,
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
                      Text(_checkout.coupon!.name),
                      const Spacer(),
                      Text(
                        '- ${(_checkout.discount / 100).toStringAsFixed(2)} ${uC?.currencySymbol}',
                        style: const TextStyle(color: Colors.lightGreen),
                      ),
                    ],
                  ),
                  const Divider(),
                ],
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
                      '${totalPrice.toStringAsFixed(2)} ${uC?.currencySymbol}',
                      style: TextStyle(
                        color: theme.colorScheme.primary,
                        fontSize: theme.textTheme.displaySmall?.fontSize,
                      ),
                    ),
                  ],
                ),
                const Divider(),
                const SizedBox(height: 4),
                SizedBox(
                  width: double.infinity,
                  height: 40,
                  child: FilledButton(
                    onPressed: _isLoading ? null : _submit,
                    child: _isLoading
                        ? SizedBox(
                            width: 24,
                            height: 24,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: theme.colorScheme.onSecondary,
                            ),
                          )
                        : Text(t.order.create.orderNow),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> useCoupon(String code) async {
    await _controller.applyCoupon(code);
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(t.order.coupon.ok)));
  }

  Future<void> _submit() async {
    try {
      final tradeNo = await _controller.submit();
      if (!mounted) return;
      final navigator = Navigator.of(context);
      navigator
          .push(MaterialPageRoute(builder: (_) => Payment(tradeNo: tradeNo)))
          .then((_) => navigator.pop());
      // showDialog(
      //   // ignore: use_build_context_synchronously
      //   context: context,
      //   builder: (BuildContext context) {
      //     return AlertDialog(
      //       title: const Text('下单成功'),
      //       content: const Text('下单成功，请前往支付'),
      //       actions: <Widget>[
      //         TextButton(
      //           child: const Text('确定'),
      //           onPressed: () {
      //             if (!mounted) return;

      //           },
      //         ),
      //       ],
      //     );
      //   },
      // ).then((_) {
      //   Navigator.of(context).pop();
      // });
    } catch (e) {
      if (!mounted) return;
      showDialog(
        context: context,
        builder: (BuildContext context) {
          return AlertDialog(
            title: Text(t.general.tips),
            content: Text(describeError(e)),
            actions: <Widget>[
              TextButton(
                child: Text(t.order.checkout),
                onPressed: () {
                  final navigator = Navigator.of(context);
                  navigator
                      .push(MaterialPageRoute(builder: (_) => const MyOrder()))
                      .then((_) => navigator.pop());
                },
              ),
              TextButton(
                child: Text(t.general.confirm),
                onPressed: () {
                  Navigator.of(context).pop(); // 关闭弹窗
                },
              ),
            ],
          );
        },
      );
      // showErrorDialog(context, message: context, describeError(e));
      // ScaffoldMessenger.of(context).showSnackBar(
      //   SnackBar(
      //     content: Text(describeError(e)),
      //   ),
      // );
    }
  }

  // 付款周期过滤
  List<PlanPriceItem> filterPeriod(Plan plan) => _checkout.prices;

  @override
  void dispose() {
    super.dispose();
  }
}
