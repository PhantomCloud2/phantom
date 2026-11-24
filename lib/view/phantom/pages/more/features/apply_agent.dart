import 'package:phantom/view/shared/presentation/errors.dart';
import 'package:phantom/view/shared/dialogs/error_dialog.dart';
import 'package:material_ui/material_ui.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:phantom/gen/translations.g.dart';
import 'package:phantom/models/user.dart';
import 'package:phantom/state/invites.dart';
import 'package:phantom/state/providers.dart';

class ApplyAgentPage extends ConsumerStatefulWidget {
  const ApplyAgentPage({super.key});

  @override
  ConsumerState<ApplyAgentPage> createState() => _ApplyAgentPageState();
}

class _ApplyAgentPageState extends ConsumerState<ApplyAgentPage> {
  InviteController get _controller => ref.read(inviteControllerProvider);
  bool get _isLoading => _controller.state.loading;
  bool get _isApplying => _controller.state.busy;
  String? get _errorMessage => _controller.state.error == null
      ? null
      : describeError(_controller.state.error);
  final int _count = AgentPolicy.requiredReferrals;
  final int _ratio = AgentPolicy.commissionPercent;
  final int _month = AgentPolicy.requiredMonths;
  bool _isPendingReview = false;
  bool _isPendingRenew = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _loadInviteData();
      }
    });
  }

  Future<void> _loadInviteData() async {
    try {
      await _controller.refreshEligibility();
    } catch (_) {
      /* Rendered from state. */
    }

    try {
      final list = await ref.read(ticketServiceProvider).getTicketList();
      final hasPendingApply = list.data.any(
        (t) => t.subject.contains('代理申请') && t.isOpen,
      );
      final hasPendingRenew = list.data.any(
        (t) => t.subject.contains('代理续费') && t.isOpen,
      );
      if (mounted) {
        setState(() {
          _isPendingReview = hasPendingApply;
          _isPendingRenew = hasPendingRenew;
        });
      }
    } catch (_) {}
  }

  int get validInviteCount => _controller.validInviteCount;
  bool get isMeet => _controller.eligibleForAgent;

  Widget _buildCard({
    required BuildContext context,
    required String title,
    required IconData icon,
    required Color color,
    required Widget content,
  }) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(14.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(icon, color: color, size: 20),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    title,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: colorScheme.onSurface,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            content,
          ],
        ),
      ),
    );
  }

  Future<void> _applyAgent() async {
    try {
      await _controller.applyForAgent();
      if (mounted) {
        setState(() => _isPendingReview = true);
        showErrorDialog(
          context,
          message: t.applyAgent.applicationSubmitted,
          title: t.general.tips,
        );
      }
    } catch (error) {
      if (mounted) showErrorDialog(context, error: error);
    }
  }

  Future<void> _renewAgent() async {
    try {
      await _controller.renewAgent();
      if (mounted) {
        setState(() => _isPendingRenew = true);
        showErrorDialog(
          context,
          message: t.applyAgent.renewSubmitted,
          title: t.general.tips,
        );
      }
    } catch (error) {
      if (mounted) showErrorDialog(context, error: error);
    }
  }

  Widget _buildActionButton(BuildContext context) {
    final store = ref.watch(globalStoreProvider);
    final user = store.userInfo;
    final bool isAgent = user?.isAgent ?? false;
    final bool canApplyCommissionType = user?.canApplyCommissionType ?? false;
    final bool isExpired = user?.isExpiredAt() ?? false;

    final bool canRenew = isMeet && isAgent && isExpired;
    final bool canApply = isMeet && canApplyCommissionType;
    final bool isAgentActive = isAgent && !isExpired;

    if (canRenew) {
      if (_isPendingRenew) {
        return FilledButton.icon(
          onPressed: null,
          icon: const Icon(Icons.hourglass_top_rounded),
          label: Text(t.applyAgent.progress.renewInReview),
          style: FilledButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 16),
          ),
        );
      }
      return FilledButton.icon(
        onPressed: !_isApplying ? _renewAgent : null,
        icon: _isApplying
            ? const SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : const Icon(Icons.autorenew),
        label: Text(t.applyAgent.renewButton),
        style: FilledButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 16),
        ),
      );
    } else if (canApply) {
      if (_isPendingReview) {
        return FilledButton.icon(
          onPressed: null,
          icon: const Icon(Icons.hourglass_top_rounded),
          label: Text(t.applyAgent.progress.inReview),
          style: FilledButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 16),
          ),
        );
      }
      return FilledButton.icon(
        onPressed: !_isApplying ? _applyAgent : null,
        icon: _isApplying
            ? const SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : const Icon(Icons.business_center),
        label: Text(t.applyAgent.applyButton),
        style: FilledButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 16),
        ),
      );
    } else if (isAgentActive) {
      return FilledButton.icon(
        onPressed: null,
        icon: const Icon(Icons.check_circle),
        label: Text(t.applyAgent.agentActive),
        style: FilledButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 16),
        ),
      );
    } else if (user != null && !isAgent && !canApplyCommissionType) {
      return FilledButton.icon(
        onPressed: null,
        icon: const Icon(Icons.block),
        label: Text(t.applyAgent.commissionTypeNotEligible),
        style: FilledButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 16),
        ),
      );
    } else {
      return FilledButton.icon(
        onPressed: null,
        icon: const Icon(Icons.report_gmailerrorred),
        label: Text(t.applyAgent.notMeetCondition),
        style: FilledButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 16),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(inviteControllerProvider);
    final theme = Theme.of(context);
    final store = ref.watch(globalStoreProvider);
    final colorScheme = theme.colorScheme;
    final user = store.userInfo;
    final isAgent = user?.isAgent ?? false;
    final canApplyCommissionType = user?.canApplyCommissionType ?? false;
    final isExpired = user?.isExpiredAt() ?? false;

    return Scaffold(
      appBar: AppBar(
        title: Text(t.applyAgent.pageTitle),
        backgroundColor: colorScheme.surface,
        elevation: 0,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _errorMessage != null
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.error_outline, size: 64, color: colorScheme.error),
                  const SizedBox(height: 16),
                  Text(
                    _errorMessage ?? t.general.serverErr,
                    style: theme.textTheme.bodyLarge?.copyWith(
                      color: colorScheme.error,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 24),
                  FilledButton(
                    onPressed: _loadInviteData,
                    child: Text(t.general.retry),
                  ),
                ],
              ),
            )
          : RefreshIndicator(
              onRefresh: _loadInviteData,
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(16.0),
                child: SizedBox(
                  width: double.infinity,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(50),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.green.withValues(alpha: 0.15), // 阴影颜色
                              spreadRadius: 0.3, // 扩散半径
                              blurRadius: 20, // 模糊半径
                            ),
                          ],
                        ),
                        child: const Padding(
                          padding: EdgeInsets.all(8.0),
                          child: Icon(
                            Icons.handshake,
                            size: 120,
                            color: Colors.green,
                          ),
                        ),
                      ),
                      const SizedBox(height: 32),
                      Text(
                        isAgent
                            ? t.applyAgent.becomeAgent
                            : t.applyAgent.pageTitle,
                        style: theme.textTheme.headlineMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                          color: colorScheme.onSurface,
                        ),
                      ),
                      const SizedBox(height: 14),
                      Text(
                        t.applyAgent.desc,
                        style: theme.textTheme.bodyLarge?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 14),
                      _buildActionButton(context),
                      const SizedBox(height: 14),
                      // 条件卡片
                      _buildCard(
                        context: context,
                        title: t.applyAgent.requirements.title,
                        icon: Icons.rule,
                        color: Colors.blue,
                        content: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                const Icon(
                                  Icons.check_circle_outline,
                                  size: 16,
                                  color: Colors.blue,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    t.applyAgent.requirements.content(
                                      minInviteCount: _count,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            if (user != null &&
                                !isAgent &&
                                !canApplyCommissionType)
                              Padding(
                                padding: const EdgeInsets.only(top: 8),
                                child: Row(
                                  children: [
                                    const Icon(
                                      Icons.block,
                                      size: 16,
                                      color: Colors.red,
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        t.applyAgent.commissionTypeNotEligible,
                                      ),
                                    ),
                                  ],
                                ),
                              )
                            else if (!isMeet && (!isAgent || isExpired))
                              Padding(
                                padding: const EdgeInsets.only(top: 8),
                                child: Row(
                                  children: [
                                    const Icon(
                                      Icons.block,
                                      size: 16,
                                      color: Colors.red,
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        t.applyAgent.requirements.condition(
                                          validInviteCount: validInviteCount,
                                          x: (_count - validInviteCount)
                                              .clamp(0, _count),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      // 特权卡片
                      _buildCard(
                        context: context,
                        title: t.applyAgent.benefits.title,
                        icon: Icons.star,
                        color: Colors.green,
                        content: Column(
                          children: [
                            Row(
                              children: [
                                const Icon(
                                  Icons.monetization_on,
                                  size: 16,
                                  color: Colors.green,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    t.applyAgent.benefits.commission(
                                      ratio: _ratio,
                                    ),
                                    style: theme.textTheme.bodyMedium?.copyWith(
                                      color: colorScheme.onSurfaceVariant,
                                      height: 1.4,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                const Icon(
                                  Icons.card_giftcard,
                                  size: 16,
                                  color: Colors.green,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    t.applyAgent.benefits.package,
                                    style: theme.textTheme.bodyMedium?.copyWith(
                                      color: colorScheme.onSurfaceVariant,
                                      height: 1.4,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                const Icon(
                                  Icons.notifications,
                                  size: 16,
                                  color: Colors.green,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    t.applyAgent.benefits.notification,
                                    style: theme.textTheme.bodyMedium?.copyWith(
                                      color: colorScheme.onSurfaceVariant,
                                      height: 1.4,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                const Icon(
                                  Icons.schedule,
                                  size: 16,
                                  color: Colors.green,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    t.applyAgent.benefits.period(month: _month),
                                    style: theme.textTheme.bodyMedium?.copyWith(
                                      color: colorScheme.onSurfaceVariant,
                                      height: 1.4,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      // 注释卡片
                      _buildCard(
                        context: context,
                        title: t.applyAgent.note.title,
                        icon: Icons.info_outline,
                        color: Colors.orange,
                        content: Text(
                          t.applyAgent.note.content(
                            minInviteCount: _count,
                            month: _month,
                          ),
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                            height: 1.5,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
    );
  }
}
