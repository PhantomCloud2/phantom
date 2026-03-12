import 'package:flutter/material.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:phantom/data/const.dart';
import 'package:phantom/gen/translations.g.dart';
import 'package:phantom/services/apis/user.dart';
import 'package:phantom/store/providers.dart';
import 'package:phantom/types/plan.dart';
import 'package:phantom/utils/index.dart';
import 'package:phantom/view/page/my/order.dart';
import 'package:phantom/view/page/store/index.dart';
import 'package:phantom/view/page/store/payment.dart';
import 'package:phantom/view/page/store/widget/use_coupon.dart';

final userService = UserService();

class CreateOrder extends ConsumerStatefulWidget {
  const CreateOrder({super.key, required this.plan});
  final Plan plan;

  @override
  ConsumerState<CreateOrder> createState() => _CreateOrderState();
}

class _CreateOrderState extends ConsumerState<CreateOrder> {
  bool _isLoading = false;
  late String _selectedPeriod;
  dynamic totalPrice = 0;
  double periodPrice = 0;
  final List<String> allowedPeriod = [];
  Map<String, dynamic> discount = {
    'has': false,
    'type': 1,
    'name': '',
    'code': '',
    'value': 0,
    'couponValue': 0,
    'limit': [],
  };

  @override
  void initState() {
    super.initState();
    _selectedPeriod = getFirstPrice(widget.plan)[0]['period'];
    periodPrice = getFirstPrice(widget.plan)[0]['price'] / 100;
    totalPrice = getFirstPrice(widget.plan)[0]['price'] / 100;
  }

  @override
  Widget build(BuildContext context) {
    // debugPrint(widget.period);
    final p = widget.plan;
    return Scaffold(
        appBar: AppBar(
          title: Text(t.order.create.pageTitle),
        ),
        body: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                payPeriod(context),
                UseCoupon(periodPrice, p.id, useCoupon),
                _buildPrice(context),
              ],
            ),
          ),
        ));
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
            borderRadius:
                const BorderRadius.vertical(top: Radius.circular(8)), // 设置圆角半径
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
                ...filterPeriod(widget.plan).map((item) => RadioListTile(
                      value: item['value'],
                      title: Row(
                        children: [
                          Text(item['label'] ?? ''),
                          const Spacer(),
                          Text(
                            '${(widget.plan.toJson()[item['value']] / 100).toStringAsFixed(2)} ${uC?.currencySymbol}',
                            style: TextStyle(color: theme.colorScheme.primary),
                          ),
                        ],
                      ),
                      groupValue: _selectedPeriod,
                      onChanged: (value) {
                        setState(() {
                          _selectedPeriod = item['value'];
                          periodPrice =
                              (widget.plan.toJson()[item['value']] / 100);
                          updateTotalPrice();
                          // debugPrint(
                          //     "已选择： ${widget.plan.toJson()[item['value']] / 100}   item value: ${item['value']}");
                        });
                      },
                    ))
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
                      Text(t.order.create.name,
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
                      Text(p.name),
                      const Spacer(),
                      Text(
                          '${periodPrice.toStringAsFixed(2)} ${uC?.currencySymbol}'),
                    ],
                  ),
                  const Divider(),
                  if (discount['has']) ...[
                    Row(
                      children: [
                        Text(t.order.create.discount,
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
                        Text(discount['name']),
                        const Spacer(),
                        Text(
                            '- ${discount['value'].toStringAsFixed(2)} ${uC?.currencySymbol}',
                            style: const TextStyle(color: Colors.lightGreen)),
                      ],
                    ),
                    const Divider(),
                  ],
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
                          '${totalPrice.toStringAsFixed(2)} ${uC?.currencySymbol}',
                          style: TextStyle(
                              color: theme.colorScheme.primary,
                              fontSize:
                                  theme.textTheme.displaySmall?.fontSize)),
                    ],
                  ),
                  const Divider(),
                  const SizedBox(height: 4),
                  SizedBox(
                    width: double.infinity,
                    height: 40,
                    child: FilledButton(
                      onPressed: () async {
                        await _submit();
                      },
                      child: _isLoading
                          ? SizedBox(
                              width: 24,
                              height: 24,
                              child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: theme.colorScheme.onSecondary),
                            )
                          : Text(t.order.create.orderNow),
                    ),
                  ),
                ],
              )),
        ],
      ),
    );
  }

  void useCoupon(Coupon coupon) {
    // 弹出Snackbar

    setState(() {
      final periods = filterPeriod(widget.plan).map((e) {
        return e['value'];
      });
      if ((coupon.limitPeriod ?? []).isNotEmpty) {
        setState(() {
          allowedPeriod.clear();
        });
        discount['limit'] = coupon.limitPeriod;
        coupon.limitPeriod?.forEach((item) {
          if (periods.contains(item)) {
            setState(() {
              allowedPeriod.add(item);
            });
          }
        });
      }

      if ((coupon.limitPeriod ?? []).isNotEmpty && allowedPeriod.isEmpty) {
        showDialog(
          context: context,
          builder: (BuildContext context) {
            return AlertDialog(
              title: Text(t.general.error),
              content: Text(t.order.coupon.noCycles),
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
        return;
      }

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(t.order.coupon.ok)),
      );

      discount['has'] = true;
      discount['name'] = coupon.name;
      discount['type'] = coupon.type;
      discount['code'] = coupon.code;
      discount['couponValue'] = coupon.value;
      // discount['value'] = coupon.type == 2
      //     ? (periodPrice * (coupon.value / 100))
      //     : (coupon.value / 100);

      setState(() {
        _selectedPeriod =
            allowedPeriod.isEmpty ? _selectedPeriod : allowedPeriod.first;
        periodPrice = widget.plan.toJson()[_selectedPeriod] / 100;
      });
      updateTotalPrice();
    });
  }

  void updateTotalPrice() {
    // debugPrint('periodPrice: $periodPrice, discount: ${discount['value']}');

    setState(() {
      discount['value'] = discount['type'] == 2
          ? (periodPrice * (discount['couponValue'] / 100))
          : (discount['couponValue'] / 100);
      totalPrice = (periodPrice - discount['value']);
    });
  }

  Future<void> _submit() async {
    setState(() {
      _isLoading = true;
    });
    final store = ref.read(globalStoreProvider);
    final u = store.userInfo;
    if (u?.planId != 1) {
      await Future.delayed(const Duration(seconds: 2));
    }

    try {
      final res = await planService.createOrder(
          widget.plan.id, _selectedPeriod, discount['code']);
      Navigator.push(
          context,
          MaterialPageRoute(
              builder: (_) => Payment(
                    tradeNo: res.data,
                  ))).then((_) => Navigator.of(context).pop());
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
      showDialog(
        context: context,
        builder: (BuildContext context) {
          return AlertDialog(
            title: Text(t.general.tips),
            content: Text(e.toString()),
            actions: <Widget>[
              TextButton(
                child: Text(t.order.checkout),
                onPressed: () {
                  Navigator.push(context,
                          MaterialPageRoute(builder: (_) => const MyOrder()))
                      .then((_) => Navigator.of(context).pop());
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
      // store.showAlert(context, e.toString());
      // ScaffoldMessenger.of(context).showSnackBar(
      //   SnackBar(
      //     content: Text(e.toString()),
      //   ),
      // );
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

  // 付款周期过滤
  List<Map<String, dynamic>> filterPeriod(Plan plan) {
    if (allowedPeriod.isNotEmpty) {
      return allowedPeriod.map((item) {
        return {
          'label': periodText[item],
          'value': item,
        };
      }).toList();
    }

    final keys = periodText.keys.where((item) {
      final value = (plan as dynamic).toJson()[item];
      return value != null && value != 0; // 排除null和0值
    }).toList();

    return keys.map((item) {
      return {
        'label': periodText[item],
        'value': item,
      };
    }).toList();
  }

  @override
  void dispose() {
    super.dispose();
  }
}
