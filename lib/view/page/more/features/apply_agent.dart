import 'package:flutter/material.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:phantom/gen/translations.g.dart';
import 'package:phantom/services/apis/invite.dart';
import 'package:phantom/services/apis/ticket.dart';
import 'package:phantom/store/providers.dart';

class ApplyAgentPage extends ConsumerStatefulWidget {
  const ApplyAgentPage({super.key});

  @override
  ConsumerState<ApplyAgentPage> createState() => _ApplyAgentPageState();
}

class _ApplyAgentPageState extends ConsumerState<ApplyAgentPage> {
  final InviteService _inviteService = InviteService();
  final TicketService _ticketService = TicketService();
  bool _isLoading = false;
  bool _isApplying = false;
  List<int> _inviteStat = [];
  String? _errorMessage;

  final int _count = 50;
  final int _ratio = 40;
  final int _month = 3;

  @override
  void initState() {
    super.initState();
    _loadInviteData();
  }

  Future<void> _loadInviteData() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final response = await _inviteService.getInviteCodeList();
      setState(() {
        _inviteStat = response.data.stat;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _errorMessage = e.toString();
        _isLoading = false;
      });
    }
  }

  int get validInviteCount => _inviteStat.isNotEmpty ? _inviteStat[5] : 0;
  bool get isMeet => validInviteCount >= _count;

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
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
      ),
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
                    color: color.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(
                    icon,
                    color: color,
                    size: 20,
                  ),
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
    final store = ref.read(globalStoreProvider);

    // 检查是否已经是代理
    if (store.isAgent) {
      store.showAlert(context, t.applyAgent.alreadyAgent);
      return;
    }

    // 检查有效邀请人数是否满50个
    if (!isMeet) {
      store.showAlert(
          context,
          t.applyAgent.requirements.condition(
              validInviteCount: validInviteCount,
              x: _count - validInviteCount));
      return;
    }

    try {
      setState(() {
        _isApplying = true;
      });

      await _ticketService.createTicket(
          '[代理申请] 本工单由系统发出', 2, '代理申请，当前有效邀请用户数：$validInviteCount');

      store.showAlert(context, t.applyAgent.applicationSubmitted);
    } catch (e) {
      store.showAlert(
          context, t.applyAgent.applicationFailed(error: e.toString()));
    } finally {
      setState(() {
        _isApplying = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final store = ref.watch(globalStoreProvider);
    final colorScheme = theme.colorScheme;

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
                      Icon(
                        Icons.error_outline,
                        size: 64,
                        color: colorScheme.error,
                      ),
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
                                  color: Colors.green.withOpacity(0.15), // 阴影颜色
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
                            store.isAgent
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
                          if (!store.isAgent)
                            isMeet
                                ? FilledButton.icon(
                                    onPressed:
                                        !_isApplying ? _applyAgent : null,
                                    icon: _isApplying
                                        ? const SizedBox(
                                            width: 16,
                                            height: 16,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                            ),
                                          )
                                        : const Icon(Icons.business_center),
                                    label: Text(t.applyAgent.applyButton),
                                    style: FilledButton.styleFrom(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 32,
                                        vertical: 16,
                                      ),
                                    ),
                                  )
                                : FilledButton.icon(
                                    onPressed: null,
                                    icon:
                                        const Icon(Icons.report_gmailerrorred),
                                    label: Text(t.applyAgent.notMeetCondition),
                                    style: FilledButton.styleFrom(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 32,
                                        vertical: 16,
                                      ),
                                    ),
                                  ),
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
                                      Text(t.applyAgent.requirements.content(
                                        minInviteCount: _count,
                                      )),
                                    ],
                                  ),
                                  if (isMeet || store.isAgent)
                                    const SizedBox()
                                  else
                                    Row(
                                      children: [
                                        const Icon(
                                          Icons.block,
                                          size: 16,
                                          color: Colors.red,
                                        ),
                                        const SizedBox(width: 8),
                                        Text(t.applyAgent.requirements
                                            .condition(
                                                validInviteCount:
                                                    validInviteCount,
                                                x: _count - validInviteCount)),
                                      ],
                                    )
                                ],
                              )),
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
                                        style: theme.textTheme.bodyMedium
                                            ?.copyWith(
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
                                        style: theme.textTheme.bodyMedium
                                            ?.copyWith(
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
                                        style: theme.textTheme.bodyMedium
                                            ?.copyWith(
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
                                        t.applyAgent.benefits.period(
                                          month: _month,
                                        ),
                                        style: theme.textTheme.bodyMedium
                                            ?.copyWith(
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
