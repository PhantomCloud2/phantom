import 'package:material_ui/material_ui.dart';
import 'package:phantom/gen/translations.g.dart';
import 'package:phantom/view/shared/dialogs/error_dialog.dart';

class UseCoupon extends StatefulWidget {
  const UseCoupon({required this.onApply, super.key});
  final Future<void> Function(String) onApply;
  @override
  State<UseCoupon> createState() => _UseCouponState();
}

class _UseCouponState extends State<UseCoupon> {
  final _formKey = GlobalKey<FormState>();
  final _couponController = TextEditingController();
  bool _isLoading = false;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);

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
                    t.order.coupon.title,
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
            child: Form(
              key: _formKey,
              child: Column(
                children: [
                  TextFormField(
                    controller: _couponController,
                    decoration: InputDecoration(
                      labelText: t.order.coupon.name,
                      hintText: t.order.coupon.placeholder,
                      border: const OutlineInputBorder(),
                      prefixIcon: const Icon(Icons.verified_outlined),
                    ),
                    validator: (value) {
                      if (value == null || value.isEmpty) {
                        return t.order.coupon.placeholder;
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    height: 40,
                    child: FilledButton(
                      onPressed: () async {
                        await _checkCoupon();
                      },
                      style: FilledButton.styleFrom(
                        backgroundColor: theme.colorScheme.secondary,
                      ),
                      child: _isLoading
                          ? SizedBox(
                              width: 24,
                              height: 24,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: theme.colorScheme.onSecondary,
                              ),
                            )
                          : Text(t.order.coupon.verify),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _couponController.dispose();
    super.dispose();
  }

  Future<void> _checkCoupon() async {
    if (_isLoading || !_formKey.currentState!.validate()) return;
    try {
      setState(() {
        _isLoading = true;
      });
      await widget.onApply(_couponController.text);
      if (!mounted) return;
      _couponController.clear();
    } catch (e) {
      if (mounted) {
        showErrorDialog(context, error: e);
      }
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }
}
