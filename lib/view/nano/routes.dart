import 'package:material_ui/material_ui.dart';

/// Nano 专属路由映射表。
/// 与 Phantom 物理隔离，完全自闭合，便于后续随时独立扩展 Nano 专属页面与子模块。
final nanoPaths = <int, String>{
  0: '/store',
  1: '/home',
  2: '/account',
  3: '/login',
  4: '/register',
  5: '/reset',
  8: '/settings',
  9: '/invite',
  10: '/daily-checkIn',
  11: '/more',
};

/// Nano 导航菜单项模型（强类型化防御，编译期约束 label 必须为 String）
class NanoNavItem {
  final int index;
  final IconData icon;
  final IconData activeIcon;
  final String label;

  const NanoNavItem({
    required this.index,
    required this.icon,
    required this.activeIcon,
    required this.label,
  });
}
