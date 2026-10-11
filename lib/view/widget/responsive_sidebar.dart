import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:phantom/data/route.dart';
import 'package:phantom/gen/translations.g.dart';
import 'package:phantom/store/providers.dart';
import 'package:phantom/types/user.dart';

class ResponsiveSidebar extends ConsumerStatefulWidget {
  const ResponsiveSidebar({
    super.key,
    required this.selectedIndex,
  });

  final int selectedIndex;

  @override
  ConsumerState<ResponsiveSidebar> createState() => _ResponsiveSidebarState();
}

class _ResponsiveSidebarState extends ConsumerState<ResponsiveSidebar> {
  late int selectedIndex;
  PackageInfo? p;
  List<Map<String, dynamic>> get navigationItems {
    final store = ref.watch(globalStoreProvider);

    final List<Map<String, dynamic>> auth = [
      {
        'icon': Icons.login,
        'activeIcon': Icons.login,
        'label': t.auth.login.pageTitle,
        'index': 3,
      },
      {
        'icon': Icons.person_add_alt,
        'activeIcon': Icons.person_add_alt,
        'label': t.auth.register.pageTitle,
        'index': 4,
      },
      {
        'icon': Icons.lock_outline,
        'activeIcon': Icons.lock,
        'label': t.auth.reset.pageTitle,
        'index': 5,
      },
    ];

    List<Map<String, dynamic>> loginOk = [
      {
        'icon': Icons.shopping_basket_outlined,
        'activeIcon': Icons.shopping_basket,
        'label': t.menu.store,
        'index': 0,
      },
      {
        'icon': Icons.card_giftcard_outlined,
        'activeIcon': Icons.card_giftcard,
        'label': t.menu.invite,
        'index': 9,
      },
      {
        'icon': Icons.emoji_events_outlined,
        'activeIcon': Icons.emoji_events,
        'label': t.menu.dailyCheckIn,
        'index': 10,
      },
      {
        'icon': Icons.more_horiz_outlined,
        'activeIcon': Icons.more_horiz,
        'label': t.menu.more.title,
        'index': 11,
      },
    ];

    return [
      {
        'icon': Icons.home_outlined,
        'activeIcon': Icons.home,
        'label': t.menu.home,
        'index': 1,
      },
      if (store.isLogin) ...loginOk else ...auth,
      {
        'icon': Icons.settings_outlined,
        'activeIcon': Icons.settings,
        'label': t.menu.settings,
        'index': 8,
      },
    ];
  }

  Future<void> getCurV() async {
    final cur = await PackageInfo.fromPlatform();
    setState(() {
      p = cur;
    });
  }

  @override
  void initState() {
    super.initState();
    getCurV();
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
    final store = ref.watch(globalStoreProvider);

    UserInfo? u = store.userInfo;
    Subscribe? sub = store.sub;
    // final expAt =
    //     DateTime.fromMillisecondsSinceEpoch((sub?.expiredAt ?? 0) * 1000);
    final avatar = u?.email.split('@')[1] == 'qq.com'
        ? 'https://q1.qlogo.cn/g?b=qq&s=640&nk=${u?.email.split('@').first}'
        : 'https://www.loliapi.com/acg/pp/';

    return SafeArea(
      child: Container(
        width: 240,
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
            // Container(
            //   padding: const EdgeInsets.all(16),
            //   child: Row(
            //     mainAxisAlignment: MainAxisAlignment.center,
            //     children: [
            //       // IconTheme(
            //       //     data: theme.iconTheme,
            //       //     child: Image.asset('assets/images/logo-t.png',
            //       //         width: 36, height: 36)),
            //       // const SizedBox(width: 12),
            //       Text(
            //         'Phantom',
            //         style: theme.textTheme.headlineSmall?.copyWith(
            //           fontWeight: FontWeight.w500,
            //           color: color.primary,
            //         ),
            //       ),
            //     ],
            //   ),
            // ),

            // 用户信息
            ListTile(
              leading: CircleAvatar(
                backgroundImage: (store.isOfflineMode || u == null)
                    ? null
                    : NetworkImage(avatar),
                child: (store.isOfflineMode || u == null)
                    ? const Icon(Icons.person_outline_rounded)
                    : null,
              ),
              title: Text(
                store.isOfflineMode
                    ? t.splash.offlineMode
                    : (u?.email ?? t.auth.notLogin),
                overflow: TextOverflow.ellipsis,
              ),
              subtitle: Align(
                alignment: Alignment.centerLeft,
                child: IntrinsicWidth(
                  child: Container(
                    margin: const EdgeInsets.only(top: 4),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: Colors.orange.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: Colors.orange.withOpacity(0.2),
                        width: 1,
                      ),
                    ),
                    child: Text(
                      store.isOfflineMode
                          ? t.home.offlinePlan
                          : (store.isLogin
                              ? sub?.plan?.name != null
                                  ? '${sub?.plan?.name}'
                                  : t.my.noBuy
                              : t.my.noBuy),
                      style: const TextStyle(
                        color: Colors.orange,
                        height: 1.2,
                      ),
                    ),
                  ),
                ),
              ),
            ),

            const SizedBox(height: 4),

            // 导航项
            Expanded(
              child: ListView.builder(
                padding: const EdgeInsets.symmetric(vertical: 8),
                itemCount: navigationItems.length,
                itemBuilder: (context, index) {
                  final item = navigationItems[index];
                  final isSelected = selectedIndex == item['index'];

                  return Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 2,
                    ),
                    child: Material(
                      color: Colors.transparent,
                      borderRadius: BorderRadius.circular(12),
                      clipBehavior: Clip.antiAlias,
                      child: ListTile(
                        leading: Icon(
                          isSelected
                              ? item['activeIcon'] as IconData
                              : item['icon'] as IconData,
                          color: isSelected ? color.primary : color.onSurface,
                        ),
                        title: Text(
                          item['label'] as String,
                          style: theme.textTheme.bodyLarge?.copyWith(
                            color: isSelected ? color.primary : color.onSurface,
                            fontWeight:
                                isSelected ? FontWeight.w600 : FontWeight.normal,
                          ),
                        ),
                        selected: isSelected,
                        selectedTileColor: color.primaryContainer.withOpacity(0.6),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        onTap: () {
                          if (item['index'] != null) {
                            setState(() {
                              selectedIndex = item['index'] as int;
                            });
                            goRouter.go(paths[item['index']] ?? '/');
                          }
                          if (item['onClick'] != null) {
                            item['onClick']();
                          }
                        },
                      ),
                    ),
                  );
                },
              ),
            ),

            Padding(
              padding: const EdgeInsets.all(8),
              child: Text(
                '${t.menu.version}: v${p?.version}',
                style: TextStyle(
                  fontSize: 12,
                  color: color.onSurface.withOpacity(0.6),
                ),
              ),
            )
          ],
        ),
      ),
    );
  }
}
