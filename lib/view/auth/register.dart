import 'dart:async';

import 'package:flutter/material.dart';
import 'package:phantom/services/apis/auth.dart';
import 'package:phantom/store/index.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:go_router/go_router.dart';

final authService = AuthService();

class RegisterPage extends StatefulWidget {
  const RegisterPage({super.key});

  @override
  State<RegisterPage> createState() => _RegisterPageState();
}

class _RegisterPageState extends State<RegisterPage> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _emailDomainController = TextEditingController();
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
    final store = Provider.of<GlobalStore>(context, listen: false);
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final w = MediaQuery.of(context).size.width;

    List<String> allowedDomains = [];

    if (store.config?.emailWhitelistSuffix is List) {
      allowedDomains = (store.config?.emailWhitelistSuffix as List<dynamic>?)
              ?.cast<String>() ??
          [];
    } else {
      allowedDomains = [];
    }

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
              final cardWidth = isWideScreen
                  ? constraints.maxWidth * 0.6
                  : constraints.maxWidth * 0.9;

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
                                    '创建账号',
                                    style: theme.textTheme.headlineMedium
                                        ?.copyWith(
                                      fontWeight: FontWeight.bold,
                                      color: colorScheme.onSurface,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    '请完善您的账号信息',
                                    style: theme.textTheme.bodyMedium?.copyWith(
                                      color: colorScheme.onSurface
                                          .withOpacity(0.7),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 32),
                              // 邮箱输入框
                              if (store.config?.emailWhitelistSuffix == 0)
                                TextFormField(
                                  controller: _emailController,
                                  keyboardType: TextInputType.emailAddress,
                                  textInputAction: TextInputAction.next,
                                  decoration: InputDecoration(
                                    labelText: '邮箱地址',
                                    hintText: '请输入您的邮箱',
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
                                        color: colorScheme.outline
                                            .withOpacity(0.5),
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
                                      return '请输入邮箱';
                                    }
                                    if (!RegExp(
                                            r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$')
                                        .hasMatch(value)) {
                                      return '请输入有效的邮箱地址';
                                    }
                                    return null;
                                  },
                                )
                              else
                                Row(
                                  children: [
                                    Expanded(
                                      child: TextFormField(
                                        controller: _emailController,
                                        keyboardType:
                                            TextInputType.emailAddress,
                                        textInputAction: TextInputAction.next,
                                        decoration: InputDecoration(
                                          labelText: '邮箱地址',
                                          hintText: '请输入您的邮箱',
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
                                            borderRadius:
                                                BorderRadius.circular(12),
                                          ),
                                          enabledBorder: OutlineInputBorder(
                                            borderRadius:
                                                BorderRadius.circular(12),
                                            borderSide: BorderSide(
                                              color: colorScheme.outline
                                                  .withOpacity(0.5),
                                            ),
                                          ),
                                          focusedBorder: OutlineInputBorder(
                                            borderRadius:
                                                BorderRadius.circular(12),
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
                                            return '请输入邮箱';
                                          }
                                          return null;
                                        },
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Container(
                                      height: 48,
                                      decoration: BoxDecoration(
                                        border: Border.all(
                                          color: colorScheme.outline
                                              .withOpacity(0.5),
                                        ),
                                        borderRadius: BorderRadius.circular(12),
                                        color: colorScheme.surface,
                                      ),
                                      child: DropdownMenu(
                                        width: 144.0,
                                        controller: _emailDomainController,
                                        enableFilter: false,
                                        enableSearch: false,
                                        requestFocusOnTap: false,
                                        initialSelection:
                                            allowedDomains.isNotEmpty
                                                ? allowedDomains.first
                                                : '',
                                        dropdownMenuEntries:
                                            allowedDomains.map((String domain) {
                                          return DropdownMenuEntry(
                                            value: domain,
                                            label: domain,
                                          );
                                        }).toList(),
                                        onSelected: (String? newValue) {
                                          _emailDomainController.text =
                                              newValue ?? '';
                                        },
                                        inputDecorationTheme:
                                            const InputDecorationTheme(
                                          border: InputBorder.none,
                                          contentPadding: EdgeInsets.symmetric(
                                            horizontal: 12,
                                            vertical: 16,
                                          ),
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
                                          labelText: '邮箱验证码',
                                          hintText: '请输入验证码',
                                          prefixIcon: Icon(
                                            Icons.mail_lock_outlined,
                                            color: colorScheme.primary,
                                          ),
                                          border: OutlineInputBorder(
                                            borderRadius:
                                                BorderRadius.circular(12),
                                          ),
                                          enabledBorder: OutlineInputBorder(
                                            borderRadius:
                                                BorderRadius.circular(12),
                                            borderSide: BorderSide(
                                              color: colorScheme.outline
                                                  .withOpacity(0.5),
                                            ),
                                          ),
                                          focusedBorder: OutlineInputBorder(
                                            borderRadius:
                                                BorderRadius.circular(12),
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
                                            return '请输入验证码';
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
                                                  ? colorScheme.outline
                                                      .withOpacity(0.3)
                                                  : colorScheme.primary,
                                          foregroundColor:
                                              _verificationCodeCountdown > 0
                                                  ? colorScheme.onSurface
                                                      .withOpacity(0.6)
                                                  : colorScheme.onPrimary,
                                          shape: RoundedRectangleBorder(
                                            borderRadius:
                                                BorderRadius.circular(12),
                                          ),
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 16),
                                        ),
                                        child: _isSendingVerificationCode
                                            ? SizedBox(
                                                width: 16,
                                                height: 16,
                                                child:
                                                    CircularProgressIndicator(
                                                  strokeWidth: 2,
                                                  valueColor:
                                                      AlwaysStoppedAnimation<
                                                          Color>(
                                                    colorScheme.onPrimary,
                                                  ),
                                                ),
                                              )
                                            : Text(
                                                _verificationCodeCountdown > 0
                                                    ? '$_verificationCodeCountdown秒'
                                                    : '发送验证码',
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
                                  labelText: '密码',
                                  hintText: '请输入您的密码',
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
                                      color:
                                          colorScheme.outline.withOpacity(0.5),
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
                                    return '请输入密码';
                                  }
                                  if (value.length < 6) {
                                    return '密码长度至少6位';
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
                                  labelText: '确认密码',
                                  hintText: '请再次输入密码',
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
                                      color:
                                          colorScheme.outline.withOpacity(0.5),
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
                                    return '请输入确认密码';
                                  }
                                  if (value != _passwordController.text) {
                                    return '两次输入的密码不一致';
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
                                      '邀请码 (${(store.config?.isInviteForce) == 1 ? '必' : '可不'}填)',
                                  hintText: '请输入邀请码',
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
                                      color:
                                          colorScheme.outline.withOpacity(0.5),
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
                                      return '请输入邀请码';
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
                                          '立即注册',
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
                                      color:
                                          colorScheme.outline.withOpacity(0.3),
                                    ),
                                  ),
                                  Padding(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 16),
                                    child: Text(
                                      '或',
                                      style:
                                          theme.textTheme.bodySmall?.copyWith(
                                        color: colorScheme.onSurface
                                            .withOpacity(0.6),
                                      ),
                                    ),
                                  ),
                                  Expanded(
                                    child: Divider(
                                      color:
                                          colorScheme.outline.withOpacity(0.3),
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
                                              vertical: 12),
                                          shape: RoundedRectangleBorder(
                                            borderRadius:
                                                BorderRadius.circular(8),
                                          ),
                                        ),
                                        child: Text(
                                          '立即登录',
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
                                              vertical: 12),
                                          shape: RoundedRectangleBorder(
                                            borderRadius:
                                                BorderRadius.circular(8),
                                          ),
                                        ),
                                        child: Text(
                                          '重置密码',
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
                                              vertical: 12),
                                          shape: RoundedRectangleBorder(
                                            borderRadius:
                                                BorderRadius.circular(8),
                                          ),
                                        ),
                                        child: Text(
                                          '已有账号？立即登录',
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
                                              vertical: 12),
                                          shape: RoundedRectangleBorder(
                                            borderRadius:
                                                BorderRadius.circular(8),
                                          ),
                                        ),
                                        child: Text(
                                          '忘记密码？重置密码',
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

  // 发送验证码
  Future<void> _sendEmailVerificationCode() async {
    final store = Provider.of<GlobalStore>(context, listen: false);
    String finalEmail = store.config?.emailWhitelistSuffix is int
        ? _emailController.text
        : '${_emailController.text}@${_emailDomainController.text}';
    // print('send - finalEmail: $finalEmail');

    try {
      setState(() {
        _isSendingVerificationCode = true;
        _verificationCodeCountdown = 60; // 重置倒计时
      });

      // 启动倒计时
      _verificationCodeTimer =
          Timer.periodic(const Duration(seconds: 1), (timer) {
        if (_verificationCodeCountdown > 0) {
          setState(() {
            _verificationCodeCountdown--;
          });
        } else {
          timer.cancel();
        }
      });

      // 调用 AuthService 发送验证码
      await authService.sendEmailCode(finalEmail, '');

      // 显示验证码发送成功的提示
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('验证码发送成功')),
        );
      }
    } catch (e) {
      // 显示错误信息
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('验证码发送失败：${e.toString()}')),
        );
      }
    } finally {
      setState(() {
        _isSendingVerificationCode = false;
      });
    }
  }

  Future<void> _handleReg() async {
    final store = Provider.of<GlobalStore>(context, listen: false);
    if (_formKey.currentState!.validate()) {
      setState(() {
        _isLoading = true;
      });

      try {
        // 模拟网络延迟
        // await Future.delayed(const Duration(seconds: 1));
        String finalEmail = store.config?.emailWhitelistSuffix is int
            ? _emailController.text
            : '${_emailController.text}@${_emailDomainController.text}';

        // print('reg - finalEmail: $finalEmail');
        final res = await authService.register(
            finalEmail,
            _passwordController.text,
            _emailVerificationCodeController.text,
            _inviteCodeController.text,
            '');
        // 保存登录信息到本地
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('email', finalEmail);
        await prefs.setString('token', res.data.authData);
        await prefs.setBool('isLogin', true);

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('注册成功')),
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
            SnackBar(content: Text('注册失败：${e.toString()}')),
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
    final store = Provider.of<GlobalStore>(context, listen: false);
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('token');

    try {
      if (token != null) {
        await store.fetchUserInfo();
        await store.fetchUserCommonConfig();
        await store.fetchSubscription();
        // ignore: use_build_context_synchronously
        context.go('/home');
      }
    } catch (e) {
      //
    }
  }

  @override
  void dispose() {
    _verificationCodeTimer?.cancel(); // 取消倒计时
    _emailController.dispose();
    _emailDomainController.dispose();
    _emailVerificationCodeController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    _inviteCodeController.dispose();
    super.dispose();
  }
}
