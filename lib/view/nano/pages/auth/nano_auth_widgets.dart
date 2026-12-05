import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:phantom/gen/translations.g.dart';
import 'package:phantom/models/index.dart';
import 'package:phantom/state/email_verification.dart';
import 'package:phantom/state/providers.dart';
import 'package:phantom/utils/platform_utils.dart';
import 'package:phantom/view/nano/pages/legal/privacy.dart';
import 'package:phantom/view/nano/pages/legal/terms.dart';
import 'package:phantom/view/nano/theme/nano_theme.dart';
import 'package:phantom/view/nano/widgets/logo_with_orbits.dart';
import 'package:phantom/view/nano/widgets/nano_desktop_background.dart';
import 'package:phantom/view/nano/widgets/nano_snackbar.dart';
import 'package:phantom/view/shared/presentation/errors.dart';

/// 预编译邮箱格式正则，避免表单校验时重复编译
final RegExp kNanoAuthEmailRegex = RegExp(r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$');

/// 解析当前配置下允许的邮箱域名白名单
List<String> resolveNanoAllowedDomains(CommonConfig? config) {
  if (config == null || config.emailWhitelistSuffix == 0) {
    return const [];
  }
  return config.emailWhitelistDomains;
}

/// 拼装最终提交邮箱（支持白名单域名自动补全）
String resolveNanoEmailWithDomain({
  required String rawText,
  required CommonConfig? config,
  String? selectedDomain,
}) {
  final trimmed = rawText.trim();
  final allowedDomains = config?.emailWhitelistDomains ?? const [];
  if (allowedDomains.isEmpty || config?.emailWhitelistSuffix == 0) {
    return trimmed;
  }

  final domain = (selectedDomain != null && allowedDomains.contains(selectedDomain))
      ? selectedDomain
      : allowedDomains.first;
  final username = trimmed.contains('@')
      ? trimmed.split('@').first.trim()
      : trimmed;
  return domain.isNotEmpty ? '$username@$domain' : trimmed;
}

/// 统一认证页邮箱输入校验（兼容域名白名单后缀与标准邮箱格式）
String? validateNanoEmailInput(String? value, {CommonConfig? config}) {
  if (value == null || value.trim().isEmpty) {
    return t.auth.validation.emailRequired;
  }
  final trimmed = value.trim();
  final allowedDomains = resolveNanoAllowedDomains(config);
  if (allowedDomains.isNotEmpty) {
    if (trimmed.contains('@')) {
      final domain = trimmed.split('@').last.trim();
      if (!allowedDomains.contains(domain)) {
        return t.auth.validation.domainNotSupportedShort(domain: domain);
      }
    }
    final username = trimmed.contains('@')
        ? trimmed.split('@').first.trim()
        : trimmed;
    if (username.isEmpty) {
      return t.auth.validation.emailRequired;
    }
    return null;
  }

  if (!kNanoAuthEmailRegex.hasMatch(trimmed)) {
    return t.auth.validation.emailInvalid;
  }
  return null;
}

/// Nano 专属统一标准高品质浮动圆角输入卡片（高度严格统一 54px，错误提示外置不撑形）
class NanoFloatingInputField extends FormField<String> {
  final TextEditingController? controller;
  final String? hintText;
  final IconData prefixIcon;
  final Widget? suffixIcon;
  final bool obscureText;
  final bool enablePasswordToggle;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final ValueChanged<String>? onFieldSubmitted;
  final bool readOnly;
  final Widget? customTrailing;
  final double height;
  final FocusNode? focusNode;
  final List<TextInputFormatter>? inputFormatters;

  NanoFloatingInputField({
    super.key,
    this.controller,
    this.hintText,
    required this.prefixIcon,
    this.suffixIcon,
    this.obscureText = false,
    this.enablePasswordToggle = false,
    this.keyboardType,
    this.textInputAction,
    super.validator,
    super.autovalidateMode,
    this.onFieldSubmitted,
    this.readOnly = false,
    this.customTrailing,
    this.height = 54.0,
    this.focusNode,
    this.inputFormatters,
  }) : super(
          initialValue: controller?.text ?? '',
          builder: (FormFieldState<String> field) {
            final _NanoFloatingInputFieldState state =
                field as _NanoFloatingInputFieldState;
            return state.buildWidget();
          },
        );

  @override
  FormFieldState<String> createState() => _NanoFloatingInputFieldState();
}

class _NanoFloatingInputFieldState extends FormFieldState<String> {
  static const Map<ShortcutActivator, Intent> _androidSingleLineDpadShortcuts =
      <ShortcutActivator, Intent>{
    SingleActivator(LogicalKeyboardKey.arrowUp): DirectionalFocusIntent(
      TraversalDirection.up,
      ignoreTextFields: false,
    ),
    SingleActivator(LogicalKeyboardKey.arrowDown): DirectionalFocusIntent(
      TraversalDirection.down,
      ignoreTextFields: false,
    ),
  };

  TextEditingController? _controller;
  FocusNode? _focusNode;
  late bool _isObscured;

  TextEditingController? get _effectiveController =>
      widget.controller ?? _controller;

  FocusNode get _effectiveFocusNode =>
      widget.focusNode ?? (_focusNode ??= FocusNode());

  @override
  NanoFloatingInputField get widget => super.widget as NanoFloatingInputField;

  @override
  void initState() {
    super.initState();
    _isObscured = widget.enablePasswordToggle ? true : widget.obscureText;
    if (widget.controller == null) {
      _controller = TextEditingController(text: widget.initialValue);
    } else {
      widget.controller!.addListener(_handleControllerChanged);
    }
    _effectiveFocusNode.addListener(_handleFocusChanged);
  }

  void _handleFocusChanged() {
    setState(() {});
  }

  @override
  void didUpdateWidget(NanoFloatingInputField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.enablePasswordToggle && widget.obscureText != oldWidget.obscureText) {
      _isObscured = widget.obscureText;
    } else if (widget.enablePasswordToggle && !oldWidget.enablePasswordToggle) {
      _isObscured = true;
    }

    if (widget.controller != oldWidget.controller) {
      oldWidget.controller?.removeListener(_handleControllerChanged);
      widget.controller?.addListener(_handleControllerChanged);

      if (oldWidget.controller != null && widget.controller == null) {
        _controller =
            TextEditingController.fromValue(oldWidget.controller!.value);
      } else if (widget.controller != null) {
        setValue(widget.controller!.text);
        if (oldWidget.controller == null) {
          _controller?.dispose();
          _controller = null;
        }
      }
    }
    if (widget.focusNode != oldWidget.focusNode) {
      oldWidget.focusNode?.removeListener(_handleFocusChanged);
      _focusNode?.removeListener(_handleFocusChanged);
      if (widget.focusNode != null && oldWidget.focusNode == null) {
        _focusNode?.dispose();
        _focusNode = null;
      }
      _effectiveFocusNode.addListener(_handleFocusChanged);
    }
  }

  @override
  void dispose() {
    widget.controller?.removeListener(_handleControllerChanged);
    _effectiveFocusNode.removeListener(_handleFocusChanged);
    _controller?.dispose();
    _focusNode?.dispose();
    super.dispose();
  }

  @override
  void reset() {
    super.reset();
    setState(() {
      _effectiveController?.text = widget.initialValue ?? '';
    });
  }

  void _handleControllerChanged() {
    if (_effectiveController?.text != value) {
      didChange(_effectiveController?.text);
    }
  }

  Widget buildWidget() {
    final p = NanoPalette.of(context);
    final hasError = this.hasError;
    final isFocused = _effectiveFocusNode.hasFocus;
    final focusBorderColor =
        p.isDark ? p.brandPrimary : const Color(0xFF8A5AF6);
    final errorColor =
        p.isDark ? p.dangerFg : const Color(0xFFFF4D4F);

    final isAndroid = Theme.of(context).platform == TargetPlatform.android;
    final textField = TextField(
      focusNode: _effectiveFocusNode,
      controller: _effectiveController,
      obscureText: widget.enablePasswordToggle
          ? _isObscured
          : widget.obscureText,
      keyboardType: widget.keyboardType,
      textInputAction: widget.textInputAction,
      onSubmitted: widget.onFieldSubmitted,
      readOnly: widget.readOnly,
      inputFormatters: widget.inputFormatters,
      style: TextStyle(
        fontSize: 15,
        color: p.textPrimary,
        fontWeight: FontWeight.w500,
      ),
      cursorColor: p.brandPrimary,
      decoration: InputDecoration(
        hintText: widget.hintText,
        hintStyle: TextStyle(
          color: p.textMuted,
          fontSize: 14,
          fontWeight: FontWeight.normal,
        ),
        filled: false,
        fillColor: Colors.transparent,
        focusColor: Colors.transparent,
        hoverColor: Colors.transparent,
        border: InputBorder.none,
        enabledBorder: InputBorder.none,
        focusedBorder: InputBorder.none,
        errorBorder: InputBorder.none,
        focusedErrorBorder: InputBorder.none,
        disabledBorder: InputBorder.none,
        isDense: true,
        contentPadding: EdgeInsets.zero,
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () {
            if (!_effectiveFocusNode.hasFocus) {
              _effectiveFocusNode.requestFocus();
            }
          },
          child: Container(
            height: widget.height,
            decoration: BoxDecoration(
              color: p.surface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: hasError
                    ? errorColor
                    : (isFocused ? focusBorderColor : p.border),
                width: hasError || isFocused ? 1.4 : 1.0,
              ),
              boxShadow: [
                BoxShadow(
                  color: hasError
                      ? errorColor.withValues(alpha: 0.1)
                      : (isFocused
                          ? focusBorderColor.withValues(alpha: 0.14)
                          : p.shadowColor),
                  blurRadius: isFocused ? 18 : 16,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Icon(
                  widget.prefixIcon,
                  color: hasError ? errorColor : p.brandPrimary,
                  size: 22,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: isAndroid
                      ? Shortcuts(
                          shortcuts: _androidSingleLineDpadShortcuts,
                          child: textField,
                        )
                      : textField,
                ),
                if (widget.suffixIcon != null)
                  widget.suffixIcon!
                else if (widget.enablePasswordToggle)
                  IconButton(
                    padding: EdgeInsets.zero,
                    constraints:
                        const BoxConstraints(minWidth: 40, minHeight: 40),
                    icon: Icon(
                      _isObscured
                          ? Icons.visibility_off_outlined
                          : Icons.visibility_outlined,
                      color: p.textMuted,
                      size: 20,
                    ),
                    onPressed: () =>
                        setState(() => _isObscured = !_isObscured),
                  ),
                if (widget.customTrailing != null) widget.customTrailing!,
              ],
            ),
          ),
        ),
        if (hasError && errorText != null)
          Padding(
            padding: const EdgeInsets.only(left: 14, top: 5),
            child: Text(
              errorText!,
              style: TextStyle(
                color: errorColor,
                fontSize: 12,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
      ],
    );
  }
}

/// Nano 专属邮箱输入卡片（单卡片结构，右侧支持垂直分割线 | 与 @ ⌄ 后缀快捷下拉选择胶囊）
class NanoEmailWithSuffixField extends StatefulWidget {
  final TextEditingController controller;
  final String? hintText;
  final List<String> allowedDomains;
  final String? selectedDomain;
  final ValueChanged<String>? onDomainSelected;
  final FormFieldValidator<String>? validator;
  final TextInputAction? textInputAction;
  final ValueChanged<String>? onFieldSubmitted;
  final double height;
  final FocusNode? focusNode;

  const NanoEmailWithSuffixField({
    super.key,
    required this.controller,
    this.hintText,
    this.allowedDomains = const [],
    this.selectedDomain,
    this.onDomainSelected,
    this.validator,
    this.textInputAction = TextInputAction.next,
    this.onFieldSubmitted,
    this.height = 54.0,
    this.focusNode,
  });

  @override
  State<NanoEmailWithSuffixField> createState() =>
      _NanoEmailWithSuffixFieldState();
}

class _NanoEmailWithSuffixFieldState extends State<NanoEmailWithSuffixField> {
  late List<TextInputFormatter>? _suffixFormatters;

  @override
  void initState() {
    super.initState();
    _suffixFormatters = _buildSuffixFormatters();
    _cleanAndSyncInitialText();
  }

  @override
  void didUpdateWidget(NanoEmailWithSuffixField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.allowedDomains.isEmpty != oldWidget.allowedDomains.isEmpty) {
      _suffixFormatters = _buildSuffixFormatters();
    }
  }

  List<TextInputFormatter>? _buildSuffixFormatters() {
    if (widget.allowedDomains.isEmpty) return null;
    return [
      TextInputFormatter.withFunction((oldValue, newValue) {
        if (!newValue.text.contains('@')) {
          return newValue;
        }
        final parts = newValue.text.split('@');
        final username = parts.first.trim();
        final domain = parts.length > 1 ? parts[1].trim() : '';
        // 1. 若输入的域名在白名单中，自动联动选中该域名，并保持输入框内仅展示用户名
        if (domain.isNotEmpty && widget.allowedDomains.contains(domain)) {
          widget.onDomainSelected?.call(domain);
          return TextEditingValue(
            text: username,
            selection: TextSelection.collapsed(offset: username.length),
          );
        }
        // 2. 若仅输入了单个 @ 符号，自动吸收（因为右侧下拉框已自带 @）
        if (domain.isEmpty) {
          return TextEditingValue(
            text: username,
            selection: TextSelection.collapsed(offset: username.length),
          );
        }
        // 3. 若输入的域名不在白名单中（如 @gmail.com），保留原文本以便表单校验准确报错提示
        return newValue;
      }),
    ];
  }

  void _cleanAndSyncInitialText() {
    if (widget.allowedDomains.isEmpty) return;
    final text = widget.controller.text;
    if (text.contains('@')) {
      final parts = text.split('@');
      final username = parts.first.trim();
      final domain = parts.length > 1 ? parts[1].trim() : '';
      if (domain.isNotEmpty && widget.allowedDomains.contains(domain)) {
        widget.onDomainSelected?.call(domain);
      }
      widget.controller.text = username;
      widget.controller.selection =
          TextSelection.collapsed(offset: username.length);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = NanoPalette.of(context);
    final hasSuffix = widget.allowedDomains.isNotEmpty;
    final displayDomain = (widget.selectedDomain != null &&
            widget.selectedDomain!.isNotEmpty)
        ? widget.selectedDomain!
        : (widget.allowedDomains.isNotEmpty ? widget.allowedDomains.first : '');

    return NanoFloatingInputField(
      controller: widget.controller,
      hintText: widget.hintText,
      prefixIcon: Icons.mail_outline_rounded,
      keyboardType: TextInputType.emailAddress,
      textInputAction: widget.textInputAction,
      validator: widget.validator,
      onFieldSubmitted: widget.onFieldSubmitted,
      height: widget.height,
      focusNode: widget.focusNode,
      inputFormatters: _suffixFormatters,
      customTrailing: hasSuffix
          ? Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                // 垂直分割线 |
                Container(
                  height: 20,
                  width: 1,
                  margin: const EdgeInsets.only(left: 6, right: 8),
                  color: p.divider,
                ),
                // 后缀快捷下拉选择胶囊 ( @domain ⌄ )
                PopupMenuButton<String>(
                  tooltip: '',
                  position: PopupMenuPosition.under,
                  offset: const Offset(0, 6),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                    side: BorderSide(color: p.border),
                  ),
                  color: p.surfaceElevated,
                  surfaceTintColor: Colors.transparent,
                  elevation: 6,
                  shadowColor: p.shadowColor,
                  onSelected: (domain) {
                    widget.onDomainSelected?.call(domain);
                  },
                  itemBuilder: (context) {
                      return widget.allowedDomains.map((domain) {
                        final isSelected = displayDomain == domain;
                        return PopupMenuItem<String>(
                          value: domain,
                          height: 42,
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                '@$domain',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: isSelected
                                      ? FontWeight.bold
                                      : FontWeight.w500,
                                  color: isSelected
                                      ? p.brandPrimary
                                      : p.textPrimary,
                                ),
                              ),
                              if (isSelected) ...[
                                const SizedBox(width: 12),
                                Icon(
                                  Icons.check_rounded,
                                  size: 16,
                                  color: p.brandPrimary,
                                ),
                              ],
                            ],
                          ),
                        );
                      }).toList();
                    },
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(16),
                      child: Container(
                        height: 32,
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        decoration: BoxDecoration(
                          color: p.surfaceSoft,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 130),
                              child: Text(
                                '@$displayDomain',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: p.brandPrimary,
                                ),
                              ),
                            ),
                            const SizedBox(width: 4),
                            Icon(
                              Icons.keyboard_arrow_down_rounded,
                              color: p.brandPrimary,
                              size: 18,
                            ),
                          ],
                        ),
                      ),
                    ),
                ),
              ],
            )
          : null,
    );
  }
}

/// Nano 专属高饱和渐变药丸操作按钮（右侧内嵌半透明圆形箭头辅助钮）
class NanoGradientArrowButton extends StatelessWidget {
  final String text;
  final VoidCallback? onPressed;
  final bool isLoading;

  const NanoGradientArrowButton({
    super.key,
    required this.text,
    required this.onPressed,
    this.isLoading = false,
  });

  @override
  Widget build(BuildContext context) {
    final disabled = onPressed == null || isLoading;
    final p = NanoPalette.of(context);
    final disabledGradient = p.isDark
        ? const LinearGradient(
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
            colors: [Color(0xFF392E5C), Color(0xFF30264F)],
          )
        : const LinearGradient(
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
            colors: [Color(0xFFC7B8F5), Color(0xFFBCB1F5)],
          );

    return Container(
      height: 54,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(999),
        gradient: disabled
            ? disabledGradient
            : NanoColors.storeBtnGradientOf(context),
        boxShadow: disabled
            ? null
            : [
                BoxShadow(
                  color: NanoColors.storeBtnShadowOf(context),
                  blurRadius: 20,
                  offset: const Offset(0, 8),
                ),
              ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(999),
        child: InkWell(
          onTap: disabled ? null : onPressed,
          borderRadius: BorderRadius.circular(999),
          focusColor: const Color(0x47FFFFFF),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18),
            child: Row(
              children: [
                const SizedBox(width: 34), // 占位保持文字绝对居中
                Expanded(
                  child: Center(
                    child: isLoading
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.2,
                              valueColor: AlwaysStoppedAnimation<Color>(
                                Colors.white,
                              ),
                            ),
                          )
                        : Text(
                            text,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 1.2,
                            ),
                          ),
                  ),
                ),
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.white.withValues(alpha: 0.22),
                  ),
                  child: const Icon(
                    Icons.arrow_forward_rounded,
                    color: Colors.white,
                    size: 18,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Nano 通用紫蓝渐变高阶操作按钮（支持图标、全宽、圆角定制）
class NanoGradientButton extends StatelessWidget {
  final String text;
  final VoidCallback? onPressed;
  final bool isLoading;
  final Widget? icon;
  final double height;
  final double borderRadius;
  final bool isFullWidth;
  final double fontSize;
  final EdgeInsetsGeometry? padding;

  const NanoGradientButton({
    super.key,
    required this.text,
    required this.onPressed,
    this.isLoading = false,
    this.icon,
    this.height = 50,
    this.borderRadius = 999,
    this.isFullWidth = true,
    this.fontSize = 15,
    this.padding,
  });

  @override
  Widget build(BuildContext context) {
    final disabled = onPressed == null || isLoading;
    final p = NanoPalette.of(context);
    final disabledGradient = p.isDark
        ? const LinearGradient(
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
            colors: [Color(0xFF392E5C), Color(0xFF30264F)],
          )
        : const LinearGradient(
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
            colors: [Color(0xFFC7B8F5), Color(0xFFBCB1F5)],
          );

    final buttonContent = Row(
      mainAxisSize: isFullWidth ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (isLoading)
          const SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
            ),
          )
        else ...[
          if (icon != null) ...[
            icon!,
            const SizedBox(width: 8),
          ],
          Text(
            text,
            style: TextStyle(
              color: Colors.white,
              fontSize: fontSize,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.3,
            ),
          ),
        ],
      ],
    );

    return Container(
      width: isFullWidth ? double.infinity : null,
      height: height,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(borderRadius),
        gradient: disabled
            ? disabledGradient
            : NanoColors.storeBtnGradientOf(context),
        boxShadow: disabled
            ? null
            : [
                BoxShadow(
                  color: NanoColors.storeBtnShadowOf(context),
                  blurRadius: 16,
                  offset: const Offset(0, 6),
                ),
              ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(borderRadius),
        child: InkWell(
          onTap: disabled ? null : onPressed,
          borderRadius: BorderRadius.circular(borderRadius),
          focusColor: const Color(0x47FFFFFF),
          child: Padding(
            padding: padding ?? const EdgeInsets.symmetric(horizontal: 20),
            child: Center(
              widthFactor: isFullWidth ? null : 1.0,
              child: buttonContent,
            ),
          ),
        ),
      ),
    );
  }
}

/// Nano 邮箱验证码输入卡片（局部订阅倒计时状态，避免每秒触发整页重建）
class NanoEmailVerifyCodeField extends ConsumerWidget {
  final String scene;
  final TextEditingController controller;
  final TextEditingController emailController;
  final String? selectedEmailDomain;

  const NanoEmailVerifyCodeField({
    super.key,
    required this.scene,
    required this.controller,
    required this.emailController,
    required this.selectedEmailDomain,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = NanoPalette.of(context);
    final (isSending, countdown) = ref.watch(
      emailVerificationProvider(scene).select(
        (c) => (c.state.sending, c.state.secondsRemaining),
      ),
    );
    final isCooling = countdown > 0;

    return NanoFloatingInputField(
      controller: controller,
      hintText: t.auth.verificationCodeHint,
      prefixIcon: Icons.mail_lock_outlined,
      keyboardType: TextInputType.number,
      textInputAction: TextInputAction.next,
      validator: (value) {
        if (value == null || value.trim().isEmpty) {
          return t.auth.validation.verificationCodeRequired;
        }
        return null;
      },
      customTrailing: Padding(
        padding: const EdgeInsets.only(right: 2),
        child: TextButton(
          onPressed: isCooling
              ? null
              : () => _sendEmailVerificationCode(context, ref),
          style: TextButton.styleFrom(
            backgroundColor: isCooling
                ? (p.isDark ? p.borderSubtle : const Color(0xFFF3F2F8))
                : p.surfaceSoft,
            foregroundColor: isCooling ? p.textMuted : p.brandPrimary,
            padding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 8,
            ),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          child: isSending
              ? SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    valueColor: AlwaysStoppedAnimation<Color>(
                      p.brandPrimary,
                    ),
                  ),
                )
              : Text(
                  isCooling
                      ? '$countdown${t.general.sec}'
                      : t.auth.sendVerificationCode,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
        ),
      ),
    );
  }

  Future<void> _sendEmailVerificationCode(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final rawText = emailController.text.trim();
    if (rawText.isEmpty) {
      showNanoSnackBar(context, t.auth.validation.emailRequired, isError: true);
      return;
    }

    final config = ref.read(globalStoreProvider).config;
    final allowedDomains = resolveNanoAllowedDomains(config);
    if (allowedDomains.isNotEmpty && rawText.contains('@')) {
      final domain = rawText.split('@').last.trim();
      if (!allowedDomains.contains(domain)) {
        showNanoSnackBar(
          context,
          t.auth.validation.domainNotSupported(domain: domain),
          isError: true,
        );
        return;
      }
    }

    final finalEmail = resolveNanoEmailWithDomain(
      rawText: rawText,
      config: config,
      selectedDomain: selectedEmailDomain,
    );

    try {
      await ref.read(emailVerificationProvider(scene)).send(finalEmail);
      if (!context.mounted) return;
      showNanoSnackBar(context, t.auth.verificationCodeSent);
    } catch (error) {
      if (!context.mounted) return;
      showNanoSnackBar(
        context,
        formatActionError(t.auth.verificationCodeSendFailed, error),
        isError: true,
      );
    }
  }
}

/// Nano 专属认证页脚手架（对齐参考截图画布、返回键与协议脚注）
class NanoAuthScaffold extends StatelessWidget {
  final String title;
  final String subtitle;
  final Widget formBody;
  final Widget? bottomLinks;
  final VoidCallback? onBack;
  final bool showLegalFooter;

  const NanoAuthScaffold({
    super.key,
    required this.title,
    required this.subtitle,
    required this.formBody,
    this.bottomLinks,
    this.onBack,
    this.showLegalFooter = false,
  });

  @override
  Widget build(BuildContext context) {
    final p = NanoPalette.of(context);
    final showDesktopBg = NanoDesktopBackgroundScope.isActiveOf(context);
    return Scaffold(
      backgroundColor: showDesktopBg ? Colors.transparent : p.bgCanvas,
      body: Stack(
        children: [
          // ── 背景微紫柔和漫反射环境光晕 ──
          Positioned(
            top: -60,
            left: -60,
            child: IgnorePointer(
              child: RepaintBoundary(
                child: SizedBox(
                  width: 240,
                  height: 240,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: p.brandPrimary
                          .withValues(alpha: p.isDark ? 0.14 : 0.06),
                    ),
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            bottom: 40,
            right: -60,
            child: IgnorePointer(
              child: RepaintBoundary(
                child: SizedBox(
                  width: 260,
                  height: 260,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: p.brandPrimary
                          .withValues(alpha: p.isDark ? 0.10 : 0.04),
                    ),
                  ),
                ),
              ),
            ),
          ),

          // ── 核心内容滚动区域 ──
          SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final isWideScreen = constraints.maxWidth > 600;
                final hideLogo =
                    PlatformUtils.isDesktop || constraints.maxHeight < 600;
                const cardWidth = 460.0;

                return Column(
                  children: [
                    // ── 顶部导航栏（左上角返回按钮） ──
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 8,
                      ),
                      child: Row(
                        children: [
                          IconButton(
                            icon: Icon(
                              Icons.arrow_back_ios_new_rounded,
                              size: 20,
                              color: p.textPrimary,
                            ),
                            onPressed: onBack ??
                                () {
                                  if (context.canPop()) {
                                    context.pop();
                                  } else {
                                    context.go('/home');
                                  }
                                },
                            tooltip: t.general.back,
                          ),
                          const Spacer(),
                        ],
                      ),
                    ),

                    // ── 表单主体（移动端自然延展，桌面端优雅居中） ──
                    Expanded(
                      child: Center(
                        child: SingleChildScrollView(
                          padding: EdgeInsets.symmetric(
                            horizontal: isWideScreen ? 32 : 24,
                            vertical: 16,
                          ),
                          child: ConstrainedBox(
                            constraints: BoxConstraints(maxWidth: cardWidth),
                            child: isWideScreen
                                ? Card(
                                    elevation: 0,
                                    color: p.surface,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(28),
                                      side: BorderSide(
                                        color: p.border,
                                        width: 1,
                                      ),
                                    ),
                                    child: Padding(
                                      padding: const EdgeInsets.all(36),
                                      child: _buildInnerContent(
                                        context,
                                        p,
                                        hideLogo: hideLogo,
                                      ),
                                    ),
                                  )
                                : _buildInnerContent(
                                    context,
                                    p,
                                    hideLogo: hideLogo,
                                  ),
                          ),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInnerContent(
    BuildContext context,
    NanoPalette p, {
    required bool hideLogo,
  }) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // ── 方案 A：Logo 与双星轨（桌面端或电视横屏等矮视口隐藏，确保一屏可完整操作） ──
        if (!hideLogo) ...[
          const Center(child: LogoWithOrbits(size: 160)),
          const SizedBox(height: 16),
        ],

        // ── 标题与副标 ──
        Text(
          title,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 26,
            fontWeight: FontWeight.bold,
            color: p.textPrimary,
            letterSpacing: -0.3,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          subtitle,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 13,
            color: p.textMuted,
            fontWeight: FontWeight.w400,
          ),
        ),
        const SizedBox(height: 28),

        // ── 核心表单区域 ──
        formBody,

        // ── 辅助链接（忘记密码 / 切换注册等） ──
        if (bottomLinks != null) ...[
          const SizedBox(height: 14),
          bottomLinks!,
        ],

        // ── 协议脚注（随内容自然排版，不固定在屏幕底部） ──
        if (showLegalFooter) ...[
          const SizedBox(height: 24),
          const _NanoLegalFooter(),
        ],
      ],
    );
  }
}

/// 协议脚注独立组件：持有并正确释放 TapGestureRecognizer，避免 build 期重复分配泄漏
class _NanoLegalFooter extends StatefulWidget {
  const _NanoLegalFooter();

  @override
  State<_NanoLegalFooter> createState() => _NanoLegalFooterState();
}

class _NanoLegalFooterState extends State<_NanoLegalFooter> {
  late final TapGestureRecognizer _termsRecognizer;
  late final TapGestureRecognizer _privacyRecognizer;

  @override
  void initState() {
    super.initState();
    _termsRecognizer = TapGestureRecognizer()..onTap = _openTerms;
    _privacyRecognizer = TapGestureRecognizer()..onTap = _openPrivacy;
  }

  void _openTerms() {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const NanoTermsPage()),
    );
  }

  void _openPrivacy() {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const NanoPrivacyPolicyPage()),
    );
  }

  @override
  void dispose() {
    _termsRecognizer.dispose();
    _privacyRecognizer.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = NanoPalette.of(context);
    return Center(
      child: RichText(
        textAlign: TextAlign.center,
        text: TextSpan(
          style: TextStyle(
            fontSize: 11,
            color: p.textMuted,
            height: 1.4,
          ),
          children: [
            TextSpan(text: t.auth.agreement.prefix),
            TextSpan(
              text: t.auth.agreement.terms,
              style: TextStyle(
                color: p.brandPrimary,
                fontWeight: FontWeight.w600,
              ),
              recognizer: _termsRecognizer,
            ),
            TextSpan(text: t.auth.agreement.and),
            TextSpan(
              text: t.auth.agreement.privacy,
              style: TextStyle(
                color: p.brandPrimary,
                fontWeight: FontWeight.w600,
              ),
              recognizer: _privacyRecognizer,
            ),
          ],
        ),
      ),
    );
  }
}
