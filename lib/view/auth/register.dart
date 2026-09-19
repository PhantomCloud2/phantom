import 'dart:async';

import 'package:flutter/material.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:phantom/gen/translations.g.dart';
import 'package:phantom/services/apis/auth.dart';
import 'package:phantom/services/pow_service.dart';
import 'package:phantom/store/providers.dart';
import 'package:phantom/utils/index.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:go_router/go_router.dart';

final authService = AuthService();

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
  bool _isSendingVerificationCode = false;
  int _verificationCodeCountdown = 0;
  Timer? _verificationCodeTimer;

  @override
  void initState() {
    super.initState();
    _checkLogin();
  }

  @override
  Widget build(BuildContext context) {
    final store = ref.watch(globalStoreProvider);
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final w = MediaQuery.of(context).size.width;

    final suffixConfig = store.config?.emailWhitelistSuffix;
    final List<String> allowedDomains = suffixConfig is List
        ? suffixConfig.map((e) => e.toString()).toList()
        : const [];

    final currentDomain = (_selectedEmailDomain != null &&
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
              colorScheme.primary.withOpacity(0.1),
              colorScheme.secondary.withOpacity(0.05),
            ],
          ),
        ),
        child: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final isWideScreen = constraints.maxWidth > 600;
              final cardWidth = authCardWidth(constraints);
              return Center(
                child: SingleChildScrollView(
                  padding: EdgeInsets.symmetric(
                    horizontal: isWideScreen ? 32 : 16,
                    vertical: 24,
                  ),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: cardWidth.clamp(300.0, 500.0),
                    ),
                    child: Card(
                      elevation: 8,
                      shadowColor: colorScheme.shadow.withOpacity(0.2),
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
                                    'assets/images/logo-t.png',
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
                                      color: colorScheme.onSurface.withOpacity(
                                        0.7,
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
                                        color: colorScheme.outline.withOpacity(
                                          0.5,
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
                                                .withOpacity(0.7),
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
                                                  .withOpacity(0.5),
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
                                              .withOpacity(0.5),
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
                                                .withOpacity(0.7),
                                          ),
                                          borderRadius:
                                              BorderRadius.circular(12),
                                          dropdownColor: colorScheme.surface,
                                          style: theme.textTheme.bodyMedium
                                              ?.copyWith(
                                            color: colorScheme.onSurface,
                                          ),
                                          items: allowedDomains.map(
                                            (String domain) {
                                              return DropdownMenuItem<String>(
                                                value: domain,
                                                child: Text(domain),
                                              );
                                            },
                                          ).toList(),
                                          onChanged: (String? newValue) {
                                            if (newValue != null) {
                                              setState(() {
                                                _selectedEmailDomain =
                                                    newValue;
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
                                                  .withOpacity(0.5),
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
                                              ? colorScheme.outline.withOpacity(
                                                  0.3,
                                                )
                                              : colorScheme.primary,
                                          foregroundColor:
                                              _verificationCodeCountdown > 0
                                              ? colorScheme.onSurface
                                                    .withOpacity(0.6)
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
                                      color: colorScheme.outline.withOpacity(
                                        0.5,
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
                                      color: colorScheme.outline.withOpacity(
                                        0.5,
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
                                      color: colorScheme.outline.withOpacity(
                                        0.5,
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
                                      color: colorScheme.outline.withOpacity(
                                        0.3,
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
                                                .withOpacity(0.6),
                                          ),
                                    ),
                                  ),
                                  Expanded(
                                    child: Divider(
                                      color: colorScheme.outline.withOpacity(
                                        0.3,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 24),

                              // 登录和重置密码按钮
                              if (isWideScreen)
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceEvenly,
                                  children: [
                                    Expanded(
                                      child: TextButton(
                                        onPressed: () {
                                          w > 768
                                              ? context.replace('/login')
                                              : context.push('/auth/login');
                                        },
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
                                          t.auth.login.loginButton,
                                          style: TextStyle(
                                            color: colorScheme.primary,
                                            fontWeight: FontWeight.w500,
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 16),
                                    Expanded(
                                      child: TextButton(
                                        onPressed: () {
                                          w > 768
                                              ? context.replace('/reset')
                                              : context.push('/auth/reset');
                                        },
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
                                          t.auth.reset.pageTitle,
                                          style: TextStyle(
                                            color: colorScheme.primary,
                                            fontWeight: FontWeight.w500,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                )
                              else
                                Column(
                                  children: [
                                    SizedBox(
                                      width: double.infinity,
                                      child: TextButton(
                                        onPressed: () {
                                          w > 768
                                              ? context.replace('/login')
                                              : context.push('/auth/login');
                                        },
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
                                          t.auth.alreadyHaveAccount,
                                          style: TextStyle(
                                            color: colorScheme.primary,
                                            fontWeight: FontWeight.w500,
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    SizedBox(
                                      width: double.infinity,
                                      child: TextButton(
                                        onPressed: () {
                                          w > 768
                                              ? context.replace('/reset')
                                              : context.push('/auth/reset');
                                        },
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
                                          t.auth.forgotPasswordReset,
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

  String _getFinalEmail() {
    final store = ref.read(globalStoreProvider);
    final suffixConfig = store.config?.emailWhitelistSuffix;
    final List<String> allowedDomains = suffixConfig is List
        ? suffixConfig.map((e) => e.toString()).toList()
        : const [];

    final rawEmail = _emailController.text.trim();

    if (store.config?.emailWhitelistSuffix == 0 || allowedDomains.isEmpty) {
      return rawEmail;
    }

    final domain = (_selectedEmailDomain != null &&
            allowedDomains.contains(_selectedEmailDomain))
        ? _selectedEmailDomain!
        : allowedDomains.first;

    final prefix = rawEmail.contains('@')
        ? rawEmail.split('@').first
        : rawEmail;

    return '$prefix@$domain';
  }

  // 发送验证码
  Future<void> _sendEmailVerificationCode() async {
    String finalEmail = _getFinalEmail();
    // debugPrint('send - finalEmail: $finalEmail');

    try {
      setState(() {
        _isSendingVerificationCode = true;
        _verificationCodeCountdown = 60; // 重置倒计时
      });

      // 启动倒计时
      _verificationCodeTimer = Timer.periodic(const Duration(seconds: 1), (
        timer,
      ) {
        if (_verificationCodeCountdown > 0) {
          setState(() {
            _verificationCodeCountdown--;
          });
        } else {
          timer.cancel();
        }
      });

      // 调用 AuthService 发送验证码
      await authService.sendEmailCode(finalEmail, '', scene: 'register');

      // 显示验证码发送成功的提示
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(t.auth.verificationCodeSent)));
      }
    } catch (e) {
      // 显示错误信息
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '${t.auth.verificationCodeSendFailed}：${e.toString()}',
            ),
          ),
        );
      }
    } finally {
      setState(() {
        _isSendingVerificationCode = false;
      });
    }
  }

  Future<void> _handleReg() async {
    final store = ref.read(globalStoreProvider);
    if (_formKey.currentState!.validate()) {
      setState(() {
        _isLoading = true;
      });

      try {
        // 模拟网络延迟
        // await Future.delayed(const Duration(seconds: 1));
        String finalEmail = _getFinalEmail();

        String? powKey;
        if (store.config?.isPow == 1) {
          powKey = await PoWService.getPoWToken();
        }

        final res = await authService.register(
          finalEmail,
          _passwordController.text,
          _emailVerificationCodeController.text.trim(),
          _inviteCodeController.text.trim(),
          '',
          powKey: powKey,
        );
        // 保存登录信息到本地
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('email', finalEmail);
        await prefs.setString('token', res.data.authData);
        await prefs.setBool('isLogin', true);

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(t.auth.register.registerSuccess)),
          );
          await store.fetchCommonConfig();
          await store.fetchUserInfo();
          await store.fetchUserCommonConfig();
          await store.fetchSubscription();

          store.toggleLogin();
          context.go('/home');
          // Navigator.of(context).pushReplacementNamed('/');
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                '${t.auth.register.registerFailed}：${e.toString()}',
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

  Future<void> _checkLogin() async {
    final store = ref.read(globalStoreProvider);
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('token');

    try {
      if (token != null) {
        await store.fetchUserInfo();
        await store.fetchUserCommonConfig();
        await store.fetchSubscription();
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          context.go('/home');
        });
      }
    } catch (e) {
      //
    }
  }

  @override
  void dispose() {
    _verificationCodeTimer?.cancel(); // 取消倒计时
    _emailController.dispose();
    _emailVerificationCodeController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    _inviteCodeController.dispose();
    super.dispose();
  }
}
