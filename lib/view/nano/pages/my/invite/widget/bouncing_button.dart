import 'package:material_ui/material_ui.dart';
import 'package:phantom/view/nano/widgets/nano_scale_tap.dart';

/// 具有轻量微缩放交互反馈的按钮，完美对齐 .btn:active{transform:scale(.97)}
class BouncingButton extends StatelessWidget {
  final Widget child;
  final VoidCallback? onTap;

  const BouncingButton({super.key, required this.child, this.onTap});

  @override
  Widget build(BuildContext context) {
    return NanoScaleTap(
      onTap: onTap,
      scale: 0.97,
      duration: const Duration(milliseconds: 100),
      curve: Curves.easeInOut,
      child: child,
    );
  }
}
