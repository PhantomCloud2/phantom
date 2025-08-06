import 'package:flutter/material.dart';
import 'package:phantom/gen/translations.g.dart';
import 'package:phantom/services/apis/user.dart';
import 'package:phantom/store/index.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

final userService = UserService();

class ChangePwd extends StatefulWidget {
  const ChangePwd({super.key});

  @override
  State<ChangePwd> createState() => _ChangePwdState();
}

class _ChangePwdState extends State<ChangePwd> {
  final _formKey = GlobalKey<FormState>();
  final _oldPwdController = TextEditingController();
  final _newPwdController = TextEditingController();
  final _confirmController = TextEditingController();
  bool _isLoading = false;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
        appBar: AppBar(
          title: Text(t.settings.account.resetPwd.listTitle),
        ),
        body: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Form(
            key: _formKey,
            autovalidateMode: AutovalidateMode.onUserInteraction,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                TextFormField(
                  autofocus: true,
                  controller: _oldPwdController,
                  decoration: InputDecoration(
                    labelText: t.settings.account.resetPwd.oldPassword,
                    border: const OutlineInputBorder(),
                    prefixIcon: const Icon(Icons.lock_clock_outlined),
                    suffixIcon: _oldPwdController.text.isNotEmpty
                        ? _ClearButton(controller: _oldPwdController)
                        : null,
                  ),
                  obscureText: true,
                  onChanged: (_) {
                    setState(() {});
                  },
                  validator: (value) {
                    if (value!.trim().isEmpty) {
                      return t.settings.account.resetPwd.oldPasswordRequired;
                    }
                    if (value.trim().length < 8) {
                      return t.settings.account.resetPwd.passwordMinLength;
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _newPwdController,
                  decoration: InputDecoration(
                      labelText: t.settings.account.resetPwd.newPassword,
                      border: const OutlineInputBorder(),
                      prefixIcon: const Icon(Icons.lock_outline),
                      suffixIcon: _newPwdController.text.isNotEmpty
                          ? _ClearButton(controller: _newPwdController)
                          : null),
                  obscureText: true,
                  onChanged: (_) {
                    setState(() {});
                  },
                  validator: (value) {
                    if (value!.trim().isEmpty) {
                      return t.settings.account.resetPwd.newPasswordRequired;
                    }
                    if (value.trim().length < 8) {
                      return t.settings.account.resetPwd.passwordMinLength;
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _confirmController,
                  decoration: InputDecoration(
                    labelText: t.settings.account.resetPwd.confirmPassword,
                    border: const OutlineInputBorder(),
                    prefixIcon: const Icon(Icons.lock),
                    suffixIcon: _confirmController.text.isNotEmpty
                        ? _ClearButton(controller: _confirmController)
                        : null,
                  ),
                  obscureText: true,
                  onChanged: (_) {
                    setState(() {});
                  },
                  validator: (value) {
                    if (value!.trim().isEmpty) {
                      return t
                          .settings.account.resetPwd.confirmPasswordRequired;
                    }
                    if (value.trim().length < 8) {
                      return t.settings.account.resetPwd.passwordMinLength;
                    }
                    if (value != _newPwdController.text) {
                      return t.settings.account.resetPwd.passwordMismatch;
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: FilledButton(
                    onPressed: _isLoading ? null : _submit,
                    child: _isLoading
                        ? const SizedBox(
                            width: 24,
                            height: 24,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Text(t.settings.account.resetPwd.saveChanges),
                  ),
                ),
              ],
            ),
          ),
        ));
  }

  Future<void> _submit() async {
    if (_formKey.currentState?.validate() != true) return;
    setState(() {
      _isLoading = true;
    });
    final prefs = await SharedPreferences.getInstance();
    final store = Provider.of<GlobalStore>(context, listen: false);
    try {
      await userService.changePassword(
          _oldPwdController.text, _newPwdController.text);
      showDialog(
        // ignore: use_build_context_synchronously
        context: context,
        builder: (BuildContext context) {
          return AlertDialog(
            title: Text(t.settings.account.resetPwd.success),
            content: Text(t.settings.account.resetPwd.successMessage),
            actions: <Widget>[
              TextButton(
                child: Text(t.general.confirm),
                onPressed: () {
                  prefs.remove('email');
                  prefs.remove('token');
                  prefs.remove('isLogin');
                  store.toggleLogin();
                  Navigator.of(context).pop();
                },
              ),
            ],
          );
        },
      ).then((_) {
        Navigator.of(context).pop();
      });
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString()),
        ),
      );
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

  @override
  void dispose() {
    _oldPwdController.dispose();
    _confirmController.dispose();
    super.dispose();
  }
}

class _ClearButton extends StatelessWidget {
  const _ClearButton({required this.controller});

  final TextEditingController controller;

  @override
  Widget build(BuildContext context) => IconButton(
        icon: const Icon(Icons.clear),
        onPressed: () => controller.clear(),
      );
}
