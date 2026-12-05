import 'package:material_ui/material_ui.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:phantom/gen/translations.g.dart';
import 'package:phantom/models/ticket_quota.dart';
import 'package:phantom/state/tickets.dart';
import 'package:phantom/view/nano/pages/my/ticket/nano_ticket_ui.dart';
import 'package:phantom/view/nano/theme/nano_theme.dart';
import 'package:phantom/view/nano/widgets/nano_snackbar.dart';
import 'package:phantom/view/shared/dialogs/error_dialog.dart';
import 'package:phantom/utils/platform_utils.dart';

/// 对齐 HTML 原型的独立“创建工单”页面
class NanoCreateTicketPage extends ConsumerStatefulWidget {
  const NanoCreateTicketPage({super.key});

  @override
  ConsumerState<NanoCreateTicketPage> createState() =>
      _NanoCreateTicketPageState();
}

class _NanoCreateTicketPageState extends ConsumerState<NanoCreateTicketPage> {
  final _subjectController = TextEditingController();
  final _messageController = TextEditingController();
  int _selectedLevel = 1; // 2: 高, 1: 中, 0: 低 (对应 HTML 默认中)
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
  }

  @override
  void dispose() {
    _subjectController.dispose();
    _messageController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final subject = _subjectController.text.trim();
    if (subject.isEmpty || _isSubmitting) return;

    setState(() => _isSubmitting = true);
    try {
      final controller = ref.read(ticketListControllerProvider);
      await controller.create(
        subject,
        _selectedLevel,
        _messageController.text.trim(),
      );
      if (!mounted) return;
      showNanoSnackBar(context, t.ticket.submitted);
      Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) showErrorDialog(context, error: e);
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tc = NanoTicketPalette.of(context);
    final quota = ref.watch(
      ticketListControllerProvider.select((ctrl) => ctrl.quota),
    );

    return NanoTicketScaffold(
      child: SafeArea(
        bottom: false,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final isDesktop =
                PlatformUtils.isDesktop || constraints.maxWidth >= 600;
            final maxContentWidth = isDesktop ? 720.0 : 480.0;
            final horizontalPadding = isDesktop ? 28.0 : 20.0;

            return Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: maxContentWidth),
                child: SingleChildScrollView(
                  physics: const BouncingScrollPhysics(),
                  padding: EdgeInsets.fromLTRB(
                    horizontalPadding,
                    isDesktop ? 20 : 16,
                    horizontalPadding,
                    48,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // 1. 顶部 Nav 返回栏
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          NanoGlassCircleButton(
                            onTap: () => Navigator.of(context).pop(),
                            child: Icon(
                              Icons.arrow_back_ios_new_rounded,
                              size: 19,
                              color: tc.ink,
                            ),
                          ),
                          const SizedBox(width: 44, height: 44),
                        ],
                      ),
                      const SizedBox(height: 14),

                    // 2. 大标题
                    Text(
                      t.ticket.create,
                      style: TextStyle(
                        fontSize: 34,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.6,
                        color: tc.ink,
                      ),
                    ),
                    const SizedBox(height: 8),

                    // 3. 配额提示副标题
                    _buildQuotaSubtitle(tc, quota),
                    const SizedBox(height: 20),

                    // 4. 工单主题
                    _buildFieldLabel(tc, t.ticket.subject),
                    const SizedBox(height: 8),
                    Container(
                      decoration:
                          nanoGlassDecoration(isDark: tc.isDark, radius: 20),
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: TextField(
                        controller: _subjectController,
                        maxLength: 30,
                        style: TextStyle(
                          fontSize: 16,
                          color: tc.ink,
                        ),
                        decoration: InputDecoration(
                          hintText: t.ticket.subjectHint,
                          hintStyle: TextStyle(
                            fontSize: 15,
                            color: tc.hint,
                          ),
                          counterText: '',
                          border: InputBorder.none,
                          enabledBorder: InputBorder.none,
                          focusedBorder: InputBorder.none,
                          contentPadding:
                              const EdgeInsets.symmetric(vertical: 14),
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),

                    // 5. 工单等级
                    _buildFieldLabel(tc, t.ticket.priority),
                    const SizedBox(height: 8),
                    _buildLevelSelector(tc),
                    const SizedBox(height: 20),

                    // 6. 问题描述
                    _buildFieldLabel(tc, t.ticket.descriptionOptional),
                    const SizedBox(height: 8),
                    Container(
                      decoration:
                          nanoGlassDecoration(isDark: tc.isDark, radius: 20),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 12,
                      ),
                      child: TextField(
                        controller: _messageController,
                        maxLength: 300,
                        maxLines: 5,
                        minLines: 4,
                        style: TextStyle(
                          fontSize: 15,
                          height: 1.5,
                          color: tc.ink,
                        ),
                        decoration: InputDecoration(
                          hintText: t.ticket.descriptionHint,
                          hintStyle: TextStyle(
                            fontSize: 14,
                            color: tc.hint,
                          ),
                          counterText: '',
                          border: InputBorder.none,
                          enabledBorder: InputBorder.none,
                          focusedBorder: InputBorder.none,
                          contentPadding: EdgeInsets.zero,
                        ),
                      ),
                    ),
                    const SizedBox(height: 28),

                    // 7. 提交按钮
                    _buildSubmitButton(isDesktop: isDesktop),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    ),
  );
}

  Widget _buildFieldLabel(NanoTicketColors tc, String text) {
    return Padding(
      padding: const EdgeInsets.only(left: 4),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w600,
          color: tc.ink,
        ),
      ),
    );
  }

  Widget _buildQuotaSubtitle(NanoTicketColors tc, TicketQuota? quota) {
    final String text;
    if (quota == null || quota.isUnlimited) {
      text = t.ticket.createUnlimited;
    } else {
      text = t.ticket.createRemaining(count: quota.remaining ?? 0);
    }

    return Padding(
      padding: const EdgeInsets.only(left: 4),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 14,
          color: tc.body,
        ),
      ),
    );
  }

  Widget _buildLevelSelector(NanoTicketColors tc) {
    final items = [
      (level: 2, label: t.ticket.level.high, dot: const Color(0xFFE5484D)),
      (level: 1, label: t.ticket.level.medium, dot: const Color(0xFFF08C00)),
      (level: 0, label: t.ticket.level.low, dot: const Color(0xFF6D3AE0)),
    ];

    return Row(
      children: items.map((item) {
        final isSelected = _selectedLevel == item.level;
        return Expanded(
          child: Padding(
            padding: EdgeInsets.only(
              left: item.level == 2 ? 0 : 5,
              right: item.level == 0 ? 0 : 5,
            ),
            child: NanoScaleTap(
              onTap: () => setState(() => _selectedLevel = item.level),
              focusBorderRadius: BorderRadius.circular(18),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                height: 52,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(18),
                  color: isSelected ? tc.segmentActiveBg : Colors.transparent,
                  gradient: isSelected
                      ? null
                      : LinearGradient(
                          begin: const Alignment(-0.8, -0.6),
                          end: const Alignment(0.8, 0.6),
                          colors: tc.glassColors,
                        ),
                  border: Border.all(
                    color: isSelected ? tc.primary : tc.glassBorder,
                    width: 1.5,
                  ),
                  boxShadow: isSelected
                      ? [
                          BoxShadow(
                            color: tc.isDark
                                ? const Color(0x3D05030D)
                                : const Color(0x286D3AE0),
                            blurRadius: 10,
                            offset: const Offset(0, 3),
                          ),
                        ]
                      : null,
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      width: 6,
                      height: 6,
                      decoration: BoxDecoration(
                        color: item.dot,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      item.label,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: isSelected ? tc.primaryDark : tc.body,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildSubmitButton({required bool isDesktop}) {
    final buttonChild = _isSubmitting
        ? const SizedBox(
            width: 22,
            height: 22,
            child: CircularProgressIndicator(
              strokeWidth: 2.2,
              valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
            ),
          )
        : Text(
            t.ticket.submit,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 17,
              fontWeight: FontWeight.w600,
            ),
          );

    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: _subjectController,
      child: buttonChild,
      builder: (context, value, child) {
        final canSubmit = value.text.trim().isNotEmpty && !_isSubmitting;
        return Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: isDesktop ? 360.0 : double.infinity,
            ),
            child: NanoScaleTap(
              onTap: canSubmit ? _submit : null,
              focusBorderRadius: BorderRadius.circular(999),
              child: AnimatedOpacity(
                duration: const Duration(milliseconds: 180),
                opacity: canSubmit ? 1.0 : 0.4,
                child: Container(
                  width: double.infinity,
                  height: 54,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(999),
                    gradient: NanoColors.storeBtnGradientOf(context),
                    border: Border.all(
                      color: NanoPalette.of(context).isDark
                          ? const Color(0x33A78BFF)
                          : const Color(0x59FFFFFF), // 对齐 HTML inset 0 1px 0 rgba(255,255,255,.35)
                      width: 1,
                    ),
                    boxShadow: canSubmit
                        ? [
                            BoxShadow(
                              color: NanoColors.storeBtnShadowOf(context),
                              blurRadius: 20,
                              offset: const Offset(0, 8),
                            ),
                          ]
                        : null,
                  ),
                  alignment: Alignment.center,
                  child: child,
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
