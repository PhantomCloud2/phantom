import 'dart:async';

import 'package:flutter/material.dart';
import 'package:phantom/services/apis/auth.dart';
import 'package:phantom/store/index.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:go_router/go_router.dart';

final authService = AuthService();

class ResetPage extends StatefulWidget {
  const ResetPage({super.key});

  @override
  State<ResetPage> createState() => _ResetPageState();
}

class _ResetPageState extends State<ResetPage> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _emailVerificationCodeController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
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
    return Scaffold(
      appBar: AppBar(
        title: const Text('重置密码'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // const Spacer(),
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
              ),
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
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  TextButton(
                    onPressed: () {
                      context.replace('/auth/login');
                    },
                    child: const Text('返回登录'),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: FilledButton(
                  onPressed: _isLoading ? null : _handleReset,
                  child: _isLoading
                      ? const SizedBox(
                          width: 24,
                          height: 24,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Text('立即重置'),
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
      await authService.sendEmailCode(_emailController.text, '');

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

  Future<void> _handleReset() async {
    if (_formKey.currentState!.validate()) {
      setState(() {
        _isLoading = true;
      });

      try {
        await authService.resetPwd(
            _emailController.text,
            _passwordController.text,
            _emailVerificationCodeController.text,
            '');

        if (mounted) {
          showDialog(
            context: context,
            builder: (BuildContext context) {
              return AlertDialog(
                title: const Text('密码重置成功！'),
                content: SizedBox(
                  height: 100,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('请牢记你的用户名和密码'),
                      Text('新的邮箱：${_emailController.text}'),
                      Text('新的密码：${_passwordController.text}'),
                    ],
                  ),
                ),
                actions: <Widget>[
                  TextButton(
                    child: const Text('关闭'),
                    onPressed: () {
                      Navigator.of(context).pop();
                    },
                  ),
                  TextButton(
                    child: const Text('前往登录'),
                    onPressed: () {
                      Navigator.of(context).pop();
                      context.go('/auth/login');
                    },
                  ),
                ],
              );
            },
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('重置失败：${e.toString()}')),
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
    _emailVerificationCodeController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }
}
