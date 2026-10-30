import 'package:phantom/view/phantom/routes.dart' as phantom_routes;

/// Nano 专属路由映射表。
/// 当前阶段对齐 Phantom 路由映射表，后续独立设计时可直接扩展或重定义。
final nanoPaths = Map<int, String>.from(phantom_routes.paths);
