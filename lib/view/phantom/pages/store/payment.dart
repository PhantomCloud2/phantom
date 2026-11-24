import 'package:phantom/view/shared/presentation/errors.dart';
import 'package:material_ui/material_ui.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:phantom/gen/translations.g.dart';
import 'package:phantom/state/commerce.dart';
import 'package:phantom/state/providers.dart';
import 'package:phantom/models/order.dart' as order;
import 'package:phantom/view/phantom/pages/store/pay_callback.dart';
import 'package:phantom/view/shared/widgets/order_item_row.dart';
import 'package:phantom/view/shared/dialogs/error_dialog.dart';
import 'package:url_launcher/url_launcher.dart';

class Payment extends ConsumerStatefulWidget {
  const Payment({super.key, required this.tradeNo});

  final String tradeNo;

  @override
  ConsumerState<Payment> createState() => _PaymentState();
}

class _PaymentState extends ConsumerState<Payment> {
  PaymentController get _controller =>
      ref.read(paymentControllerProvider(widget.tradeNo));
  PaymentState get _payment => _controller.state;
  bool get isLoading => _payment.loading || _payment.submitting;
  order.Payment? get _selectedPayment => _payment.selected;
  List<order.Payment> get _paymentMethods => _payment.methods;
  double get handingFee => _payment.feeInCents / 100;
  order.Order? get _order => _payment.order;
  ProviderSubscription<PaymentState>? _subscription;
  bool _navigated = false;

  @override
  void initState() {
    super.initState();
    _subscription = ref.listenManual(
      paymentControllerProvider(
        widget.tradeNo,
      ).select((controller) => controller.state),
      (previous, next) {
        if (!mounted ||
            _navigated ||
            next.order == null ||
            next.order!.isPending) {
          return;
        }
        _navigated = true;
        WidgetsBinding.instance.addPostFrameCallback((_) async {
          if (!mounted) return;
          await Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => PayCallback(tradeNo: widget.tradeNo),
            ),
          );
          if (mounted && Navigator.canPop(context)) Navigator.of(context).pop();
        });
      },
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _controller.initialize();
      }
    });
  }

  @override
  void dispose() {
    _subscription?.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(paymentControllerProvider(widget.tradeNo));
    final order = _order;
    return Scaffold(
      bottomNavigationBar: _payment.error == null
          ? null
          : Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(describeError(_payment.error)),
                  TextButton(
                    onPressed: _payment.loading ? null : _controller.initialize,
                    child: Text(t.general.retry),
                  ),
                ],
              ),
            ),
      appBar: AppBar(title: Text(t.order.payment.pageTitle)),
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
                    _buildPayment(context),
                    const SizedBox(height: 8),
                    _buildBtn(context),
                  ],
                ),
              ),
            ),
    );
  }

  Widget _buildPayment(BuildContext context) {
    final ThemeData theme = Theme.of(context);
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
                  (item) => RadioGroup<order.Payment>(
                    groupValue: _selectedPayment,
                    onChanged: (value) {
                      if (isLoading) return;
                      try {
                        _controller.selectMethod(item);
                      } catch (error) {
                        showErrorDialog(context, error: error);
                      }
                    },
                    child: RadioListTile<order.Payment>(
                      title: Text(item.name),
                      value: item,
                      enabled: !isLoading,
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
                OrderItemRow(
                  label: o.plan.name,
                  value:
                      '${o.amountInYuan.toStringAsFixed(2)} ${uC?.currencySymbol}',
                ),
                OrderItemRow(
                  label: t.order.info.balancePay,
                  value:
                      '-${o.balanceAmountInYuan.toStringAsFixed(2)} ${uC?.currencySymbol}',
                  color: Colors.green,
                ),
                OrderItemRow(
                  label: t.order.info.handingFee,
                  value:
                      '+${handingFee.toStringAsFixed(2)} ${uC?.currencySymbol}',
                  color: Colors.red,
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
                      '${(handingFee + o.amountInYuan).toStringAsFixed(2)} ${uC?.currencySymbol}',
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
        onPressed: _payment.canPay ? checkOrder : null,
        style: FilledButton.styleFrom(
          backgroundColor: theme.colorScheme.primary,
        ),
        child: isLoading
            ? SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: theme.colorScheme.onPrimary,
                ),
              )
            : Text(t.order.payment.pay),
      ),
    );
  }

  Future<void> checkOrder() async {
    try {
      final uri = await _controller.checkout();
      if (!mounted) return;
      if (uri != null) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      }
    } catch (error) {
      if (mounted) showErrorDialog(context, error: error);
    }
  }
}
