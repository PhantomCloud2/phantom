import 'package:phantom/state/email_verification.dart';
import 'package:phantom/config/brand_ui_config.dart';
import 'package:phantom/view/shared/presentation/errors.dart';

import 'package:material_ui/material_ui.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:phantom/gen/translations.g.dart';
import 'package:phantom/state/providers.dart';
import 'package:phantom/view/shared/presentation/ui_utils.dart';
import 'package:phantom/view/phantom/utils/auth_navigation.dart';
import 'package:go_router/go_router.dart';

class RegisterPage extends ConsumerStatefulWidget {
  const RegisterPage({super.key});

  @override
  ConsumerState<RegisterPage> createState() => _RegisterPageState();
}

class _RegisterPageState extends ConsumerState<RegisterPage> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  String? _selectedEmailDomain;
  final _emailVerificationCodeController = TextEditingController();

  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  final _inviteCodeController = TextEditingController();
  bool _isLoading = false;
  bool get _isSendingVerificationCode =>
      ref.read(emailVerificationProvider('register')).state.sending;
  int get _verificationCodeCountdown =>
      ref.read(emailVerificationProvider('register')).state.secondsRemaining;

  @override
  Widget build(BuildContext context) {
    ref.watch(emailVerificationProvider('register'));
    final store = ref.watch(globalStoreProvider);
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    final allowedDomains = store.config?.emailWhitelistDomains ?? const [];

    final currentDomain =
        (_selectedEmailDomain != null &&
            allowedDomains.contains(_selectedEmailDomain))
        ? _selectedEmailDomain
        : (allowedDomains.isNotEmpty ? allowedDomains.first : null);

    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              colorScheme.primary.withValues(alpha: 0.1),
              colorScheme.secondary.withValues(alpha: 0.05),
            ],
          ),
        ),
        child: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final isWideScreen = constraints.maxWidth > 600;
              final cardWidth = authCardWidth(context, constraints);
              return Center(
                child: SingleChildScrollView(
                  padding: EdgeInsets.symmetric(
                    horizontal: isWideScreen ? 32 : 16,
                    vertical: 24,
                  ),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: cardWidth),
                    child: Card(
                      elevation: 8,
                      shadowColor: colorScheme.shadow.withValues(alpha: 0.2),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Padding(
                        padding: EdgeInsets.all(isWideScreen ? 40 : 24),
                        child: Form(
                          key: _formKey,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              // Logo 和标题区域
                              Column(
                                children: [
                                  Image.asset(
                                    BrandUiConfig.logoTitle,
                                    width: 80,
                                    height: 80,
                                  ),
                                  const SizedBox(height: 16),
                                  Text(
                                    t.auth.register.createAccount,
                                    style: theme.textTheme.headlineMedium
                                        ?.copyWith(
                                          fontWeight: FontWeight.bold,
                                          color: colorScheme.onSurface,
                                        ),
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    t.auth.register.subtitle,
                                    style: theme.textTheme.bodyMedium?.copyWith(
                                      color: colorScheme.onSurface.withValues(
                                        alpha: 0.7,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 32),
                              // 邮箱输入框
                              if (store.config?.emailWhitelistSuffix == 0 ||
                                  allowedDomains.isEmpty)
                                TextFormField(
                                  controller: _emailController,
                                  keyboardType: TextInputType.emailAddress,
                                  textInputAction: TextInputAction.next,
                                  decoration: InputDecoration(
                                    labelText: t.auth.emailLabel,
                                    hintText: t.auth.emailHint,
                                    prefixIcon: Icon(
                                      Icons.email_outlined,
                                      color: colorScheme.primary,
                                    ),
                                    border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    enabledBorder: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(12),
                                      borderSide: BorderSide(
                                        color: colorScheme.outline.withValues(
                                          alpha: 0.5,
                                        ),
                                      ),
                                    ),
                                    focusedBorder: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(12),
                                      borderSide: BorderSide(
                                        color: colorScheme.primary,
                                        width: 2,
                                      ),
                                    ),
                                    filled: true,
                                    fillColor: colorScheme.surface,
                                  ),
                                  validator: (value) {
                                    if (value == null || value.isEmpty) {
                                      return t.auth.validation.emailRequired;
                                    }
                                    if (!RegExp(
                                      r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$',
                                    ).hasMatch(value)) {
                                      return t.auth.validation.emailInvalid;
                                    }
                                    return null;
                                  },
                                )
                              else
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Expanded(
                                      child: TextFormField(
                                        controller: _emailController,
                                        keyboardType:
                                            TextInputType.emailAddress,
                                        textInputAction: TextInputAction.next,
                                        decoration: InputDecoration(
                                          labelText: t.auth.emailLabel,
                                          hintText: t.auth.emailHint,
                                          prefixIcon: Icon(
                                            Icons.email_outlined,
                                            color: colorScheme.primary,
                                          ),
                                          suffixIcon: Icon(
                                            Icons.alternate_email,
                                            color: colorScheme.primary
                                                .withValues(alpha: 0.7),
                                          ),
                                          border: OutlineInputBorder(
                                            borderRadius: BorderRadius.circular(
                                              12,
                                            ),
                                          ),
                                          enabledBorder: OutlineInputBorder(
                                            borderRadius: BorderRadius.circular(
                                              12,
                                            ),
                                            borderSide: BorderSide(
                                              color: colorScheme.outline
                                                  .withValues(alpha: 0.5),
                                            ),
                                          ),
                                          focusedBorder: OutlineInputBorder(
                                            borderRadius: BorderRadius.circular(
                                              12,
                                            ),
                                            borderSide: BorderSide(
                                              color: colorScheme.primary,
                                              width: 2,
                                            ),
                                          ),
                                          filled: true,
                                          fillColor: colorScheme.surface,
                                        ),
                                        validator: (value) {
                                          if (value == null || value.isEmpty) {
                                            return t
                                                .auth
                                                .validation
                                                .emailRequired;
                                          }
                                          return null;
                                        },
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Container(
                                      height: 56,
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 12,
                                      ),
                                      decoration: BoxDecoration(
                                        border: Border.all(
                                          color: colorScheme.outline
                                              .withValues(alpha: 0.5),
                                        ),
                                        borderRadius: BorderRadius.circular(12),
                                        color: colorScheme.surface,
                                      ),
                                      child: DropdownButtonHideUnderline(
                                        child: DropdownButton<String>(
                                          value: currentDomain,
                                          icon: Icon(
                                            Icons.arrow_drop_down,
                                            color: colorScheme.onSurface
                                                .withValues(alpha: 0.7),
                                          ),
                                          borderRadius: BorderRadius.circular(
                                            12,
                                          ),
                                          dropdownColor: colorScheme.surface,
                                          style: theme.textTheme.bodyMedium
                                              ?.copyWith(
                                                color: colorScheme.onSurface,
                                              ),
                                          items: allowedDomains.map((
                                            String domain,
                                          ) {
                                            return DropdownMenuItem<String>(
                                              value: domain,
                                              child: Text(domain),
                                            );
                                          }).toList(),
                                          onChanged: (String? newValue) {
                                            if (newValue != null) {
                                              setState(() {
                                                _selectedEmailDomain = newValue;
                                              });
                                            }
                                          },
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              if (store.config?.isEmailVerify == 1) ...[
                                const SizedBox(height: 20),
                                Row(
                                  children: [
                                    Expanded(
                                      child: TextFormField(
                                        controller:
                                            _emailVerificationCodeController,
                                        keyboardType: TextInputType.number,
                                        textInputAction: TextInputAction.next,
                                        decoration: InputDecoration(
                                          labelText:
                                              t.auth.emailVerificationCode,
                                          hintText: t.auth.verificationCodeHint,
                                          prefixIcon: Icon(
                                            Icons.mail_lock_outlined,
                                            color: colorScheme.primary,
                                          ),
                                          border: OutlineInputBorder(
                                            borderRadius: BorderRadius.circular(
                                              12,
                                            ),
                                          ),
                                          enabledBorder: OutlineInputBorder(
                                            borderRadius: BorderRadius.circular(
                                              12,
                                            ),
                                            borderSide: BorderSide(
                                              color: colorScheme.outline
                                                  .withValues(alpha: 0.5),
                                            ),
                                          ),
                                          focusedBorder: OutlineInputBorder(
                                            borderRadius: BorderRadius.circular(
                                              12,
                                            ),
                                            borderSide: BorderSide(
                                              color: colorScheme.primary,
                                              width: 2,
                                            ),
                                          ),
                                          filled: true,
                                          fillColor: colorScheme.surface,
                                        ),
                                        validator: (value) {
                                          if (value == null || value.isEmpty) {
                                            return t
                                                .auth
                                                .validation
                                                .verificationCodeRequired;
                                          }
                                          return null;
                                        },
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    SizedBox(
                                      height: 48,
                                      child: FilledButton(
                                        onPressed:
                                            _verificationCodeCountdown > 0
                                            ? null
                                            : () async {
                                                await _sendEmailVerificationCode();
                                              },
                                        style: FilledButton.styleFrom(
                                          backgroundColor:
                                              _verificationCodeCountdown > 0
                                              ? colorScheme.outline.withValues(
                                                  alpha: 0.3,
                                                )
                                              : colorScheme.primary,
                                          foregroundColor:
                                              _verificationCodeCountdown > 0
                                              ? colorScheme.onSurface
                                                    .withValues(alpha: 0.6)
                                              : colorScheme.onPrimary,
                                          shape: RoundedRectangleBorder(
                                            borderRadius: BorderRadius.circular(
                                              12,
                                            ),
                                          ),
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 16,
                                          ),
                                        ),
                                        child: _isSendingVerificationCode
                                            ? SizedBox(
                                                width: 16,
                                                height: 16,
                                                child: CircularProgressIndicator(
                                                  strokeWidth: 2,
                                                  valueColor:
                                                      AlwaysStoppedAnimation<
                                                        Color
                                                      >(colorScheme.onPrimary),
                                                ),
                                              )
                                            : Text(
                                                _verificationCodeCountdown > 0
                                                    ? '$_verificationCodeCountdown${t.general.sec}'
                                                    : t
                                                          .auth
                                                          .sendVerificationCode,
                                                style: const TextStyle(
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.w500,
                                                ),
                                              ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                              const SizedBox(height: 20),

                              // 密码输入框
                              TextFormField(
                                controller: _passwordController,
                                textInputAction: TextInputAction.next,
                                decoration: InputDecoration(
                                  labelText: t.auth.passwordLabel,
                                  hintText: t.auth.login.passwordHint,
                                  prefixIcon: Icon(
                                    Icons.lock_outline,
                                    color: colorScheme.primary,
                                  ),
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  enabledBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(12),
                                    borderSide: BorderSide(
                                      color: colorScheme.outline.withValues(
                                        alpha: 0.5,
                                      ),
                                    ),
                                  ),
                                  focusedBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(12),
                                    borderSide: BorderSide(
                                      color: colorScheme.primary,
                                      width: 2,
                                    ),
                                  ),
                                  filled: true,
                                  fillColor: colorScheme.surface,
                                ),
                                obscureText: true,
                                validator: (value) {
                                  if (value == null || value.isEmpty) {
                                    return t.auth.validation.passwordRequired;
                                  }
                                  if (value.length < 8) {
                                    return t.auth.validation.passwordMinLength;
                                  }
                                  return null;
                                },
                              ),
                              const SizedBox(height: 20),

                              // 确认密码输入框
                              TextFormField(
                                controller: _confirmPasswordController,
                                textInputAction: TextInputAction.next,
                                decoration: InputDecoration(
                                  labelText: t.auth.confirmPasswordLabel,
                                  hintText: t.auth.confirmPasswordHint,
                                  prefixIcon: Icon(
                                    Icons.lock_outline,
                                    color: colorScheme.primary,
                                  ),
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  enabledBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(12),
                                    borderSide: BorderSide(
                                      color: colorScheme.outline.withValues(
                                        alpha: 0.5,
                                      ),
                                    ),
                                  ),
                                  focusedBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(12),
                                    borderSide: BorderSide(
                                      color: colorScheme.primary,
                                      width: 2,
                                    ),
                                  ),
                                  filled: true,
                                  fillColor: colorScheme.surface,
                                ),
                                obscureText: true,
                                validator: (value) {
                                  if (value == null || value.isEmpty) {
                                    return t
                                        .auth
                                        .validation
                                        .confirmPasswordRequired;
                                  }
                                  if (value != _passwordController.text) {
                                    return t.auth.validation.passwordMismatch;
                                  }
                                  return null;
                                },
                              ),
                              const SizedBox(height: 20),

                              // 邀请码输入框
                              TextFormField(
                                controller: _inviteCodeController,
                                textInputAction: TextInputAction.done,
                                decoration: InputDecoration(
                                  labelText:
                                      '${t.auth.register.inviteCodeLabel} (${(store.config?.isInviteForce) == 1 ? t.auth.register.inviteCodeRequired : t.auth.register.inviteCodeOptional})',
                                  hintText: t.auth.register.inviteCodeHint,
                                  prefixIcon: Icon(
                                    Icons.turned_in_not_outlined,
                                    color: colorScheme.primary,
                                  ),
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  enabledBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(12),
                                    borderSide: BorderSide(
                                      color: colorScheme.outline.withValues(
                                        alpha: 0.5,
                                      ),
                                    ),
                                  ),
                                  focusedBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(12),
                                    borderSide: BorderSide(
                                      color: colorScheme.primary,
                                      width: 2,
                                    ),
                                  ),
                                  filled: true,
                                  fillColor: colorScheme.surface,
                                ),
                                onFieldSubmitted: (_) => _handleReg(),
                                validator: (value) {
                                  if ((store.config?.isInviteForce) == 1) {
                                    if (value == null || (value.isEmpty)) {
                                      return t
                                          .auth
                                          .validation
                                          .inviteCodeRequired;
                                    }
                                  }
                                  return null;
                                },
                              ),
                              const SizedBox(height: 24),

                              // 注册按钮
                              SizedBox(
                                height: 52,
                                child: FilledButton(
                                  onPressed: _isLoading ? null : _handleReg,
                                  style: FilledButton.styleFrom(
                                    backgroundColor: colorScheme.primary,
                                    foregroundColor: colorScheme.onPrimary,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    elevation: 2,
                                  ),
                                  child: _isLoading
                                      ? SizedBox(
                                          width: 24,
                                          height: 24,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            valueColor:
                                                AlwaysStoppedAnimation<Color>(
                                                  colorScheme.onPrimary,
                                                ),
                                          ),
                                        )
                                      : Text(
                                          t.auth.register.registerButton,
                                          style: theme.textTheme.titleMedium
                                              ?.copyWith(
                                                fontWeight: FontWeight.w600,
                                                color: colorScheme.onPrimary,
                                              ),
                                        ),
                                ),
                              ),
                              const SizedBox(height: 24),

                              // 分割线
                              Row(
                                children: [
                                  Expanded(
                                    child: Divider(
                                      color: colorScheme.outline.withValues(
                                        alpha: 0.3,
                                      ),
                                    ),
                                  ),
                                  Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 16,
                                    ),
                                    child: Text(
                                      t.auth.or,
                                      style: theme.textTheme.bodySmall
                                          ?.copyWith(
                                            color: colorScheme.onSurface
                                                .withValues(alpha: 0.6),
                                          ),
                                    ),
                                  ),
                                  Expanded(
                                    child: Divider(
                                      color: colorScheme.outline.withValues(
                                        alpha: 0.3,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 24),

                              // 登录和重置密码按钮
                              Flex(
                                direction: isWideScreen
                                    ? Axis.horizontal
                                    : Axis.vertical,
                                children: [
                                  wrapAuthButton(
                                    isWideScreen: isWideScreen,
                                    child: TextButton(
                                      onPressed: () =>
                                          navigateToAuth(context, '/login'),
                                      style: TextButton.styleFrom(
                                        padding: const EdgeInsets.symmetric(
                                          vertical: 12,
                                        ),
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(
                                            8,
                                          ),
                                        ),
                                      ),
                                      child: Text(
                                        isWideScreen
                                            ? t.auth.login.loginButton
                                            : t.auth.alreadyHaveAccount,
                                        style: TextStyle(
                                          color: colorScheme.primary,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                    ),
                                  ),
                                  SizedBox(
                                    width: isWideScreen ? 16 : 0,
                                    height: isWideScreen ? 0 : 8,
                                  ),
                                  wrapAuthButton(
                                    isWideScreen: isWideScreen,
                                    child: TextButton(
                                      onPressed: () =>
                                          navigateToAuth(context, '/reset'),
                                      style: TextButton.styleFrom(
                                        padding: const EdgeInsets.symmetric(
                                          vertical: 12,
                                        ),
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(
                                            8,
                                          ),
                                        ),
                                      ),
                                      child: Text(
                                        isWideScreen
                                            ? t.auth.reset.pageTitle
                                            : t.auth.forgotPasswordReset,
                                        style: TextStyle(
                                          color: colorScheme.primary,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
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

  String _getFinalEmail() => ref
      .read(sessionControllerProvider)
      .normalizeRegistrationEmail(_emailController.text, _selectedEmailDomain);

  // 发送验证码
  Future<void> _sendEmailVerificationCode() async {
    try {
      await ref
          .read(emailVerificationProvider('register'))
          .send(_getFinalEmail());
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(t.auth.verificationCodeSent)));
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(
        SnackBar(
          content: Text(
            formatActionError(t.auth.verificationCodeSendFailed, error),
          ),
        ),
      );
    }
  }

  Future<void> _handleReg() async {
    if (_formKey.currentState!.validate()) {
      setState(() {
        _isLoading = true;
      });

      try {
        // 模拟网络延迟
        // await Future.delayed(const Duration(seconds: 1));
        String finalEmail = _getFinalEmail();

        await ref
            .read(sessionControllerProvider)
            .register(
              email: finalEmail,
              password: _passwordController.text,
              emailCode: _emailVerificationCodeController.text,
              inviteCode: _inviteCodeController.text,
              domain: _selectedEmailDomain,
            );

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(t.auth.register.registerSuccess)),
          );
          context.go('/home');
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                formatActionError(t.auth.register.registerFailed, e),
              ),
            ),
          );
        }
      } finally {
        if (mounted) {
          setState(() {
            _isLoading = false;
          });
        }
      }
    }
  }

  @override
  void dispose() {
    _emailController.dispose();
    _emailVerificationCodeController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    _inviteCodeController.dispose();
    super.dispose();
  }
}
