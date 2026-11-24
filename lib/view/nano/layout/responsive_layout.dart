import 'package:material_ui/material_ui.dart';
import 'package:phantom/core/theme/tokens.dart';
import 'package:phantom/view/nano/widgets/nano_bottom_nav.dart';
import 'package:phantom/view/nano/widgets/nano_sidebar.dart';
import 'package:phantom/view/shared/widgets/disabled_when.dart';

/// Nano 专属响应式外壳布局（支持桌面端浅灰侧边栏与移动端悬浮胶囊底栏）
class NanoResponsiveLayout extends StatelessWidget {
  final Widget child;
  final int selectedIndex;
  final bool disableNav;
  final String? currentPath;

  const NanoResponsiveLayout({
    super.key,
    required this.child,
    required this.selectedIndex,
    this.disableNav = false,
    this.currentPath,
  });

  bool get _showBottomNav {
    if (currentPath == null) return true;
    const topLevelRoutes = {
      '/home',
      '/store',
      '/account',
      '/settings',
      '/invite',
      '/daily-checkIn',
      '/login',
      '/register',
      '/reset',
      '/auth/login',
      '/auth/register',
      '/auth/reset',
    };
    return topLevelRoutes.contains(currentPath);
  }

  @override
  Widget build(BuildContext context) {
    final tokens = PhantomTokens.of(context);
    final isWideScreen =
        MediaQuery.sizeOf(context).width >= tokens.breakpointWide;

    if (isWideScreen) {
      // 桌面宽屏模式：使用 Nano 浅灰极简侧边栏（所有页面均常驻左侧栏）
      return Scaffold(
        backgroundColor: Colors.transparent,
        body: Row(
          children: [
            DisabledWhen(
              disabled: disableNav,
              child: NanoSidebar(selectedIndex: selectedIndex),
            ),
            Expanded(child: child),
          ],
        ),
      );
    } else {
      // 移动/紧凑窄屏模式：仅顶层页面显示悬浮圆角药丸底栏，二级详情页面全屏显示；
      // extendBody 设为 true，外层脚手架背景设为透明，底栏悬浮于页面内容上方，两侧及背景完全通透
      return Scaffold(
        extendBody: true,
        backgroundColor: Colors.transparent,
        body: child,
        bottomNavigationBar: _showBottomNav
            ? DisabledWhen(
                disabled: disableNav,
                child: NanoBottomNav(selectedIndex: selectedIndex),
              )
            : null,
      );
    }
  }
}
