import 'package:flutter/material.dart';
import 'package:phantom/services/apis/invite.dart';
import 'package:provider/provider.dart';
import 'package:phantom/store/index.dart';

class TransferDialog extends StatefulWidget {
  final double availableBalance;

  const TransferDialog({super.key, required this.availableBalance});

  @override
  State<TransferDialog> createState() => _TransferDialogState();
}

class _TransferDialogState extends State<TransferDialog> {
  final _formKey = GlobalKey<FormState>();
  final TextEditingController _amountController = TextEditingController();
  bool transLoading = false;

  @override
  void dispose() {
    _amountController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final store = Provider.of<GlobalStore>(context);

    return AlertDialog(
      title: const Text('划转'),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 推广佣金余额
            Row(
              children: [
                const Text('您的推广佣金余额：'),
                Text(widget.availableBalance.toStringAsFixed(2),
                    style: TextStyle(color: theme.colorScheme.primary)),
                const SizedBox(width: 4),
                Text(store.uC?.currencySymbol ?? '￥')
              ],
            ),
            const SizedBox(height: 4),
            // 提示信息
            Text('划转后的余额仅用于本平台消费使用',
                style: theme.textTheme.bodyMedium
                    ?.copyWith(color: theme.colorScheme.error)),

            const SizedBox(height: 16),

            // 金额输入框
            TextFormField(
              controller: _amountController,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText: '划转金额',
                suffixText: store.uC?.currencySymbol ?? '￥',
                border: const OutlineInputBorder(),
              ),
              validator: (value) {
                if (value == null || value.isEmpty) return '请输入划转金额';
                final amount = double.tryParse(value);
                if (amount == null) return '请输入有效数字';
                if (amount > widget.availableBalance) return '金额超过可用余额';
                return null;
              },
            ),
          ],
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
                      final amount =
                          double.tryParse(_amountController.text) ?? 0;
                      await inviteService.transferCommission(
                          (amount * 100).toStringAsFixed(0));
                      await store.fetchUserInfo();

                      if (mounted) {
                        Navigator.pop(context);
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('划转成功'),
                          ),
                        );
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
