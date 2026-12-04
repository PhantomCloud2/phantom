import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:phantom/gen/translations.g.dart';
import 'package:phantom/state/providers.dart';
import 'package:phantom/view/nano/pages/auth/nano_auth_widgets.dart';
import 'package:phantom/view/nano/theme/nano_theme.dart';
import 'package:phantom/view/nano/utils/navigation.dart';
import 'package:phantom/view/nano/widgets/nano_snackbar.dart';
import 'package:phantom/view/shared/presentation/errors.dart';

/// Nano 专属注册页面（对齐截图现代紫白通透美学 · 方案 A 星轨圆角立体徽章）
class NanoRegisterPage extends ConsumerStatefulWidget {
  const NanoRegisterPage({super.key});

  @override
  ConsumerState<NanoRegisterPage> createState() => _NanoRegisterPageState();
}

class _NanoRegisterPageState extends ConsumerState<NanoRegisterPage> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _emailVerificationCodeController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  final _inviteCodeController = TextEditingController();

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

    final isEmailVerify = config?.isEmailVerify == 1;
    final isInviteForce = config?.isInviteForce == 1;

    return NanoAuthScaffold(
      title: t.auth.register.createAccount,
      subtitle: t.auth.register.subtitle,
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

            // ── 邮箱验证码输入框（局部订阅倒计时，内嵌发送按钮） ──
            if (isEmailVerify) ...[
              NanoEmailVerifyCodeField(
                scene: 'register',
                controller: _emailVerificationCodeController,
                emailController: _emailController,
                selectedEmailDomain: _selectedEmailDomain,
              ),
              const SizedBox(height: 14),
            ],

            // ── 密码输入框 ──
            NanoFloatingInputField(
              controller: _passwordController,
              hintText: t.auth.passwordLabel,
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

            // ── 确认密码输入框 ──
            NanoFloatingInputField(
              controller: _confirmPasswordController,
              hintText: t.auth.confirmPasswordHint,
              prefixIcon: Icons.lock_outline_rounded,
              enablePasswordToggle: true,
              textInputAction: TextInputAction.next,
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
            const SizedBox(height: 14),

            // ── 邀请码输入框 ──
            NanoFloatingInputField(
              controller: _inviteCodeController,
              hintText:
                  '${t.auth.register.inviteCodeLabel} (${isInviteForce ? t.auth.register.inviteCodeRequired : t.auth.register.inviteCodeOptional})',
              prefixIcon: Icons.card_giftcard_outlined,
              textInputAction: TextInputAction.done,
              onFieldSubmitted: (_) => _handleReg(),
              validator: (value) {
                if (isInviteForce && (value == null || value.trim().isEmpty)) {
                  return t.auth.validation.inviteCodeRequired;
                }
                return null;
              },
            ),
            const SizedBox(height: 24),

            // ── 注册主操作按钮 ──
            NanoGradientArrowButton(
              text: t.auth.register.registerButton,
              isLoading: _isLoading,
              onPressed: _handleReg,
            ),
          ],
        ),
      ),
      bottomLinks: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            t.auth.alreadyHaveAccountPrefix,
            style: TextStyle(
              fontSize: 13,
              color: p.textMuted,
            ),
          ),
          TextButton(
            onPressed: () => nanoNavigateToAuth(context, '/login'),
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: Text(
              t.auth.alreadyHaveAccountAction,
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

  // 执行注册
  Future<void> _handleReg() async {
    if (_formKey.currentState!.validate()) {
      setState(() => _isLoading = true);

      try {
        final config = ref.read(globalStoreProvider).config;
        final finalEmail = resolveNanoEmailWithDomain(
          rawText: _emailController.text,
          config: config,
          selectedDomain: _selectedEmailDomain,
        );
        final allowedDomains = config?.emailWhitelistDomains ?? const [];
        final selectedDomain = _selectedEmailDomain ??
            (allowedDomains.isNotEmpty ? allowedDomains.first : null);
        await ref.read(sessionControllerProvider).register(
              email: finalEmail,
              password: _passwordController.text,
              emailCode: _emailVerificationCodeController.text,
              inviteCode: _inviteCodeController.text,
              domain: selectedDomain,
            );

        if (mounted) {
          showNanoSnackBar(context, t.auth.register.registerSuccess);
          context.go('/home');
        }
      } catch (e) {
        if (mounted) {
          showNanoSnackBar(
            context,
            formatActionError(t.auth.register.registerFailed, e),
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
    _inviteCodeController.dispose();
    super.dispose();
  }
}
