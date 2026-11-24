import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:phantom/gen/translations.g.dart';
import 'package:phantom/state/invites.dart';
import 'package:phantom/state/providers.dart';
import 'package:phantom/view/nano/pages/my/invite/widget/bouncing_button.dart';
import 'package:phantom/view/nano/pages/my/invite/widget/invite_sheet_container.dart';
import 'package:phantom/view/nano/pages/my/invite/widget/invite_theme.dart';
import 'package:phantom/view/nano/widgets/nano_snackbar.dart';
import 'package:phantom/view/shared/dialogs/error_dialog.dart';
import 'package:phantom/view/shared/presentation/errors.dart';

/// 弹出 Nano 划转底部抽屉
Future<void> showNanoTransferSheet(
  BuildContext context, {
  required double availableBalance,
}) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    barrierColor: const Color(0x73241C3D),
    builder: (context) => NanoTransferSheet(availableBalance: availableBalance),
  );
}

/// Nano 专属划转底部抽屉
/// 严格对齐《邀请好友 (1).html》#tsheet 的规范与交互
class NanoTransferSheet extends ConsumerStatefulWidget {
  final double availableBalance;

  const NanoTransferSheet({super.key, required this.availableBalance});

  @override
  ConsumerState<NanoTransferSheet> createState() => _NanoTransferSheetState();
}

class _NanoTransferSheetState extends ConsumerState<NanoTransferSheet> {
  final TextEditingController _amountController = TextEditingController();
  final FocusNode _focusNode = FocusNode();

  bool _isFocused = false;
  bool _isOver = false;
  bool _isZeroOrNegative = false;
  bool _isValid = false;
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    _focusNode.addListener(_onFocusChange);
    _amountController.addListener(_validate);
  }

  @override
  void dispose() {
    _focusNode.removeListener(_onFocusChange);
    _focusNode.dispose();
    _amountController.removeListener(_validate);
    _amountController.dispose();
    super.dispose();
  }

  void _onFocusChange() {
    setState(() {
      _isFocused = _focusNode.hasFocus;
    });
  }

  void _validate() {
    final text = _amountController.text.trim();
    if (text.isEmpty) {
      if (_isOver || _isZeroOrNegative || _isValid) {
        setState(() {
          _isOver = false;
          _isZeroOrNegative = false;
          _isValid = false;
        });
      }
      return;
    }

    final val = double.tryParse(text);
    if (val == null) {
      if (_isOver || !_isZeroOrNegative || _isValid) {
        setState(() {
          _isOver = false;
          _isZeroOrNegative = true;
          _isValid = false;
        });
      }
      return;
    }

    final isOver = val > widget.availableBalance;
    final isZeroOrNeg = val <= 0;
    final isValid = !isOver && !isZeroOrNeg;
    if (_isOver != isOver ||
        _isZeroOrNegative != isZeroOrNeg ||
        _isValid != isValid) {
      setState(() {
        _isOver = isOver;
        _isZeroOrNegative = isZeroOrNeg;
        _isValid = isValid;
      });
    }
  }

  void _onFillAll() {
    final text = widget.availableBalance.toStringAsFixed(2);
    _amountController.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }

  Future<void> _submit() async {
    if (_isSubmitting || !_isValid) return;
    setState(() => _isSubmitting = true);
    try {
      await ref
          .read(inviteControllerProvider)
          .transfer(_amountController.text.trim());

      if (mounted) {
        Navigator.pop(context);
        showNanoSnackBar(context, t.invite.transfer.success);
      }
    } catch (e) {
      if (!mounted) return;
      showErrorDialog(context, message: describeError(e));
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = InviteThemeColors.of(context);
    final store = ref.watch(globalStoreProvider);
    final transLoading =
        _isSubmitting || ref.watch(inviteControllerProvider).state.busy;

    final hasError =
        _isOver || (_amountController.text.isNotEmpty && _isZeroOrNegative);

    return InviteSheetContainer(
      title: t.invite.transfer.title,
      availableBalance: widget.availableBalance,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 消费限制提示条 .note
          Container(
            margin: const EdgeInsets.only(top: 12),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: colors.soft,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.info_outline_rounded,
                  size: 16,
                  color: colors.brandDark,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    t.invite.transfer.notice,
                    style: TextStyle(
                      fontSize: 12.5,
                      height: 1.5,
                      color: colors.brandDark,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ),

          // 划转金额标签 .slab
          Padding(
            padding: const EdgeInsets.only(top: 18, bottom: 10),
            child: Text(
              t.invite.transfer.amountLabel,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: colors.ink,
              ),
            ),
          ),

          // 划转金额输入卡片 .amtin
          AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            height: 54,
            padding: const EdgeInsets.only(left: 16, right: 8),
            decoration: BoxDecoration(
              color: _isFocused ? colors.surface : colors.bg,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: hasError
                    ? const Color(0xFFE5484D)
                    : (_isFocused ? colors.brand : colors.line),
                width: 1.5,
              ),
              boxShadow: [
                if (hasError)
                  BoxShadow(
                    color: const Color(0xFFE5484D).withValues(alpha: 0.15),
                    spreadRadius: 4,
                  )
                else if (_isFocused)
                  BoxShadow(
                    color: colors.brand.withValues(alpha: 0.15),
                    spreadRadius: 4,
                  ),
              ],
            ),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _amountController,
                    focusNode: _focusNode,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
                      TextInputFormatter.withFunction((oldValue, newValue) {
                        final text = newValue.text;
                        if (text.isEmpty) return newValue;
                        if (RegExp(r'^\d*\.?\d{0,2}$').hasMatch(text)) {
                          return newValue;
                        }
                        return oldValue;
                      }),
                    ],
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      color: colors.ink,
                    ),
                    decoration: InputDecoration(
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      errorBorder: InputBorder.none,
                      focusedErrorBorder: InputBorder.none,
                      disabledBorder: InputBorder.none,
                      filled: false,
                      fillColor: Colors.transparent,
                      isDense: true,
                      contentPadding: EdgeInsets.zero,
                      hintText: '0.00',
                      hintStyle: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                        color: colors.mute.withValues(alpha: 0.5),
                      ),
                    ),
                  ),
                ),
                Text(
                  store.uC?.currency ?? 'CNY',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: colors.mute,
                  ),
                ),
                const SizedBox(width: 8),
                BouncingButton(
                  onTap: _onFillAll,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      color: colors.soft,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      t.invite.transfer.all,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: colors.brandDark,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),

          // 实时错误提示 .err
          if (_isOver)
            Padding(
              padding: const EdgeInsets.only(top: 6, left: 4),
              child: Text(
                t.invite.transfer.amountExceededNotice,
                style: const TextStyle(
                  fontSize: 12,
                  color: Color(0xFFE5484D),
                  fontWeight: FontWeight.w500,
                ),
              ),
            )
          else if (_amountController.text.isNotEmpty && _isZeroOrNegative)
            Padding(
              padding: const EdgeInsets.only(top: 6, left: 4),
              child: Text(
                t.invite.transfer.mustGreaterThan0,
                style: const TextStyle(
                  fontSize: 12,
                  color: Color(0xFFE5484D),
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),

          // 操作底栏 .foot
          Padding(
            padding: const EdgeInsets.only(top: 22),
            child: Row(
              children: [
                // 取消按钮 .btn.out
                Expanded(
                  flex: 10,
                  child: BouncingButton(
                    onTap: () => Navigator.pop(context),
                    child: Container(
                      height: 48,
                      decoration: BoxDecoration(
                        color: colors.surface,
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(color: colors.brand, width: 1.5),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        t.general.cancel,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: colors.brandDark,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                // 确认按钮 .btn.fill
                Expanded(
                  flex: 14,
                  child: Opacity(
                    opacity: (_isValid && !transLoading) ? 1.0 : 0.45,
                    child: BouncingButton(
                      onTap: (_isValid && !transLoading) ? _submit : () {},
                      child: Container(
                        height: 48,
                        decoration: BoxDecoration(
                          gradient: colors.btnGrad,
                          borderRadius: BorderRadius.circular(999),
                          boxShadow: (_isValid && !transLoading)
                              ? [
                                  BoxShadow(
                                    color: colors.brand.withValues(alpha: 0.28),
                                    blurRadius: 16,
                                    offset: const Offset(0, 6),
                                  ),
                                ]
                              : null,
                        ),
                        alignment: Alignment.center,
                        child: transLoading
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : Text(
                                t.general.confirm,
                                style: const TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.white,
                                ),
                              ),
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
}
