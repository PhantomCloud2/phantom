import 'package:flutter/material.dart';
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
    // return Text('使用优惠码。当前总价：${widget.totalPrice}');
    // return Column(
    //   children: [
    // Text('使用优惠码。当前总价：${widget.totalPrice}'),
    // const SizedBox(height: 16),
    // ElevatedButton(
    //   onPressed: () {
    //     widget.onUpdateTotalPrice(widget.totalPrice + 1); // 直接传递新的总价
    //   },
    //   child: const Text('增加总价'),
    // ),
    //   ],
    // );
    final ThemeData theme = Theme.of(context);
    // final store = Provider.of<GlobalStore>(context);
    // final uC = store.uC;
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
                    '使用优惠码',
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
                    decoration: const InputDecoration(
                      labelText: '优惠券代码',
                      hintText: '请输入有效的优惠券代码',
                      border: OutlineInputBorder(),
                      prefixIcon: Icon(Icons.verified_outlined),
                    ),
                    validator: (value) {
                      if (value == null || value.isEmpty) {
                        return '请输入优惠券代码';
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
                          : const Text('验证'),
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
              title: const Text('错误'),
              content: Text(e.toString()),
              actions: <Widget>[
                TextButton(
                  child: const Text('确定'),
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
