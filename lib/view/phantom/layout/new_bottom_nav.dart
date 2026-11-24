import 'package:phantom/view/shared/dialogs/error_dialog.dart';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:phantom/gen/translations.g.dart';
import 'package:phantom/view/phantom/routes.dart';
import 'package:circle_nav_bar/circle_nav_bar.dart';
import 'package:phantom/state/providers.dart';

class BottomNav extends ConsumerStatefulWidget {
  const BottomNav({super.key, this.onSelectItem, required this.selectedIndex});

  final void Function(int)? onSelectItem;
  final int selectedIndex;

  @override
  ConsumerState<BottomNav> createState() => _BottomNav();
}

class _BottomNav extends ConsumerState<BottomNav> {
  late int selectedIndex;

  @override
  void initState() {
    super.initState();
    if (widget.selectedIndex > 2) {
      selectedIndex = 0;
      // 延迟执行导航，避免在构建过程中调用
      WidgetsBinding.instance.addPostFrameCallback((_) {
        context.go(paths[1]!);
      });
    } else {
      selectedIndex = widget.selectedIndex;
    }
  }

  @override
  void didUpdateWidget(covariant BottomNav oldWidget) {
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
    final bottomPadding = MediaQuery.of(context).padding.bottom;
    // 仅在 Android 且底部有虚拟按键（padding 较大）时才添加底部间距
    final double bottomSpacing = (Platform.isAndroid && bottomPadding > 24)
        ? bottomPadding
        : 0;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle(
        systemNavigationBarColor: color.onPrimary,
        systemNavigationBarIconBrightness:
            ThemeData.estimateBrightnessForColor(color.onPrimary) ==
                Brightness.light
            ? Brightness.dark
            : Brightness.light,
      ),
      child: Container(
        color: color.onPrimary,
        padding: EdgeInsets.only(bottom: bottomSpacing),
        child: CircleNavBar(
          activeIcons: const [
            Icon(Icons.shopping_basket, color: Colors.white),
            Icon(Icons.hub, color: Colors.white),
            Icon(Icons.person, color: Colors.white),
          ],
          inactiveIcons: const [
            Icon(Icons.shopping_basket_outlined),
            Icon(Icons.hub_outlined),
            Icon(Icons.person_outlined),
          ],
          levels: [t.menu.store, t.menu.connect, t.menu.my],
          activeLevelsStyle: TextStyle(
            fontSize: 8,
            fontWeight: FontWeight.bold,
            color: color.primary,
          ),
          inactiveLevelsStyle: const TextStyle(fontSize: 13),
          color: color.onPrimary,
          height: 65,
          circleWidth: 60,
          // padding: const EdgeInsets.only(left: 16, right: 16, bottom: 20),
          // cornerRadius: const BorderRadius.only(
          //   topLeft: Radius.circular(8),
          //   topRight: Radius.circular(8),
          //   bottomRight: Radius.circular(24),
          //   bottomLeft: Radius.circular(24),
          // ),
          shadowColor: color.shadow.withValues(alpha: 0.2),
          circleShadowColor: color.primary.withValues(alpha: 0.3),
          elevation: 5,
          // gradient: const LinearGradient(
          //   begin: Alignment.topRight,
          //   end: Alignment.bottomLeft,
          //   colors: [Colors.blue, Colors.red],
          // ),
          circleGradient: LinearGradient(
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
            colors: [color.primary, color.primary.withValues(alpha: 0.5)],
          ),
          activeIndex: selectedIndex,
          onTap: (index) {
            if (!store.isLogin && index == 0) {
              showErrorDialog(context, message: t.menu.needLogin);
              return;
            }
            setState(() {
              selectedIndex = index;
            });
            goRouter.go(paths[index] ?? '/');
          },
          // items: getAppBarDestinations(globalStore),
        ),
      ),
    );
  }
}
