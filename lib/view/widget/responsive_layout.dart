import 'package:flutter/material.dart';
import 'package:phantom/view/widget/new_bottom_nav.dart';
import 'package:phantom/view/widget/responsive_sidebar.dart';

class ResponsiveLayout extends StatelessWidget {
  const ResponsiveLayout({
    super.key,
    required this.child,
    required this.selectedIndex,
    required this.showBottomNav,
  });

  final Widget child;
  final int selectedIndex;
  final bool showBottomNav;

  // 定义断点：宽度大于等于 768px 时使用侧边栏
  static const double breakpoint = 768.0;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isWideScreen = constraints.maxWidth >= breakpoint;
        
        if (isWideScreen) {
          // 宽屏模式：使用侧边栏布局
          return Scaffold(
            body: Row(
              children: [
                if (showBottomNav)
                  ResponsiveSidebar(
                    selectedIndex: selectedIndex,
                  ),
                Expanded(
                  child: child,
                ),
              ],
            ),
          );
        } else {
          // 窄屏模式：使用底部导航栏
          return Scaffold(
            body: child,
            bottomNavigationBar: showBottomNav
                ? BottomNav(
                    selectedIndex: selectedIndex,
                  )
                : null,
          );
        }
      },
    );
  }
}