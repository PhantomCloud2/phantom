import 'package:phantom/view/shared/presentation/links.dart';
import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:phantom/gen/translations.g.dart';
import 'package:phantom/state/providers.dart';
import 'package:phantom/view/shared/widgets/settings_tile.dart';

class MorePage extends ConsumerWidget {
  const MorePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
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
          SettingsSectionHeader(title: t.menu.more.features.listTileTitle),
          SettingsCard(
            children: [
              SettingsTile(
                title: t.menu.more.features.applyAgent,
                icon: Icons.handshake,
                iconColor: Colors.green,
                trailing: const Icon(Icons.chevron_right),
                onTap: () {
                  context.push('/apply-agent');
                },
              ),
              SettingsTile(
                title: t.menu.more.features.officialWebsite,
                icon: Icons.public,
                iconColor: Colors.orange,
                trailing: const Icon(Icons.chevron_right),
                onTap: () => openExternalLink(store.officialWebsiteUri),
                isLast: true,
              ),
            ],
          ),

          // 财务
          SettingsSectionHeader(title: t.menu.more.finance.listTileTitle),
          SettingsCard(
            children: [
              SettingsTile(
                title: t.menu.more.finance.order,
                icon: Icons.assignment,
                iconColor: Colors.blue,
                trailing: const Icon(Icons.chevron_right),
                onTap: () {
                  context.push('/order');
                },
                isLast: true,
              ),
            ],
          ),

          // 客服支持分组
          SettingsSectionHeader(title: t.menu.more.support.listTileTitle),
          SettingsCard(
            children: [
              SettingsTile(
                title: t.menu.more.support.cs,
                icon: Icons.contact_phone,
                iconColor: Colors.red,
                trailing: const Icon(Icons.chevron_right),
                onTap: () => openExternalLink(store.customerServiceUri),
              ),
              SettingsTile(
                title: t.menu.more.support.channel,
                icon: Icons.campaign,
                iconColor: Colors.indigo,
                trailing: const Icon(Icons.chevron_right),
                onTap: () => openExternalLink(store.telegramUri),
              ),
              SettingsTile(
                title: t.menu.more.support.ticket,
                icon: Icons.comment_bank,
                iconColor: Colors.purple,
                trailing: const Icon(Icons.chevron_right),
                onTap: () {
                  context.push('/ticket');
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
