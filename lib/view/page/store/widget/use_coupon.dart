import 'package:flutter/material.dart';
import 'package:phantom/gen/translations.g.dart';
import 'package:phantom/view/page/store/index.dart';

class UseCoupon extends StatefulWidget {
  const UseCoupon(
    this.totalPrice,
    this.planId,
    this.onUpdateTotalPrice, {
    super.key,
  });

  final dynamic totalPrice;
  final Function onUpdateTotalPrice;
  final int planId;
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
                                  color: theme.colorScheme.onSecondary),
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

  Future<void> _checkCoupon() async {
    try {
      setState(() {
        _isLoading = true;
      });
      final res =
          await planService.getDiscount(_couponController.text, widget.planId);
      // debugPrint(res.data.toJson());
      widget.onUpdateTotalPrice(res.data);
      _couponController.clear();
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
        _isLoading = false;
      });
    }
  }
}
