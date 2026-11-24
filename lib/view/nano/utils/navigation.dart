import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:phantom/core/theme/tokens.dart';

/// Nano 专属认证路由导航助手：自适应宽屏侧边栏布局与窄屏全屏模式
void nanoNavigateToAuth(
  BuildContext context,
  String targetRoute, {
  bool replace = false,
}) {
  final isWide =
      MediaQuery.sizeOf(context).width >= PhantomTokens.of(context).breakpointWide;
  if (isWide) {
    if (replace) {
      context.replace(targetRoute);
    } else {
      context.go(targetRoute);
    }
  } else {
    context.push('/auth$targetRoute');
  }
}

/// 在自适应 Flex 布局中包裹认证操作按钮：宽屏 Expanded 并排，窄屏满宽垂直排列
Widget nanoWrapAuthButton({
  required bool isWideScreen,
  required Widget child,
}) {
  return isWideScreen
      ? Expanded(child: child)
      : SizedBox(width: double.infinity, child: child);
}

