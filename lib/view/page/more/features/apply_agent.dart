import 'package:flutter/material.dart';
import 'package:phantom/gen/translations.g.dart';
import 'package:phantom/services/apis/invite.dart';
import 'package:phantom/services/apis/ticket.dart';
import 'package:phantom/store/index.dart';
import 'package:provider/provider.dart';

class ApplyAgentPage extends StatefulWidget {
  const ApplyAgentPage({super.key});

  @override
  State<ApplyAgentPage> createState() => _ApplyAgentPageState();
}

class _ApplyAgentPageState extends State<ApplyAgentPage> {
  final InviteService _inviteService = InviteService();
  final TicketService _ticketService = TicketService();
  bool _isLoading = false;
  bool _isApplying = false;
  List<int> _inviteStat = [];
  String? _errorMessage;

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

  Future<void> _applyAgent() async {
    final store = Provider.of<GlobalStore>(context, listen: false);

    // 检查是否已经是代理
    if (store.isAgent) {
      store.showAlert(context, '您已经是代理商了');
      return;
    }

    // 检查有效邀请人数是否满50个
    final validInviteCount = _inviteStat.isNotEmpty ? _inviteStat[0] : 0;
    if (validInviteCount < 50) {
      store.showAlert(
          context, '申请代理需要至少50个有效邀请用户，您当前有效邀请用户数：$validInviteCount');
      return;
    }

    try {
      setState(() {
        _isApplying = true;
      });

      // TODO: 这里使用假代码代替工单创建
      // await _ticketService.createTicket('申请代理', '我想申请成为代理商，当前有效邀请用户数：$validInviteCount');

      // 模拟工单创建成功
      await Future.delayed(const Duration(seconds: 1));

      store.showAlert(context, '代理申请已提交，请等待审核');
    } catch (e) {
      store.showAlert(context, '申请失败：${e.toString()}');
    } finally {
      setState(() {
        _isApplying = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final store = Provider.of<GlobalStore>(context);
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
                    padding: const EdgeInsets.all(24.0),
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
                            store.isAgent ? '你已成为代理商' : t.applyAgent.pageTitle,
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
                          const SizedBox(height: 48),
                          if (!store.isAgent)
                            FilledButton.icon(
                              onPressed: !_isApplying ? _applyAgent : null,
                              icon: _isApplying
                                  ? const SizedBox(
                                      width: 16,
                                      height: 16,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    )
                                  : const Icon(Icons.business_center),
                              label: Text('申请代理'),
                              style: FilledButton.styleFrom(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 32,
                                  vertical: 16,
                                ),
                              ),
                            ),
                          if (store.isAgent)
                            Container(
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                color: colorScheme.primaryContainer,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    Icons.verified,
                                    color: colorScheme.primary,
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    '您已是代理商',
                                    style: TextStyle(
                                      color: colorScheme.primary,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ],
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
