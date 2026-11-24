import 'package:material_ui/material_ui.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:phantom/gen/translations.g.dart';
import 'package:phantom/models/invite.dart';
import 'package:phantom/state/invites.dart';
import 'package:phantom/state/providers.dart';
import 'package:phantom/view/nano/pages/my/invite/widget/bouncing_button.dart';
import 'package:phantom/view/nano/pages/my/invite/widget/invite_sheet_container.dart';
import 'package:phantom/view/nano/pages/my/invite/widget/invite_theme.dart';
import 'package:phantom/view/nano/pages/my/ticket/index.dart';
import 'package:phantom/view/nano/widgets/nano_snackbar.dart';
import 'package:phantom/view/shared/dialogs/error_dialog.dart';
import 'package:phantom/view/shared/presentation/errors.dart';

/// 弹出 Nano 提现底部抽屉
Future<void> showNanoWithdrawSheet(
  BuildContext context, {
  required double availableBalance,
}) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    barrierColor: const Color(0x73241C3D),
    builder: (context) => NanoWithdrawSheet(availableBalance: availableBalance),
  );
}

/// Nano 专属提现底部抽屉
/// 严格对齐《邀请好友 (1).html》#sheet 规范与表单交互
class NanoWithdrawSheet extends ConsumerStatefulWidget {
  final double availableBalance;

  const NanoWithdrawSheet({super.key, required this.availableBalance});

  @override
  ConsumerState<NanoWithdrawSheet> createState() => _NanoWithdrawSheetState();
}

class _NanoWithdrawSheetState extends ConsumerState<NanoWithdrawSheet> {
  String? _selectedMethod;

  // USDT 表单字段
  final TextEditingController _trc20Controller = TextEditingController();
  final FocusNode _trc20FocusNode = FocusNode();
  bool _isTrc20Focused = false;
  bool _isTrc20Bad = false;

  // 支付宝表单字段
  final TextEditingController _accountController = TextEditingController();
  final FocusNode _accountFocusNode = FocusNode();
  bool _isAccountFocused = false;
  bool _isAccountBad = false;

  final TextEditingController _nameController = TextEditingController();
  final FocusNode _nameFocusNode = FocusNode();
  bool _isNameFocused = false;

  // 通用备用字段
  final TextEditingController _defaultController = TextEditingController();
  final FocusNode _defaultFocusNode = FocusNode();
  bool _isDefaultFocused = false;

  static final RegExp _trc20Regex = RegExp(r'^T[1-9A-HJ-NP-Za-km-z]{33}$');
  static final RegExp _phoneRegex = RegExp(r'^1\d{10}$');
  static final RegExp _emailRegex =
      RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$', caseSensitive: false);

  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    _trc20FocusNode.addListener(_onFocusChanged);
    _accountFocusNode.addListener(_onFocusChanged);
    _nameFocusNode.addListener(_onFocusChanged);
    _defaultFocusNode.addListener(_onFocusChanged);

    _trc20Controller.addListener(_validateFields);
    _accountController.addListener(_validateFields);
    _nameController.addListener(_validateFields);
    _defaultController.addListener(_validateFields);
  }

  @override
  void dispose() {
    _trc20FocusNode.removeListener(_onFocusChanged);
    _accountFocusNode.removeListener(_onFocusChanged);
    _nameFocusNode.removeListener(_onFocusChanged);
    _defaultFocusNode.removeListener(_onFocusChanged);

    _trc20FocusNode.dispose();
    _accountFocusNode.dispose();
    _nameFocusNode.dispose();
    _defaultFocusNode.dispose();

    _trc20Controller.removeListener(_validateFields);
    _accountController.removeListener(_validateFields);
    _nameController.removeListener(_validateFields);
    _defaultController.removeListener(_validateFields);

    _trc20Controller.dispose();
    _accountController.dispose();
    _nameController.dispose();
    _defaultController.dispose();
    super.dispose();
  }

  void _onFocusChanged() {
    setState(() {
      _isTrc20Focused = _trc20FocusNode.hasFocus;
      _isAccountFocused = _accountFocusNode.hasFocus;
      _isNameFocused = _nameFocusNode.hasFocus;
      _isDefaultFocused = _defaultFocusNode.hasFocus;
    });
  }

  void _validateFields() {
    final trc20Val = _trc20Controller.text.trim();
    final trc20Bad = trc20Val.isNotEmpty && !_trc20Regex.hasMatch(trc20Val);

    final accVal = _accountController.text.trim();
    final accBad = accVal.isNotEmpty &&
        !(_phoneRegex.hasMatch(accVal) || _emailRegex.hasMatch(accVal));

    setState(() {
      _isTrc20Bad = trc20Bad;
      _isAccountBad = accBad;
    });
  }

  bool _isUsdt(String method) {
    final lower = method.toLowerCase();
    return lower.contains('usdt') ||
        lower.contains('trc') ||
        lower.contains('crypto') ||
        lower.contains('币');
  }

  bool _isAlipay(String method) {
    final lower = method.toLowerCase();
    return lower.contains('alipay') || lower.contains('支付宝');
  }

  bool _isWechat(String method) {
    final lower = method.toLowerCase();
    return lower.contains('wechat') ||
        lower.contains('微信') ||
        lower.contains('wxpay');
  }

  String _getMethodTitle(String method) {
    if (_isUsdt(method)) return t.invite.withdraw.usdtWithdraw;
    if (_isAlipay(method)) return t.invite.withdraw.alipayWithdraw;
    return method;
  }

  String _getBadgeText(String method) {
    if (_isUsdt(method)) return '₮';
    if (_isAlipay(method)) return '支';
    if (_isWechat(method)) return '微';
    return method.isNotEmpty ? method[0].toUpperCase() : '提';
  }

  Color _getBadgeColor(String method) {
    if (_isUsdt(method)) return const Color(0xFF26A17B);
    if (_isAlipay(method)) return const Color(0xFF1677FF);
    if (_isWechat(method)) return const Color(0xFF07C160);
    return const Color(0xFF8458F0);
  }

  bool _isFormValid() {
    if (_selectedMethod == null) return false;

    if (_isUsdt(_selectedMethod!)) {
      final v = _trc20Controller.text.trim();
      return v.isNotEmpty && _trc20Regex.hasMatch(v);
    } else if (_isAlipay(_selectedMethod!)) {
      final acc = _accountController.text.trim();
      final name = _nameController.text.trim();
      final validAcc = _phoneRegex.hasMatch(acc) || _emailRegex.hasMatch(acc);
      return acc.isNotEmpty && validAcc && name.isNotEmpty;
    } else {
      return _defaultController.text.trim().isNotEmpty;
    }
  }

  Future<void> _submit() async {
    if (_isSubmitting || !_isFormValid() || _selectedMethod == null) return;

    final inviteData = ref.read(inviteControllerProvider).state.data;
    final monthlyWithdrawCount = inviteData?.stat.monthlyWithdrawCount ?? 0;
    if (monthlyWithdrawCount >= 1) {
      showErrorDialog(context, message: t.invite.withdraw.monthlyLimitReached);
      return;
    }

    setState(() => _isSubmitting = true);

    try {
      final destination = _isUsdt(_selectedMethod!)
          ? _trc20Controller.text.trim()
          : (_isAlipay(_selectedMethod!)
              ? _accountController.text.trim()
              : _defaultController.text.trim());
      final surname = _isAlipay(_selectedMethod!)
          ? _nameController.text.trim()
          : '';

      await ref.read(inviteControllerProvider).withdraw(
            method: _selectedMethod!,
            destination: destination,
            surname: surname,
          );

      if (mounted) {
        Navigator.pop(context);
        showNanoSnackBar(context, t.invite.withdraw.applicationSuc);
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const NanoTicketListPage()),
        );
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

  Widget _buildCustomInputField({
    required TextEditingController controller,
    required FocusNode focusNode,
    required bool isFocused,
    required bool isBad,
    required String placeholder,
    required InviteThemeColors colors,
    bool autoFocus = false,
  }) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      height: 48,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        color: isFocused ? colors.surface : colors.bg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isBad
              ? const Color(0xFFE5484D)
              : (isFocused ? colors.brand : colors.line),
          width: 1.5,
        ),
        boxShadow: [
          if (isBad)
            BoxShadow(
              color: const Color(0xFFE5484D).withValues(alpha: 0.15),
              spreadRadius: 4,
            )
          else if (isFocused)
            BoxShadow(
              color: colors.brand.withValues(alpha: 0.15),
              spreadRadius: 4,
            ),
        ],
      ),
      alignment: Alignment.centerLeft,
      child: TextField(
        controller: controller,
        focusNode: focusNode,
        autofocus: autoFocus,
        style: TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w500,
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
          hintText: placeholder,
          hintStyle: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.normal,
            color: colors.mute.withValues(alpha: 0.6),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = InviteThemeColors.of(context);
    final store = ref.watch(globalStoreProvider);
    final uC = store.uC;
    final transLoading =
        _isSubmitting || ref.watch(inviteControllerProvider).state.busy;

    final isClosed = uC?.withdrawClose == 1;
    final methods = uC?.withdrawMethods ?? [];

    if (_selectedMethod == null && methods.isNotEmpty) {
      _selectedMethod = methods.first;
    }

    final inviteData = ref.watch(inviteControllerProvider).state.data;
    final monthlyWithdrawCount = inviteData?.stat.monthlyWithdrawCount ?? 0;
    final isLimitReached = monthlyWithdrawCount >= 1;

    final isValid =
        _isFormValid() && !transLoading && !isClosed && !isLimitReached;

    return InviteSheetContainer(
      title: t.invite.withdraw.title,
      availableBalance: widget.availableBalance,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 本月提现次数 .cnt
          Padding(
            padding: const EdgeInsets.only(top: 12, left: 4, right: 4),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  t.invite.withdraw.monthlyCountLabel,
                  style: TextStyle(
                    fontSize: 13,
                    color: colors.mute,
                    fontWeight: FontWeight.w400,
                  ),
                ),
                Text(
                  '$monthlyWithdrawCount',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: colors.brandDark,
                  ),
                ),
              ],
            ),
          ),
          if (isLimitReached) ...[
            Container(
              margin: const EdgeInsets.only(top: 10),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: colors.soft,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  Icon(Icons.info_outline, size: 16, color: colors.brandDark),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      t.invite.withdraw.monthlyLimitReached,
                      style: TextStyle(
                        fontSize: 12.5,
                        color: colors.brandDark,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (isClosed || methods.isEmpty) ...[
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 32),
              child: Center(
                child: Text(
                  t.invite.withdraw.closed,
                  style: TextStyle(
                    fontSize: 14,
                    color: colors.mute,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ),
          ] else ...[
            // 选择提现方式标签 .slab
            Padding(
              padding: const EdgeInsets.only(top: 16, bottom: 8),
              child: Text(
                t.invite.withdraw.selectMethod,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: colors.ink,
                ),
              ),
            ),

            // 提现方式卡片组 .meths
            Row(
              children: [
                for (int i = 0; i < methods.length; i++) ...[
                  if (i > 0) const SizedBox(width: 10),
                  Expanded(
                    child: _buildMethodCard(
                      method: methods[i],
                      colors: colors,
                    ),
                  ),
                ],
              ],
            ),

            // 动态表单区域 .mf
            Padding(
              padding: const EdgeInsets.only(top: 16),
              child: _buildActiveForm(colors),
            ),
          ],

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
                // 提交按钮 .btn.fill
                Expanded(
                  flex: 14,
                  child: Opacity(
                    opacity: isValid ? 1.0 : 0.45,
                    child: BouncingButton(
                      onTap: isValid ? _submit : () {},
                      child: Container(
                        height: 48,
                        decoration: BoxDecoration(
                          gradient: colors.btnGrad,
                          borderRadius: BorderRadius.circular(999),
                          boxShadow: isValid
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
                                t.invite.withdraw.submit,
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

  Widget _buildMethodCard({
    required String method,
    required InviteThemeColors colors,
  }) {
    final isSelected = _selectedMethod == method;
    final badgeColor = _getBadgeColor(method);
    final badgeText = _getBadgeText(method);
    final title = _getMethodTitle(method);

    return BouncingButton(
      onTap: () {
        if (_selectedMethod != method) {
          setState(() {
            _selectedMethod = method;
          });
        }
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: isSelected ? null : colors.surface,
          gradient: isSelected
              ? LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [colors.soft, colors.surface],
                )
              : null,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected ? colors.brand : colors.line,
            width: 1.5,
          ),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: colors.brand.withValues(alpha: 0.18),
                    blurRadius: 16,
                    offset: const Offset(0, 6),
                  ),
                ]
              : null,
        ),
        child: Stack(
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 左侧圆形图标徽章 .mb (34x34)
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: badgeColor,
                    shape: BoxShape.circle,
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    badgeText,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: colors.ink,
                  ),
                ),
              ],
            ),
            // 右上角单选勾选框 .chk (20x20)
            Positioned(
              right: 0,
              top: 0,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                width: 20,
                height: 20,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: isSelected ? colors.btnGrad : null,
                  border: isSelected
                      ? null
                      : Border.all(color: colors.line, width: 1.5),
                ),
                alignment: Alignment.center,
                child: isSelected
                    ? const Icon(
                        Icons.check_rounded,
                        size: 13,
                        color: Colors.white,
                      )
                    : null,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildActiveForm(InviteThemeColors colors) {
    if (_selectedMethod == null) return const SizedBox.shrink();

    if (_isUsdt(_selectedMethod!)) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 钱包地址 Tron(TRC20) 标签
          Row(
            children: [
              Text(
                t.invite.withdraw.walletAddressOnly,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: colors.mute,
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 2,
                ),
                decoration: BoxDecoration(
                  color: colors.soft,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  t.invite.withdraw.networkProtocol,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: colors.brandDark,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          _buildCustomInputField(
            controller: _trc20Controller,
            focusNode: _trc20FocusNode,
            isFocused: _isTrc20Focused,
            isBad: _isTrc20Bad,
            placeholder: t.invite.withdraw.trc20Hint,
            colors: colors,
          ),
          if (_isTrc20Bad)
            Padding(
              padding: const EdgeInsets.only(top: 6, left: 4),
              child: Text(
                t.invite.withdraw.trc20Error,
                style: const TextStyle(
                  fontSize: 12,
                  color: Color(0xFFE5484D),
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
        ],
      );
    }

    if (_isAlipay(_selectedMethod!)) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 支付宝账号
          Text(
            t.invite.withdraw.alipayAccount,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: colors.mute,
            ),
          ),
          const SizedBox(height: 8),
          _buildCustomInputField(
            controller: _accountController,
            focusNode: _accountFocusNode,
            isFocused: _isAccountFocused,
            isBad: _isAccountBad,
            placeholder: t.invite.withdraw.alipayAccountPlaceholder,
            colors: colors,
          ),
          if (_isAccountBad)
            Padding(
              padding: const EdgeInsets.only(top: 6, left: 4),
              child: Text(
                t.invite.withdraw.alipayAccountError,
                style: const TextStyle(
                  fontSize: 12,
                  color: Color(0xFFE5484D),
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          const SizedBox(height: 14),
          // 支付宝姓
          Text(
            t.invite.withdraw.alipaySurname,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: colors.mute,
            ),
          ),
          const SizedBox(height: 8),
          _buildCustomInputField(
            controller: _nameController,
            focusNode: _nameFocusNode,
            isFocused: _isNameFocused,
            isBad: false,
            placeholder: t.invite.withdraw.alipaySurnameHint,
            colors: colors,
          ),
        ],
      );
    }

    // 其它提现方式表单
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          t.invite.withdraw.account,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: colors.mute,
          ),
        ),
        const SizedBox(height: 8),
        _buildCustomInputField(
          controller: _defaultController,
          focusNode: _defaultFocusNode,
          isFocused: _isDefaultFocused,
          isBad: false,
          placeholder: t.invite.withdraw.account,
          colors: colors,
        ),
      ],
    );
  }
}
