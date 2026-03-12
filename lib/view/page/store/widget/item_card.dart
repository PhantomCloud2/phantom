import 'package:flutter/material.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:phantom/data/const.dart';
import 'package:phantom/gen/translations.g.dart';
import 'package:phantom/store/index.dart';
import 'package:phantom/store/providers.dart';
import 'package:phantom/types/plan.dart';
import 'package:phantom/utils/index.dart';
import 'package:phantom/view/page/store/create_order.dart';
import 'package:html/parser.dart' as html_parser;

class ItemCard extends ConsumerWidget {
  const ItemCard({
    super.key,
    required this.plan,
  });
  final Plan plan;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ThemeData theme = Theme.of(context);
    final store = ref.watch(globalStoreProvider);
    final uC = store.uC;

    return Container(
      margin: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        color: theme.colorScheme.surface,
        border: Border.all(
          color: theme.colorScheme.outline.withOpacity(0.2),
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: theme.colorScheme.shadow.withOpacity(0.05),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 头部区域
          _buildHeader(context, theme, uC),

          // 内容区域
          Padding(
            padding: const EdgeInsets.all(16),
            child: _ItemContent(plan: plan, theme: theme),
          ),

          // 底部按钮
          _buildFooter(context, theme, store),
        ],
      ),
    );
  }

  Widget _buildHeader(BuildContext context, ThemeData theme, uC) {
    final firstPrice = getFirstPrice(plan);
    final priceText =
        '${uC?.currencySymbol} ${(firstPrice[0]['price'] / 100).toStringAsFixed(2)}';
    final period = periodText[firstPrice[0]['period']];

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
          color: theme.colorScheme.primaryContainer.withOpacity(0.3),
          // borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
          borderRadius: const BorderRadius.all(Radius.circular(16))),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  plan.name,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: theme.colorScheme.onSurface,
                  ),
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: theme.colorScheme.primaryContainer,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  '$priceText / $period',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: theme.colorScheme.primary,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildFooter(
      BuildContext context, ThemeData theme, GlobalStore store) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      child: SizedBox(
        width: double.infinity,
        height: 40,
        child: FilledButton.icon(
          onPressed: () {
            store.toggleBottomNav();
            Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => CreateOrder(plan: plan)),
            ).then((_) => store.toggleBottomNav());
          },
          icon: const Icon(Icons.shopping_cart_outlined, size: 20),
          label: Text(
            t.store.buyNow,
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
          ),
          style: FilledButton.styleFrom(
            backgroundColor: theme.colorScheme.primary,
            foregroundColor: theme.colorScheme.onPrimary,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            elevation: 0,
          ),
        ),
      ),
    );
  }
}

class _ItemContent extends StatelessWidget {
  const _ItemContent({
    required this.plan,
    required this.theme,
  });

  final Plan plan;
  final ThemeData theme;

  @override
  Widget build(BuildContext context) {
    final document = html_parser.parse(plan.content ?? '');
    final cleanContent = document.body?.text ?? '';
    final lines = cleanContent
        .split('\n')
        .where((line) => line.trim().isNotEmpty)
        .toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // 流量和速率信息
        _buildStatsRow(context),

        // 功能特性列表
        if (lines.isNotEmpty) ...[
          const SizedBox(height: 16),
          _buildFeaturesList(lines),
        ],
      ],
    );
  }

  Widget _buildStatsRow(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: _buildStatCard(
            context,
            icon: Icons.cloud_download_outlined,
            title: t.store.flow,
            value: '${plan.transferEnable} GB',
            color: Colors.blue,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _buildStatCard(
            context,
            icon: Icons.speed_outlined,
            title: t.store.speed,
            value: (plan.speedLimit ?? 0) > 0
                ? '${plan.speedLimit} Mbps'
                : t.store.unlimited,
            color: Colors.green,
          ),
        ),
      ],
    );
  }

  Widget _buildStatCard(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String value,
    required Color color,
  }) {
    final theme = Theme.of(context);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: color.withOpacity(0.2),
          width: 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                icon,
                size: 20,
                color: color,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: theme.colorScheme.onSurface.withOpacity(0.7),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            value,
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFeaturesList(List<String> lines) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          t.store.features,
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w600,
            color: theme.colorScheme.onSurface,
          ),
        ),
        const SizedBox(height: 8),
        ...lines.map((line) => Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    margin: const EdgeInsets.only(top: 6),
                    width: 6,
                    height: 6,
                    decoration: BoxDecoration(
                      color: theme.colorScheme.primary,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      line.trim(),
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w400,
                        color: theme.colorScheme.onSurface.withOpacity(0.8),
                        height: 1.4,
                      ),
                    ),
                  ),
                ],
              ),
            )),
      ],
    );
  }
}
