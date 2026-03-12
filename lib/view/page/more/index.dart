import 'package:flutter/material.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:phantom/gen/translations.g.dart';
import 'package:phantom/store/providers.dart';
import 'package:phantom/view/page/more/features/apply_agent.dart';
import 'package:phantom/view/page/my/order.dart';
import 'package:phantom/view/page/my/ticket/index.dart';
import 'package:url_launcher/url_launcher.dart';

const _officialChannelUrl = 'https://t.me/+KkJpoRlvXbgzZDc1';

class MorePage extends ConsumerStatefulWidget {
  const MorePage({super.key});

  @override
  ConsumerState<MorePage> createState() => _MorePageState();
}

class _MorePageState extends ConsumerState<MorePage> {
  Widget _buildSectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 26, 24, 6),
      child: Text(
        title,
        style: Theme.of(context).textTheme.titleMedium?.copyWith(
              color: Theme.of(context).colorScheme.primary,
              fontWeight: FontWeight.w600,
            ),
      ),
    );
  }

  Widget _buildSettingsCard({required List<Widget> children}) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Card(
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(
            color:
                Theme.of(context).colorScheme.outlineVariant.withOpacity(0.2),
            width: 1,
          ),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: Column(
            children: children,
          ),
        ),
      ),
    );
  }

  Widget _buildSettingsTile({
    required String title,
    String? subtitle,
    required IconData icon,
    Widget? trailing,
    VoidCallback? onTap,
    Color? titleColor,
    Color? iconColor,
    bool isLast = false,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          decoration: BoxDecoration(
            border: isLast
                ? null
                : Border(
                    bottom: BorderSide(
                      color: Theme.of(context)
                          .colorScheme
                          .outlineVariant
                          .withOpacity(0.5),
                      width: 0.5,
                    ),
                  ),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: iconColor?.withOpacity(0.1) ??
                      Theme.of(context)
                          .colorScheme
                          .primaryContainer
                          .withOpacity(0.3),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  icon,
                  size: 24,
                  color: iconColor ?? Theme.of(context).colorScheme.primary,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                            fontWeight: FontWeight.w500,
                            color: titleColor,
                          ),
                    ),
                    if (subtitle != null) ...[
                      const SizedBox(height: 4),
                      Text(
                        subtitle,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              color: Theme.of(context)
                                  .colorScheme
                                  .onSurfaceVariant,
                            ),
                      ),
                    ],
                  ],
                ),
              ),
              if (trailing != null) ...[
                const SizedBox(width: 12),
                trailing,
              ],
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final store = ref.watch(globalStoreProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(t.menu.more.title),
        elevation: 0,
        scrolledUnderElevation: 0,
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          // 功能
          _buildSectionHeader(t.menu.more.features.listTileTitle),
          _buildSettingsCard(children: [
            _buildSettingsTile(
              title: t.menu.more.features.applyAgent,
              icon: Icons.handshake,
              iconColor: Colors.green,
              trailing: const Icon(Icons.chevron_right),
              onTap: () {
                store.toggleBottomNav();
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const ApplyAgentPage()),
                ).then((_) => store.toggleBottomNav());
              },
            ),
            _buildSettingsTile(
              title: t.menu.more.features.officialWebsite,
              icon: Icons.public,
              iconColor: Colors.orange,
              trailing: const Icon(Icons.chevron_right),
              onTap: () async {
                final u = Uri.parse(store.owUrl);
                await launchUrl(u, mode: LaunchMode.platformDefault);
                // store.showAlert(context, t.my.comingSoon);
              },
              isLast: true,
            )
          ]),

          // 财务
          _buildSectionHeader(t.menu.more.finance.listTileTitle),
          _buildSettingsCard(
            children: [
              _buildSettingsTile(
                title: t.menu.more.finance.order,
                icon: Icons.assignment,
                iconColor: Colors.blue,
                trailing: const Icon(Icons.chevron_right),
                onTap: () {
                  store.toggleBottomNav();
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const MyOrder()),
                  ).then((_) => store.toggleBottomNav());
                },
                isLast: true,
              ),
            ],
          ),

          // 客服支持分组
          _buildSectionHeader(t.menu.more.support.listTileTitle),
          _buildSettingsCard(
            children: [
              _buildSettingsTile(
                title: t.menu.more.support.cs,
                icon: Icons.contact_phone,
                iconColor: Colors.red,
                trailing: const Icon(Icons.chevron_right),
                onTap: () async {
                  final queryParameters = {
                    'email': store.userInfo?.email ?? '',
                    'Plan': store.sub?.plan?.name ?? '',
                    'Balance': store.userInfo?.balance.toString() ?? '',
                    'ExpireTime': DateTime.fromMillisecondsSinceEpoch(
                            (store.sub?.expiredAt ?? 0) * 1000)
                        .toString()
                        .split('.')[0],
                    'UsedTraffic': store.flowData['usedFlow'].toString(),
                    'AllTraffic': store.flowData['totalFlow'].toString(),
                  };
                  final u = Uri.parse(store.chatUrl)
                      .replace(queryParameters: queryParameters);
                  await launchUrl(u, mode: LaunchMode.platformDefault);
                },
              ),
              _buildSettingsTile(
                title: t.menu.more.support.channel,
                icon: Icons.campaign,
                iconColor: Colors.indigo,
                trailing: const Icon(Icons.chevron_right),
                onTap: () async {
                  await launchUrl(
                    Uri.parse(_officialChannelUrl),
                    mode: LaunchMode.platformDefault,
                  );
                },
              ),
              _buildSettingsTile(
                title: t.menu.more.support.ticket,
                icon: Icons.comment_bank,
                iconColor: Colors.purple,
                trailing: const Icon(Icons.chevron_right),
                onTap: () {
                  store.toggleBottomNav();
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const TicketListPage()),
                  ).then((_) => store.toggleBottomNav());
                },
                isLast: true,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
