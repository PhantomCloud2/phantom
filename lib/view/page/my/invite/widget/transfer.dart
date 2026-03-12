import 'package:flutter/material.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:phantom/gen/translations.g.dart';
import 'package:phantom/services/apis/invite.dart';
import 'package:phantom/store/providers.dart';

class TransferDialog extends ConsumerStatefulWidget {
  final double availableBalance;

  const TransferDialog({super.key, required this.availableBalance});

  @override
  ConsumerState<TransferDialog> createState() => _TransferDialogState();
}

class _TransferDialogState extends ConsumerState<TransferDialog> {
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
    final store = ref.watch(globalStoreProvider);

    return AlertDialog(
      title: Text(t.invite.transfer.title),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 推广佣金余额
            Row(
              children: [
                Text(t.invite.transfer.balanceLabel),
                Text(widget.availableBalance.toStringAsFixed(2),
                    style: TextStyle(color: theme.colorScheme.primary)),
                const SizedBox(width: 4),
                Text(store.uC?.currencySymbol ?? '￥')
              ],
            ),
            const SizedBox(height: 4),
            // 提示信息
            Text(t.invite.transfer.notice,
                style: theme.textTheme.bodyMedium
                    ?.copyWith(color: theme.colorScheme.error)),

            const SizedBox(height: 16),

            // 金额输入框
            TextFormField(
              controller: _amountController,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText: t.invite.transfer.amountLabel,
                suffixText: store.uC?.currencySymbol ?? '￥',
                border: const OutlineInputBorder(),
              ),
              validator: (value) {
                if (value == null || value.isEmpty) {
                  return t.invite.transfer.amountHint;
                }
                final amount = double.tryParse(value);
                if (amount == null) return t.invite.transfer.invalidAmount;
                if (amount > widget.availableBalance) {
                  return t.invite.transfer.amountExceeded;
                }
                return null;
              },
            ),
          ],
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
                      final amount =
                          double.tryParse(_amountController.text) ?? 0;
                      await inviteService.transferCommission(
                          (amount * 100).toStringAsFixed(0));
                      await store.fetchUserInfo();

                      if (mounted) {
                        Navigator.pop(context);
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(t.invite.transfer.success),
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
              : Text(t.general.confirm),
        ),
      ],
    );
  }
}
