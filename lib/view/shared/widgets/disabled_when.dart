import 'package:material_ui/material_ui.dart';

/// 离线模式下将子组件置灰且禁止交互；[disabled] 为 false 时原样返回，不影响正常使用。
class DisabledWhen extends StatelessWidget {
  const DisabledWhen({super.key, required this.disabled, required this.child});

  final bool disabled;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (!disabled) return child;
    return IgnorePointer(child: Opacity(opacity: 0.38, child: child));
  }
}
