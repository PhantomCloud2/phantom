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
    List<String> allowedDomains = [];

    if (store.config?.emailWhitelistSuffix is List) {
      allowedDomains = (store.config?.emailWhitelistSuffix as List<dynamic>?)
              ?.cast<String>() ??
          [];
    } else {
      allowedDomains = [];
    }
    return Scaffold(
      appBar: AppBar(
        title: const Text('注册'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // const Spacer(),
              if (store.config?.emailWhitelistSuffix == 0)
                TextFormField(
                  controller: _emailController,
                  decoration: const InputDecoration(
                    labelText: '邮箱',
                    border: OutlineInputBorder(),
                    prefixIcon: Icon(Icons.email_outlined),
                  ),
                  validator: (value) {
                    if (value == null || value.isEmpty) {
                      return '请输入邮箱';
                    }
                    if (!RegExp(r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$')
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
                        decoration: const InputDecoration(
                            labelText: '邮箱',
                            border: OutlineInputBorder(),
                            prefixIcon: Icon(Icons.email_outlined),
                            suffixIcon: Icon(Icons.alternate_email)),
                        validator: (value) {
                          if (value == null || value.isEmpty) {
                            return '请输入邮箱';
                          }
                          // final emailDomain = value.split('@').last;
                          // if (!allowedDomains.contains(emailDomain)) {
                          //   return '邮箱域名必须是：${allowedDomains.join(', ')}';
                          // }
                          return null;
                        },
                      ),
                    ),
                    const SizedBox(width: 8),
                    DropdownMenu(
                      width: 144.0,
                      controller: _emailDomainController,
                      initialSelection:
                          allowedDomains.isNotEmpty ? allowedDomains.first : '',
                      dropdownMenuEntries: allowedDomains.map((String domain) {
                        return DropdownMenuEntry(
                          value: domain,
                          label: domain,
                        );
                      }).toList(),
                      onSelected: (String? newValue) {
                        _emailDomainController.text = newValue ?? '';
                      },
                    ),
                  ],
                ),
              if (store.config?.isEmailVerify == 1) ...[
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _emailVerificationCodeController,
                        decoration: const InputDecoration(
                          labelText: '邮箱验证码',
                          border: OutlineInputBorder(),
                          prefixIcon: Icon(Icons.mail_lock_outlined),
                        ),
                        validator: (value) {
                          if (value == null || value.isEmpty) {
                            return '请输入验证码';
                          }
                          return null;
                        },
                      ),
                    ),
                    const SizedBox(width: 8),
                    TextButton(
                      onPressed: _verificationCodeCountdown > 0
                          ? null
                          : () async {
                              await _sendEmailVerificationCode();
                            },
                      child: _isSendingVerificationCode
                          ? const CircularProgressIndicator()
                          : (_verificationCodeCountdown > 0
                              ? Text('$_verificationCodeCountdown 秒后可重试')
                              : const Text('发送验证码')),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 16),
              TextFormField(
                controller: _passwordController,
                decoration: const InputDecoration(
                  labelText: '密码',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.lock_outline),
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
              const SizedBox(height: 16),
              TextFormField(
                controller: _confirmPasswordController,
                decoration: const InputDecoration(
                  labelText: '确认密码',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.lock_outline),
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
              const SizedBox(height: 16),
              TextFormField(
                controller: _inviteCodeController,
                decoration: InputDecoration(
                  labelText:
                      '邀请码 (${(store.config?.isInviteForce) == 1 ? '必' : '选'}填)',
                  border: const OutlineInputBorder(),
                  prefixIcon: const Icon(Icons.turned_in_not_outlined),
                ),
                validator: (value) {
                  if ((store.config?.isInviteForce) == 1) {
                    if (value == null || (value.isEmpty)) {
                      return '请输入邀请码';
                    }
                  }

                  return null;
                },
              ),
              const SizedBox(height: 8),
              // 添加注册和找回密码按钮行
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  TextButton(
                    onPressed: () {
                      context.replace('/auth/login');
                    },
                    child: const Text('已有账号？立即登录'),
                  ),
                  TextButton(
                    onPressed: () {
                      context.push('/auth/reset');
                    },
                    child: const Text('重置密码'),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: FilledButton(
                  onPressed: _isLoading ? null : _handleReg,
                  child: _isLoading
                      ? const SizedBox(
                          width: 24,
                          height: 24,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Text('立即注册'),
                ),
              ),
            ],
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
