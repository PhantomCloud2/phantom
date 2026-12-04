import 'package:material_ui/material_ui.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:phantom/gen/translations.g.dart';
import 'package:phantom/state/providers.dart';
import 'package:phantom/view/nano/pages/auth/nano_auth_widgets.dart';
import 'package:phantom/view/nano/theme/nano_theme.dart';
import 'package:phantom/view/nano/utils/navigation.dart';
import 'package:phantom/view/nano/widgets/nano_snackbar.dart';
import 'package:phantom/view/shared/presentation/errors.dart';

/// Nano 专属密码重置页面（对齐截图现代紫白通透美学 · 方案 A 星轨圆角立体徽章）
class NanoResetPage extends ConsumerStatefulWidget {
  const NanoResetPage({super.key});

  @override
  ConsumerState<NanoResetPage> createState() => _NanoResetPageState();
}

class _NanoResetPageState extends ConsumerState<NanoResetPage> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _emailVerificationCodeController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  String? _selectedEmailDomain;
  bool _isLoading = false;

  @override
  Widget build(BuildContext context) {
    final p = NanoPalette.of(context);
    final config = ref.watch(globalStoreProvider.select((s) => s.config));
    final allowedDomains = resolveNanoAllowedDomains(config);
    final currentDomain = (_selectedEmailDomain != null &&
            allowedDomains.contains(_selectedEmailDomain))
        ? _selectedEmailDomain
        : (allowedDomains.isNotEmpty ? allowedDomains.first : null);

    return NanoAuthScaffold(
      title: t.auth.reset.pageTitle,
      subtitle: t.auth.reset.subtitle,
      onBack: () => nanoNavigateToAuth(context, '/login'),
      formBody: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // ── 邮箱输入框（支持 | 分割线与 @ ⌄ 后缀快捷下拉） ──
            NanoEmailWithSuffixField(
              controller: _emailController,
              hintText: t.auth.emailHint,
              allowedDomains: allowedDomains,
              selectedDomain: currentDomain,
              onDomainSelected: (domain) {
                setState(() {
                  _selectedEmailDomain = domain;
                });
              },
              validator: (value) =>
                  validateNanoEmailInput(value, config: config),
            ),
            const SizedBox(height: 14),

            // ── 验证码输入框（局部订阅倒计时，内嵌发送按钮） ──
            NanoEmailVerifyCodeField(
              scene: 'forget',
              controller: _emailVerificationCodeController,
              emailController: _emailController,
              selectedEmailDomain: _selectedEmailDomain,
            ),
            const SizedBox(height: 14),

            // ── 新密码输入框 ──
            NanoFloatingInputField(
              controller: _passwordController,
              hintText: t.auth.reset.newPasswordHint,
              prefixIcon: Icons.lock_outline_rounded,
              enablePasswordToggle: true,
              textInputAction: TextInputAction.next,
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
            const SizedBox(height: 14),

            // ── 确认新密码输入框 ──
            NanoFloatingInputField(
              controller: _confirmPasswordController,
              hintText: t.auth.reset.confirmNewPasswordHint,
              prefixIcon: Icons.lock_outline_rounded,
              enablePasswordToggle: true,
              textInputAction: TextInputAction.done,
              onFieldSubmitted: (_) => _handleReset(),
              validator: (value) {
                if (value == null || value.isEmpty) {
                  return t.auth.validation.confirmPasswordRequired;
                }
                if (value != _passwordController.text) {
                  return t.auth.validation.passwordMismatch;
                }
                return null;
              },
            ),
            const SizedBox(height: 24),

            // ── 发送重置指令主操作按钮 ──
            NanoGradientArrowButton(
              text: t.auth.reset.button,
              isLoading: _isLoading,
              onPressed: _handleReset,
            ),
          ],
        ),
      ),
      bottomLinks: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          TextButton(
            onPressed: () => nanoNavigateToAuth(context, '/login'),
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
            ),
            child: Text(
              t.auth.reset.backToLogin,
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

  Future<void> _handleReset() async {
    if (_formKey.currentState!.validate()) {
      setState(() => _isLoading = true);

      try {
        final finalEmail = resolveNanoEmailWithDomain(
          rawText: _emailController.text,
          config: ref.read(globalStoreProvider).config,
          selectedDomain: _selectedEmailDomain,
        );
        await ref.read(sessionControllerProvider).resetPassword(
              finalEmail,
              _passwordController.text,
              _emailVerificationCodeController.text.trim(),
            );

        if (mounted) {
          showNanoSnackBar(context, t.auth.reset.successTitle);
          nanoNavigateToAuth(context, '/login', replace: true);
        }
      } catch (e) {
        if (mounted) {
          showNanoSnackBar(
            context,
            formatActionError(t.auth.reset.failed, e),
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
    _emailVerificationCodeController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }
}
