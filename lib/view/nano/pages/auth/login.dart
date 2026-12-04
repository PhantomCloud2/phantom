import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:phantom/gen/translations.g.dart';
import 'package:phantom/state/providers.dart';
import 'package:phantom/view/nano/pages/auth/nano_auth_widgets.dart';
import 'package:phantom/view/nano/theme/nano_theme.dart';
import 'package:phantom/view/nano/widgets/nano_snackbar.dart';
import 'package:phantom/view/nano/utils/navigation.dart';
import 'package:phantom/view/shared/presentation/errors.dart';

/// Nano 专属登录页面（对齐截图现代紫白通透美学 · 方案 A 星轨圆角立体徽章）
class NanoLoginPage extends ConsumerStatefulWidget {
  const NanoLoginPage({super.key});

  @override
  ConsumerState<NanoLoginPage> createState() => _NanoLoginPageState();
}

class _NanoLoginPageState extends ConsumerState<NanoLoginPage> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _isLoading = false;

  @override
  Widget build(BuildContext context) {
    final p = NanoPalette.of(context);
    return NanoAuthScaffold(
      title: t.auth.login.welcomeBack,
      subtitle: t.auth.login.nextLine,
      showLegalFooter: true,
      formBody: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // ── 邮箱输入框 ──
            NanoFloatingInputField(
              controller: _emailController,
              hintText: t.auth.emailHint,
              prefixIcon: Icons.mail_outline_rounded,
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.next,
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return t.auth.validation.emailRequired;
                }
                if (!kNanoAuthEmailRegex.hasMatch(value.trim())) {
                  return t.auth.validation.emailInvalid;
                }
                return null;
              },
            ),
            const SizedBox(height: 16),

            // ── 密码输入框（带明暗切换眼睛） ──
            NanoFloatingInputField(
              controller: _passwordController,
              hintText: t.auth.passwordLabel,
              prefixIcon: Icons.lock_outline_rounded,
              enablePasswordToggle: true,
              textInputAction: TextInputAction.done,
              onFieldSubmitted: (_) => _handleLogin(),
              validator: (value) {
                if (value == null || value.isEmpty) {
                  return t.auth.validation.passwordRequired;
                }
                if (value.length < 6) {
                  return t.auth.validation.passwordMinLength;
                }
                return null;
              },
            ),
            const SizedBox(height: 24),

            // ── 渐变圆角药丸登录主按钮 ──
            NanoGradientArrowButton(
              text: t.auth.login.loginButton,
              isLoading: _isLoading,
              onPressed: _handleLogin,
            ),
          ],
        ),
      ),
      bottomLinks: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          TextButton(
            onPressed: () => nanoNavigateToAuth(context, '/reset'),
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
            ),
            child: Text(
              t.auth.forgotPasswordReset,
              style: TextStyle(
                color: p.textMuted,
                fontSize: 13,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          TextButton(
            onPressed: () => nanoNavigateToAuth(context, '/register'),
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
            ),
            child: Text(
              t.auth.registerNow,
              style: TextStyle(
                color: p.brandPrimary,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _handleLogin() async {
    if (_formKey.currentState!.validate()) {
      setState(() => _isLoading = true);

      try {
        final email = _emailController.text.trim();
        await ref
            .read(sessionControllerProvider)
            .login(email, _passwordController.text);

        if (mounted) {
          showNanoSnackBar(context, t.auth.login.loginSuccess);
          context.go('/home');
        }
      } catch (e) {
        if (mounted) {
          showNanoSnackBar(
            context,
            formatActionError(t.auth.login.loginFailed, e),
            isError: true,
          );
        }
      } finally {
        if (mounted) {
          setState(() => _isLoading = false);
        }
      }
    }
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }
}
