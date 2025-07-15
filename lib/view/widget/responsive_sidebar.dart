import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:phantom/data/route.dart';
import 'package:phantom/store/index.dart';
import 'package:provider/provider.dart';

class ResponsiveSidebar extends StatefulWidget {
  const ResponsiveSidebar({
    super.key,
    required this.selectedIndex,
  });

  final int selectedIndex;

  @override
  State<ResponsiveSidebar> createState() => _ResponsiveSidebarState();
}

class _ResponsiveSidebarState extends State<ResponsiveSidebar> {
  late int selectedIndex;

  @override
  void initState() {
    super.initState();
    selectedIndex = widget.selectedIndex;
  }

  @override
  void didUpdateWidget(covariant ResponsiveSidebar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.selectedIndex != oldWidget.selectedIndex) {
      selectedIndex = widget.selectedIndex;
    }
  }

  @override
  Widget build(BuildContext context) {
    final goRouter = GoRouter.of(context);
    final theme = Theme.of(context);
    final color = theme.colorScheme;
    final store = Provider.of<GlobalStore>(context);

    final navigationItems = [
      {
        'icon': Icons.home_outlined,
        'activeIcon': Icons.home,
        'label': '首页',
        'index': 1,
      },
      {
        'icon': Icons.shopping_basket_outlined,
        'activeIcon': Icons.shopping_basket,
        'label': '商城',
        'index': 0,
      },
      {
        'icon': Icons.content_paste,
        'activeIcon': Icons.assignment,
        'label': '订单列表',
        'index': 6,
      },
      {
        'icon': Icons.chat_outlined,
        'activeIcon': Icons.chat,
        'label': '工单列表',
        'index': 7,
      },
      {
        'icon': Icons.settings_outlined,
        'activeIcon': Icons.settings,
        'label': '设置',
        'index': 8,
      },
    ];

    return Container(
      width: 220,
      decoration: BoxDecoration(
        color: color.surface,
        border: Border(
          right: BorderSide(
            color: color.outline.withOpacity(0.2),
            width: 0.8,
          ),
        ),
      ),
      child: Column(
        children: [
          // 应用标题区域
          Container(
            padding: const EdgeInsets.all(24),
            child: Row(
              children: [
                IconTheme(
                    data: theme.iconTheme,
                    child: Image.asset('assets/images/logo-t.png',
                        width: 36, height: 36)),
                const SizedBox(width: 12),
                Text(
                  'Phantom',
                  style: theme.textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w500,
                    color: color.primary,
                  ),
                ),
              ],
            ),
          ),

          Divider(
            height: 0.8,
            color: color.outline.withOpacity(0.2),
          ),

          // 导航项
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.symmetric(vertical: 8),
              itemCount: navigationItems.length,
              itemBuilder: (context, index) {
                final item = navigationItems[index];
                final isSelected = selectedIndex == item['index'];
                final isEnabled = item['index'] != 0 || store.isLogin;

                return Container(
                  margin: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 2,
                  ),
                  child: ListTile(
                    leading: Icon(
                      isSelected
                          ? item['activeIcon'] as IconData
                          : item['icon'] as IconData,
                      color: isEnabled
                          ? (isSelected ? color.primary : color.onSurface)
                          : color.onSurface.withOpacity(0.38),
                    ),
                    title: Text(
                      item['label'] as String,
                      style: theme.textTheme.bodyLarge?.copyWith(
                        color: isEnabled
                            ? (isSelected ? color.primary : color.onSurface)
                            : color.onSurface.withOpacity(0.38),
                        fontWeight:
                            isSelected ? FontWeight.w600 : FontWeight.normal,
                      ),
                    ),
                    selected: isSelected,
                    selectedTileColor: color.primaryContainer.withOpacity(0.3),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    onTap: isEnabled
                        ? () {
                            if (!store.isLogin && item['index'] == 0) {
                              store.showAlert(context, '请先登录~');
                              return;
                            }
                            setState(() {
                              selectedIndex = item['index'] as int;
                            });
                            goRouter.go(paths[item['index']] ?? '/');
                          }
                        : () {
                            if (item['index'] == 0) {
                              store.showAlert(context, '请先登录~');
                            }
                          },
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
