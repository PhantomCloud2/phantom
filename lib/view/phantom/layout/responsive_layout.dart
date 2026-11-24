import 'package:material_ui/material_ui.dart';
import 'package:phantom/core/theme/tokens.dart';
import 'package:phantom/view/shared/widgets/disabled_when.dart';
import 'package:phantom/view/phantom/layout/new_bottom_nav.dart';
import 'package:phantom/view/phantom/layout/responsive_sidebar.dart';

class ResponsiveLayout extends StatelessWidget {
  const ResponsiveLayout({
    super.key,
    required this.child,
    required this.selectedIndex,
    this.disableNav = false,
  });

  final Widget child;
  final int selectedIndex;
  // 离线模式下导航整体置灰且不可点击
  final bool disableNav;

  @override
  Widget build(BuildContext context) {
    final tokens = PhantomTokens.of(context);
    final isWideScreen = MediaQuery.sizeOf(context).width >= tokens.breakpointWide;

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
        bottomNavigationBar: DisabledWhen(
          disabled: disableNav,
          child: BottomNav(selectedIndex: selectedIndex),
        ),
      );
    }
  }
}
