import 'package:flutter/material.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:phantom/gen/translations.g.dart';
import 'package:phantom/services/apis/invite.dart';
import 'package:phantom/store/providers.dart';
import 'package:phantom/view/page/my/ticket/index.dart';

class WithdrawDialog extends ConsumerStatefulWidget {
  final double availableBalance;

  const WithdrawDialog({super.key, required this.availableBalance});

  @override
  ConsumerState<WithdrawDialog> createState() => _WithdrawDialogState();
}

class _WithdrawDialogState extends ConsumerState<WithdrawDialog> {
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
          decoration: InputDecoration(
            labelText: t.invite.withdraw.alipayAccount,
            border: const OutlineInputBorder(),
          ),
          validator: (value) {
            if (value == null || value.isEmpty) {
              return t.invite.withdraw.alipayAccountHint;
            }
            return null;
          },
        ),
        const SizedBox(height: 16),
        TextFormField(
          controller: _nameController,
          keyboardType: TextInputType.text,
          decoration: InputDecoration(
            labelText: t.invite.withdraw.recipientName,
            border: const OutlineInputBorder(),
          ),
          validator: (value) {
            if (value == null || value.isEmpty) {
              return t.invite.withdraw.recipientNameHint;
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
          decoration: InputDecoration(
            labelText: t.invite.withdraw.walletAddress,
            border: const OutlineInputBorder(),
          ),
          validator: (value) {
            if (value == null || value.isEmpty) {
              return t.invite.withdraw.walletAddressHint;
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
            decoration: InputDecoration(
              labelText: t.invite.withdraw.account,
              border: const OutlineInputBorder(),
            ),
            validator: (value) {
              if (value == null || value.isEmpty) {
                return t.general.searchHint;
              }
              return null;
            },
          ),
          const SizedBox(height: 16),
        ];
  }

  @override
  Widget build(BuildContext context) {
    final store = ref.watch(globalStoreProvider);
    final uC = store.uC;
    return AlertDialog(
      title: Text(t.invite.withdraw.title),
      content: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(t.invite.withdraw.yourBalance),
                  Text(widget.availableBalance.toStringAsFixed(2),
                      style: TextStyle(
                          color: Theme.of(context).colorScheme.primary)),
                  const SizedBox(width: 4),
                  Text(store.uC?.currencySymbol ?? '￥')
                ],
              ),
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                decoration: InputDecoration(
                  labelText: t.invite.withdraw.selectMethod,
                  border: const OutlineInputBorder(),
                ),
                items: uC?.withdrawMethods.map((method) {
                  return DropdownMenuItem<String>(
                    value: method,
                    child: Text(method == '支付宝' ? t.invite.withdraw.alipay : method),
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
                  if (value == null) return t.invite.withdraw.selectMethod;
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
                decoration: InputDecoration(
                  labelText: t.invite.withdraw.amount,
                  border: const OutlineInputBorder(),
                ),
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return t.invite.withdraw.amountHint;
                  }
                  try {
                    final amount = double.parse(value);
                    if (amount <= 0) {
                      return t.invite.withdraw.mustGreaterThan0;
                    }
                    if (amount > widget.availableBalance) {
                      return t.invite.withdraw.mustLessThanBalance;
                    }
                  } catch (e) {
                    return t.invite.transfer.invalidAmount;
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
          child: Text(t.general.cancel),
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
                          SnackBar(
                            content: Text(t.invite.withdraw.applicationSuc),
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
              : Text(t.general.confirm),
        ),
      ],
    );
  }
}
