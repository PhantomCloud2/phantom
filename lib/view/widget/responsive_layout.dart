import 'package:flutter/material.dart';
import 'package:phantom/view/widget/disabled_when.dart';
import 'package:phantom/view/widget/new_bottom_nav.dart';
import 'package:phantom/view/widget/responsive_sidebar.dart';

class ResponsiveLayout extends StatelessWidget {
  const ResponsiveLayout({
    super.key,
    required this.child,
    required this.selectedIndex,
    required this.showBottomNav,
    this.disableNav = false,
  });

  final Widget child;
  final int selectedIndex;
  final bool showBottomNav;
  // 离线模式下导航整体置灰且不可点击
  final bool disableNav;

  // 定义断点：宽度大于等于 768px 时使用侧边栏
  static const double breakpoint = 768.0;

  @override
  Widget build(BuildContext context) {
    final isWideScreen = MediaQuery.sizeOf(context).width >= breakpoint;

    if (isWideScreen) {
      // 宽屏模式：使用侧边栏布局
      return Scaffold(
        body: Row(
          children: [
            DisabledWhen(
              disabled: disableNav,
              child: ResponsiveSidebar(selectedIndex: selectedIndex),
            ),
            Expanded(child: child),
          ],
        ),
      );
    } else {
      // 窄屏模式：使用底部导航栏
      return Scaffold(
        body: child,
        bottomNavigationBar: showBottomNav
            ? DisabledWhen(
                disabled: disableNav,
                child: BottomNav(selectedIndex: selectedIndex),
              )
            : null,
      );
    }
  }
}
