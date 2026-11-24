import 'package:material_ui/material_ui.dart';
import 'package:phantom/core/theme/tokens.dart';
import 'package:phantom/utils/index.dart';

Color getDelayColorForLevel(DelayLevel level) {
  return switch (level) {
    DelayLevel.good => Colors.green,
    DelayLevel.medium => Colors.orange,
    DelayLevel.slow || DelayLevel.timeout => Colors.red,
  };
}

Color getDelayColor(int delay) => getDelayColorForLevel(getDelayLevel(delay));

/// 计算认证卡片自适应宽度（根据屏幕断点自动适配，范围 300~500）
double authCardWidth(BuildContext context, BoxConstraints constraints) {
  final tokens = PhantomTokens.of(context);
  final isWideScreen = constraints.maxWidth >= tokens.breakpointWide;
  final width = isWideScreen
      ? constraints.maxWidth * 0.5
      : constraints.maxWidth * 0.9;
  return width.clamp(300.0, 500.0);
}
