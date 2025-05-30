import 'package:flutter/material.dart';
import 'package:phantom/services/apis/invite.dart';
import 'package:phantom/view/page/my/ticket/index.dart';
import 'package:provider/provider.dart';
import 'package:phantom/store/index.dart';

class WithdrawDialog extends StatefulWidget {
  final double availableBalance;

  const WithdrawDialog({super.key, required this.availableBalance});

  @override
  State<WithdrawDialog> createState() => _WithdrawDialogState();
}

class _WithdrawDialogState extends State<WithdrawDialog> {
  final _formKey = GlobalKey<FormState>();
  final TextEditingController _amountController = TextEditingController();
  final TextEditingController _accountController = TextEditingController();
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _defaultController = TextEditingController();
  bool transLoading = false;
  String? wMethod;

  @override
  void dispose() {
    _amountController.dispose();
    _accountController.dispose();
    _nameController.dispose();
    _defaultController.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _amountController.text = widget.availableBalance.toString();
  }

  List<Widget>? _getForm(String type) {
    Map<String, List<Widget>> a = {
      '支付宝': <Widget>[
        TextFormField(
          controller: _accountController,
          keyboardType: TextInputType.text,
          decoration: const InputDecoration(
            labelText: '支付宝账号',
            border: OutlineInputBorder(),
          ),
          validator: (value) {
            if (value == null || value.isEmpty) {
              return '请输入支付宝账号';
            }
            return null;
          },
        ),
        const SizedBox(height: 16),
        TextFormField(
          controller: _nameController,
          keyboardType: TextInputType.text,
          decoration: const InputDecoration(
            labelText: '收款人姓名',
            border: OutlineInputBorder(),
          ),
          validator: (value) {
            if (value == null || value.isEmpty) {
              return '请输入收款人姓名';
            }
            return null;
          },
        ),
        const SizedBox(height: 16),
      ],
      'USDT': [
        TextFormField(
          controller: _defaultController,
          keyboardType: TextInputType.text,
          decoration: const InputDecoration(
            labelText: '钱包地址 Tron(TRC20)',
            border: OutlineInputBorder(),
          ),
          validator: (value) {
            if (value == null || value.isEmpty) {
              return '请输入钱包地址';
            }
            return null;
          },
        ),
        const SizedBox(height: 16),
      ]
    };
    return a[type] ??
        [
          TextFormField(
            controller: _defaultController,
            keyboardType: TextInputType.text,
            decoration: const InputDecoration(
              labelText: '提现账号',
              border: OutlineInputBorder(),
            ),
            validator: (value) {
              if (value == null || value.isEmpty) {
                return '请输入内容';
              }
              return null;
            },
          ),
          const SizedBox(height: 16),
        ];
  }

  @override
  Widget build(BuildContext context) {
    final store = Provider.of<GlobalStore>(context);
    final uC = store.uC;
    return AlertDialog(
      title: const Text('提现'),
      content: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Text('您的推广佣金余额：'),
                  Text(widget.availableBalance.toStringAsFixed(2),
                      style: TextStyle(
                          color: Theme.of(context).colorScheme.primary)),
                  const SizedBox(width: 4),
                  Text(store.uC?.currencySymbol ?? '￥')
                ],
              ),
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                decoration: const InputDecoration(
                  labelText: '选择提现方式',
                  border: OutlineInputBorder(),
                ),
                items: uC?.withdrawMethods.map((method) {
                  return DropdownMenuItem<String>(
                    value: method,
                    child: Text(method),
                  );
                }).toList(),
                onChanged: (value) {
                  setState(() {
                    wMethod = value;
                    _accountController.clear();
                    _nameController.clear();
                    _defaultController.clear();
                  });
                },
                validator: (value) {
                  if (value == null) return '请选择提现方式';
                  return null;
                },
              ),
              const SizedBox(height: 16),
              // 动态显示表单字段
              if (wMethod != null) ..._getForm(wMethod!) ?? [],

              // 金额输入框
              TextFormField(
                controller: _amountController,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(
                  labelText: '提现金额',
                  border: OutlineInputBorder(),
                ),
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return '请输入提现金额';
                  }
                  try {
                    final amount = double.parse(value);
                    if (amount <= 0) {
                      return '提现金额必须大于0';
                    }
                    if (amount > widget.availableBalance) {
                      return '提现金额不能超过可用余额';
                    }
                  } catch (e) {
                    return '请输入有效的金额';
                  }
                  return null;
                },
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('取消'),
        ),
        TextButton(
          onPressed: transLoading
              ? null
              : () async {
                  if (_formKey.currentState?.validate() ?? false) {
                    try {
                      setState(() {
                        transLoading = true;
                      });
                      final inviteService = InviteService();

                      String withdrawInfo = '';

                      if (wMethod == '支付宝') {
                        withdrawInfo =
                            '${_accountController.text}，收款人姓：${_nameController.text}，提现金额：${_amountController.text}';
                      } else {
                        withdrawInfo =
                            '${_defaultController.text}，提现金额：${_amountController.text}';
                      }

                      await inviteService.withdrawCommission(
                        wMethod ?? '',
                        withdrawInfo,
                      );

                      if (mounted) {
                        Navigator.pop(context);
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('申请成功，请等待客服确认'),
                          ),
                        );
                        Navigator.push(
                            context,
                            MaterialPageRoute(
                                builder: (_) => const TicketListPage()));
                      }
                    } catch (e) {
                      store.showAlert(context, e.toString());
                    } finally {
                      setState(() {
                        transLoading = false;
                      });
                    }
                  }
                },
          child: transLoading
              ? const SizedBox(
                  width: 24,
                  height: 24,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('确定'),
        ),
      ],
    );
  }
}
