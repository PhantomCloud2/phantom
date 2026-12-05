import 'package:material_ui/material_ui.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:phantom/gen/translations.g.dart';
import 'package:phantom/state/providers.dart';
import 'package:phantom/utils/platform_utils.dart';
import 'package:phantom/view/nano/pages/my/settings/nano_settings_art.dart';
import 'package:phantom/view/nano/pages/my/settings/nano_settings_tiles.dart';
import 'package:phantom/view/nano/pages/my/settings/settings_dialogs.dart';
import 'package:phantom/view/nano/theme/nano_theme.dart';
import 'package:phantom/view/shared/presentation/errors.dart';

/// Nano 专属重置密码 / 修改密码页面（与 应用设置.html `openPage('pwd')` 明暗双色规范对齐）
class NanoChangePwdPage extends ConsumerStatefulWidget {
  const NanoChangePwdPage({super.key});

  @override
  ConsumerState<NanoChangePwdPage> createState() => _NanoChangePwdPageState();
}

class _NanoChangePwdPageState extends ConsumerState<NanoChangePwdPage> {
  static final _alphaRegex = RegExp(r'[A-Za-z]');
  static final _digitRegex = RegExp(r'\d');
  static final _symbolRegex = RegExp(r'[^A-Za-z0-9]');

  final _oldPwdController = TextEditingController();
  final _newPwdController = TextEditingController();
  final _confirmController = TextEditingController();
  final _oldFocus = FocusNode();
  final _newFocus = FocusNode();
  final _confirmFocus = FocusNode();

  bool _isLoading = false;
  bool _obscureOld = true;
  bool _obscureNew = true;
  bool _obscureConfirm = true;
  String? _errorText;
  String _lastOldText = '';
  String _lastNewText = '';
  String _lastConfirmText = '';

  @override
  void initState() {
    super.initState();
    _oldPwdController.addListener(_onInputChanged);
    _newPwdController.addListener(_onInputChanged);
    _confirmController.addListener(_onInputChanged);
    _oldFocus.addListener(_onFocusChanged);
    _newFocus.addListener(_onFocusChanged);
    _confirmFocus.addListener(_onFocusChanged);
  }

  void _onInputChanged() {
    final oldText = _oldPwdController.text;
    final newText = _newPwdController.text;
    final confirmText = _confirmController.text;
    if (oldText == _lastOldText &&
        newText == _lastNewText &&
        confirmText == _lastConfirmText) {
      return;
    }
    _lastOldText = oldText;
    _lastNewText = newText;
    _lastConfirmText = confirmText;
    if (!mounted) return;
    setState(() {
      _errorText = null;
    });
  }

  void _onFocusChanged() {
    if (!mounted) return;
    setState(() {});
  }

  @override
  void dispose() {
    _oldPwdController
      ..removeListener(_onInputChanged)
      ..dispose();
    _newPwdController
      ..removeListener(_onInputChanged)
      ..dispose();
    _confirmController
      ..removeListener(_onInputChanged)
      ..dispose();
    _oldFocus
      ..removeListener(_onFocusChanged)
      ..dispose();
    _newFocus
      ..removeListener(_onFocusChanged)
      ..dispose();
    _confirmFocus
      ..removeListener(_onFocusChanged)
      ..dispose();
    super.dispose();
  }

  _PwdAnalysis _analyzeNewPassword(String newPwd) {
    final hasLength = newPwd.length >= 8;
    final hasAlphaNum =
        _alphaRegex.hasMatch(newPwd) && _digitRegex.hasMatch(newPwd);
    final hasSymbol =
        _symbolRegex.hasMatch(newPwd) || newPwd.length >= 12;

    var score = 0;
    if (newPwd.isNotEmpty) score = 1;
    if (hasLength) score = 2;
    if (hasLength && hasAlphaNum && hasSymbol) score = 3;

    return _PwdAnalysis(
      hasLength: hasLength,
      hasAlphaNum: hasAlphaNum,
      hasSymbol: hasSymbol,
      score: score,
    );
  }

  Future<void> _submit() async {
    if (_isLoading) return;
    final oldPwd = _oldPwdController.text;
    final newPwd = _newPwdController.text;
    final confirmPwd = _confirmController.text;
    final pwdT = t.settings.account.resetPwd;

    String? validationError;
    if (oldPwd.trim().isEmpty) {
      validationError = pwdT.oldPasswordRequired;
    } else if (newPwd.length < 8) {
      validationError = t.auth.validation.passwordMinLength;
    } else if (newPwd == oldPwd) {
      validationError = pwdT.newPasswordSameAsOld;
    } else if (newPwd != confirmPwd) {
      validationError = t.auth.validation.passwordMismatch;
    }

    if (validationError != null) {
      setState(() => _errorText = validationError);
      return;
    }

    setState(() {
      _isLoading = true;
      _errorText = null;
    });

    try {
      await ref
          .read(sessionControllerProvider)
          .changePassword(oldPwd, newPwd);
      if (!mounted) return;
      setState(() => _isLoading = false);
      await NanoStatusAlertDialog.show(
        context: context,
        icon: Icons.check_rounded,
        title: pwdT.success,
        message: pwdT.successMessage,
        confirmText: t.general.confirm,
        barrierDismissible: false,
      );
      if (mounted) Navigator.of(context).maybePop();
    } catch (e) {
      if (mounted) {
        setState(() => _errorText = describeError(e));
      }
    } finally {
      if (mounted && _isLoading) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final titleColor =
        isDark ? const Color(0xFFF4F1FF) : const Color(0xFF241C4A);
    final subColor =
        isDark ? const Color(0xFF9D98BC) : const Color(0xFF8F8AB0);
    final inputBg =
        isDark ? const Color(0x29A07DFF) : const Color(0x147C60F2);
    final inputFocusedBg =
        isDark ? const Color(0xE6221C42) : const Color(0xDBFFFFFF);
    final errorColor =
        isDark ? const Color(0xFFFF6B7A) : const Color(0xFFEF4455);

    final pwdT = t.settings.account.resetPwd;
    final oldPwd = _oldPwdController.text;
    final newPwd = _newPwdController.text;
    final confirmPwd = _confirmController.text;
    final analysis = _analyzeNewPassword(newPwd);
    final isConfirmMatch = confirmPwd.isNotEmpty && confirmPwd == newPwd;
    final isReady = oldPwd.trim().isNotEmpty &&
        analysis.hasLength &&
        newPwd != oldPwd &&
        isConfirmMatch;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: NanoSettingsBackground(
        child: SafeArea(
          bottom: false,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final isWide = constraints.maxWidth >= 640;
              final isDesktop = PlatformUtils.isDesktop || isWide;
              final maxContentWidth = isWide ? 680.0 : 520.0;
              final formMaxWidth = isWide ? 540.0 : 480.0;
              final horizontalPadding = isWide ? 24.0 : 16.0;
              final safeBottom = MediaQuery.paddingOf(context).bottom;
              final bottomPadding = isDesktop ? 36.0 : (safeBottom + 28.0);

              return Align(
                alignment: Alignment.topCenter,
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: maxContentWidth),
                  child: SingleChildScrollView(
                    padding: EdgeInsets.fromLTRB(
                      horizontalPadding,
                      isDesktop ? 4 : 6,
                      horizontalPadding,
                      bottomPadding,
                    ),
                    physics: const BouncingScrollPhysics(),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        NanoSubPageHeader(
                          title: pwdT.listTitle,
                          height: isDesktop ? 48 : 56,
                        ),
                        const SizedBox(height: 6),

                        // 顶部紫色 Halo 头部（对齐 HTML .pwh + .halo.p）
                        Column(
                          children: [
                            const NanoHaloIcon(icon: Icons.lock_rounded),
                            const SizedBox(height: 4),
                            Text(
                              pwdT.securityNoteTitle,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 17.5,
                                fontWeight: FontWeight.w700,
                                color: titleColor,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              pwdT.securityNoteDesc,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 12.5,
                                color: subColor,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),

                        Center(
                          child: ConstrainedBox(
                            constraints: BoxConstraints(maxWidth: formMaxWidth),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                // 毛玻璃密码表单卡片（对齐 HTML .pf.glass）
                                NanoGlassCard(
                                  borderRadius: 24,
                                  lightBackground: const Color(0xBDFFFFFF),
                                  padding: const EdgeInsets.fromLTRB(
                                    14,
                                    14,
                                    14,
                                    12,
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                              _FieldLabel(
                                label: pwdT.oldPassword,
                                color: subColor,
                                topMargin: 0,
                              ),
                              _HtmlPasswordInput(
                                controller: _oldPwdController,
                                focusNode: _oldFocus,
                                hintText: pwdT.oldPasswordHint,
                                obscureText: _obscureOld,
                                enabled: !_isLoading,
                                textInputAction: TextInputAction.next,
                                onToggleObscure: () =>
                                    setState(() => _obscureOld = !_obscureOld),
                                onSubmitted: (_) => _newFocus.requestFocus(),
                                fillBg: inputBg,
                                focusedBg: inputFocusedBg,
                                titleColor: titleColor,
                                subColor: subColor,
                              ),

                              _FieldLabel(
                                label: t.auth.reset.newPasswordLabel,
                                color: subColor,
                              ),
                              _HtmlPasswordInput(
                                controller: _newPwdController,
                                focusNode: _newFocus,
                                hintText: t.auth.reset.newPasswordHint,
                                obscureText: _obscureNew,
                                enabled: !_isLoading,
                                textInputAction: TextInputAction.next,
                                onToggleObscure: () =>
                                    setState(() => _obscureNew = !_obscureNew),
                                onSubmitted: (_) =>
                                    _confirmFocus.requestFocus(),
                                fillBg: inputBg,
                                focusedBg: inputFocusedBg,
                                titleColor: titleColor,
                                subColor: subColor,
                              ),

                              // HTML .str 密码强度 3 格进度条
                              const SizedBox(height: 10),
                              _PasswordStrengthBar(
                                score: analysis.score,
                                subColor: subColor,
                                trackColor: isDark
                                    ? const Color(0x14FFFFFF)
                                    : const Color(0x1A7C60F2),
                              ),

                              // HTML .rules 三项规则胶囊
                              const SizedBox(height: 10),
                              Wrap(
                                spacing: 6,
                                runSpacing: 6,
                                children: [
                                  _RuleChip(
                                    label: pwdT.ruleMinLength,
                                    met: analysis.hasLength,
                                    subColor: subColor,
                                    isDark: isDark,
                                  ),
                                  _RuleChip(
                                    label: pwdT.ruleAlphaNum,
                                    met: analysis.hasAlphaNum,
                                    subColor: subColor,
                                    isDark: isDark,
                                  ),
                                  _RuleChip(
                                    label: pwdT.ruleSymbol,
                                    met: analysis.hasSymbol,
                                    subColor: subColor,
                                    isDark: isDark,
                                  ),
                                ],
                              ),

                              _FieldLabel(
                                label: t.auth.reset.confirmNewPasswordLabel,
                                color: subColor,
                              ),
                              _HtmlPasswordInput(
                                controller: _confirmController,
                                focusNode: _confirmFocus,
                                hintText: t.auth.reset.confirmNewPasswordHint,
                                obscureText: _obscureConfirm,
                                enabled: !_isLoading,
                                textInputAction: TextInputAction.done,
                                showMatchBadge: isConfirmMatch,
                                onToggleObscure: () => setState(
                                  () => _obscureConfirm = !_obscureConfirm,
                                ),
                                onSubmitted: (_) => _submit(),
                                fillBg: inputBg,
                                focusedBg: inputFocusedBg,
                                titleColor: titleColor,
                                subColor: subColor,
                              ),

                              // HTML .perr 行内错误提示区
                              const SizedBox(height: 10),
                              Padding(
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 4),
                                child: ConstrainedBox(
                                  constraints:
                                      const BoxConstraints(minHeight: 18),
                                  child: _errorText != null
                                      ? Text(
                                          _errorText!,
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w500,
                                            color: errorColor,
                                          ),
                                        )
                                      : const SizedBox.shrink(),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),

                        // HTML .cta.pcta 紫蓝渐变保存按钮
                        Center(
                          child: ConstrainedBox(
                            constraints: BoxConstraints(
                              maxWidth: isDesktop ? 360.0 : double.infinity,
                            ),
                            child: AnimatedOpacity(
                              duration: const Duration(milliseconds: 220),
                              opacity: (isReady || _isLoading) ? 1.0 : 0.52,
                              child: SizedBox(
                                width: double.infinity,
                                height: 46,
                                child: DecoratedBox(
                                  decoration: BoxDecoration(
                                    gradient: NanoColors.storeBtnGradientOf(
                                      context,
                                    ),
                                    borderRadius: BorderRadius.circular(999),
                                    boxShadow: isReady
                                        ? [
                                            BoxShadow(
                                              color: NanoColors
                                                  .storeBtnShadowOf(context),
                                              blurRadius: 20,
                                              offset: const Offset(0, 8),
                                            ),
                                          ]
                                        : null,
                                  ),
                                  child: ElevatedButton(
                                    onPressed: _isLoading ? null : _submit,
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: Colors.transparent,
                                      disabledBackgroundColor: Colors.transparent,
                                      shadowColor: Colors.transparent,
                                      shape: const StadiumBorder(),
                                    ),
                                    child: _isLoading
                                        ? const SizedBox(
                                            width: 18,
                                            height: 18,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                              color: Colors.white,
                                            ),
                                          )
                                        : Text(
                                            pwdT.saveChanges,
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontSize: 15,
                                              fontWeight: FontWeight.w700,
                                              letterSpacing: 1.0,
                                            ),
                                          ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _PwdAnalysis {
  final bool hasLength;
  final bool hasAlphaNum;
  final bool hasSymbol;
  final int score;

  const _PwdAnalysis({
    required this.hasLength,
    required this.hasAlphaNum,
    required this.hasSymbol,
    required this.score,
  });
}

class _FieldLabel extends StatelessWidget {
  final String label;
  final Color color;
  final double topMargin;

  const _FieldLabel({
    required this.label,
    required this.color,
    this.topMargin = 12,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(4, topMargin, 4, 6),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: color,
        ),
      ),
    );
  }
}

class _HtmlPasswordInput extends StatelessWidget {
  final TextEditingController controller;
  final FocusNode focusNode;
  final String hintText;
  final bool obscureText;
  final bool enabled;
  final TextInputAction textInputAction;
  final ValueChanged<String>? onSubmitted;
  final VoidCallback onToggleObscure;
  final bool showMatchBadge;
  final Color fillBg;
  final Color focusedBg;
  final Color titleColor;
  final Color subColor;

  const _HtmlPasswordInput({
    required this.controller,
    required this.focusNode,
    required this.hintText,
    required this.obscureText,
    required this.enabled,
    required this.textInputAction,
    this.onSubmitted,
    required this.onToggleObscure,
    this.showMatchBadge = false,
    required this.fillBg,
    required this.focusedBg,
    required this.titleColor,
    required this.subColor,
  });

  @override
  Widget build(BuildContext context) {
    final isFocused = focusNode.hasFocus;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 160),
      height: 42,
      padding: const EdgeInsets.only(left: 11, right: 4),
      decoration: BoxDecoration(
        color: isFocused ? focusedBg : fillBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isFocused ? const Color(0xFF8B6CF6) : Colors.transparent,
          width: 1.5,
        ),
        boxShadow: isFocused
            ? const [
                BoxShadow(
                  color: Color(0x1F7C60F2),
                  blurRadius: 0,
                  spreadRadius: 3,
                ),
              ]
            : null,
      ),
      child: Row(
        children: [
          Icon(Icons.lock_outline_rounded, size: 16, color: subColor),
          const SizedBox(width: 9),
          Expanded(
            child: TextField(
              controller: controller,
              focusNode: focusNode,
              enabled: enabled,
              obscureText: obscureText,
              textInputAction: textInputAction,
              onSubmitted: onSubmitted,
              style: TextStyle(
                fontSize: 14,
                color: titleColor,
                fontWeight: FontWeight.w500,
              ),
              cursorColor: const Color(0xFF8B6CF6),
              decoration: InputDecoration(
                hintText: hintText,
                hintStyle: TextStyle(
                  fontSize: 13.5,
                  color: subColor.withValues(alpha: 0.7),
                  fontWeight: FontWeight.normal,
                ),
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                isDense: true,
                contentPadding: EdgeInsets.zero,
                filled: false,
              ),
            ),
          ),
          if (showMatchBadge)
            Container(
              width: 20,
              height: 20,
              margin: const EdgeInsets.only(right: 2),
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                color: Color(0xFF3CC48A),
              ),
              child: const Center(
                child: Icon(
                  Icons.check_rounded,
                  size: 13,
                  color: Colors.white,
                ),
              ),
            ),
          SizedBox(
            width: 30,
            height: 30,
            child: IconButton(
              padding: EdgeInsets.zero,
              iconSize: 17,
              color: subColor,
              onPressed: enabled ? onToggleObscure : null,
              icon: Icon(
                obscureText
                    ? Icons.visibility_outlined
                    : Icons.visibility_off_outlined,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PasswordStrengthBar extends StatelessWidget {
  final int score;
  final Color subColor;
  final Color trackColor;

  const _PasswordStrengthBar({
    required this.score,
    required this.subColor,
    required this.trackColor,
  });

  @override
  Widget build(BuildContext context) {
    final pwdT = t.settings.account.resetPwd;
    final activeColor = switch (score) {
      1 => const Color(0xFFF0766B),
      2 => const Color(0xFFF4B24A),
      3 => const Color(0xFF3CC48A),
      _ => trackColor,
    };
    final label = switch (score) {
      1 => pwdT.strengthWeak,
      2 => pwdT.strengthFair,
      3 => pwdT.strengthStrong,
      _ => '',
    };

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Row(
        children: [
          for (var i = 1; i <= 3; i++) ...[
            Expanded(
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                height: 5,
                decoration: BoxDecoration(
                  color: score >= i ? activeColor : trackColor,
                  borderRadius: BorderRadius.circular(9),
                ),
              ),
            ),
            if (i < 3) const SizedBox(width: 6),
          ],
          const SizedBox(width: 8),
          SizedBox(
            width: 44,
            child: Text(
              label,
              textAlign: TextAlign.right,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: score > 0 ? activeColor : subColor,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _RuleChip extends StatelessWidget {
  final String label;
  final bool met;
  final Color subColor;
  final bool isDark;

  const _RuleChip({
    required this.label,
    required this.met,
    required this.subColor,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    final bg = met
        ? const Color(0x263CC48A)
        : (isDark ? const Color(0x1E8C82B4) : const Color(0x1F8C82B4));
    final fg =
        met ? (isDark ? const Color(0xFF4ADE9E) : const Color(0xFF1F9D6A)) : subColor;
    final dot = met ? const Color(0xFF3CC48A) : const Color(0x808C82B4);

    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3.5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(99),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(shape: BoxShape.circle, color: dot),
          ),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w500,
              color: fg,
            ),
          ),
        ],
      ),
    );
  }
}
