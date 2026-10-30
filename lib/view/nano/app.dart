import 'package:flutter/widgets.dart';
import 'package:phantom/view/phantom/app.dart';

/// Nano 品牌的独立应用根组件。
///
/// 当前阶段 Nano 与 Phantom 共享同一套页面实现，因此在此直接组装 [PhantomApp]。
/// 待 Nano 专属设计图交付后，在此直接替换为 Nano 专属的路由、主题与页面，
/// 零侵入、不改动业务中台与 Phantom 视图套系。
class NanoApp extends StatelessWidget {
  const NanoApp({super.key});

  @override
  Widget build(BuildContext context) => const PhantomApp();
}
