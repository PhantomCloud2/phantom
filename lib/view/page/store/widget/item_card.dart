import 'package:flutter/material.dart';
import 'package:phantom/data/const.dart';
import 'package:phantom/store/index.dart';
import 'package:phantom/types/plan.dart';
import 'package:phantom/utils/index.dart';
import 'package:phantom/view/page/store/create_order.dart';
import 'package:provider/provider.dart';
import 'package:html/parser.dart' as html_parser;

class ItemCard extends StatelessWidget {
  const ItemCard({
    super.key,
    required this.plan,
    // required this.uC,
  });
  final Plan plan;
  // final ThemeData theme;
  // final UserCommonConfig? uC;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final store = Provider.of<GlobalStore>(context);
    final uC = store.uC;
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 8),
      elevation: 0.0,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius:
                const BorderRadius.vertical(top: Radius.circular(8)), // 设置圆角半径
            child: Container(
              color: theme.colorScheme.surfaceContainer,
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    plan.name,
                    style: TextStyle(
                      fontSize: theme.textTheme.titleMedium?.fontSize,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  AbsorbPointer(
                    child: FilledButton.tonal(
                      onPressed: () {},
                      child: Text(
                        '${uC?.currencySymbol} ${(getFirstPrice(plan)[0]['price'] / 100).toStringAsFixed(2)}  / ${periodText[getFirstPrice(plan)[0]['period']]}',
                        style: TextStyle(
                          fontSize: theme.textTheme.titleSmall?.fontSize,
                          color: Theme.of(context)
                              .colorScheme
                              .primary, // 设置字体颜色为主色
                        ),
                      ),
                    ),
                  )
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(14),
            child: _ItemContent(plan: plan, theme: theme),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
            child: FilledButton.icon(
              onPressed: () {
                store.toggleBottomNav();
                Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (_) => CreateOrder(plan: plan)))
                    .then((_) => store.toggleBottomNav());
              },
              icon: const Icon(Icons.shopping_bag_outlined),
              label: const Text('购买'),
              style: FilledButton.styleFrom(
                minimumSize: const Size(double.infinity, 40), // 设置按钮宽度为最大
              ),
            ),
          )
        ],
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
        .toList(); // 在 build 方法中初始化
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
        Expanded(
          child: buildFlowCard(context),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: buildSpeedCard(context),
        ),
      ]),
      if (lines.isNotEmpty) const SizedBox(height: 8),
      if (lines.isNotEmpty)
        ...lines.map((line) => Padding(
              padding:
                  const EdgeInsets.symmetric(horizontal: 8.0, vertical: 4.0),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      line.trim(),
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                        // color: Colors.black87,
                        height: 1,
                      ),
                    ),
                  ),
                ],
              ),
            ))
    ]);
    // return Text(
    //   plan.content,
    //   style: TextStyle(
    //     fontSize: theme.textTheme.bodySmall?.fontSize,
    //     color: theme.colorScheme.secondary,
    //   ),
    // );
  }

  Widget buildFlowCard(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final TextTheme textTheme = theme.textTheme;
    return Card(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
        side: BorderSide(color: Colors.amber[600]!, width: 2.0),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '套餐流量',
              style: TextStyle(
                fontSize: textTheme.titleSmall?.fontSize,
                fontWeight: FontWeight.w500,
                color: Colors.amber[700],
              ),
            ),
            const SizedBox(height: 4.0),
            Row(
              mainAxisAlignment: MainAxisAlignment.start,
              children: [
                Text(
                  '${plan.transferEnable} GB',
                  style: TextStyle(
                    fontSize: 24.0,
                    fontWeight: FontWeight.normal,
                    color: Colors.amber[600],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget buildSpeedCard(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final TextTheme textTheme = theme.textTheme;
    return Card(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
        side: BorderSide(color: theme.colorScheme.secondary, width: 2.0),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '连接速率',
              style: TextStyle(
                fontSize: textTheme.titleSmall?.fontSize,
                fontWeight: FontWeight.w500,
                color: theme.colorScheme.secondary,
              ),
            ),
            const SizedBox(height: 4.0),
            Row(
              mainAxisAlignment: MainAxisAlignment.start,
              children: [
                Text(
                  (plan.speedLimit ?? 0) > 0
                      ? '${plan.speedLimit} Mbps'
                      : '无限制',
                  style: TextStyle(
                    fontSize: 24.0,
                    fontWeight: FontWeight.normal,
                    color: theme.colorScheme.secondary,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
