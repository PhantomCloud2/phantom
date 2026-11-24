import 'package:material_ui/material_ui.dart';

/// 轻量级交互点击微缩放组件（按压时平滑缩小，抬起或取消时回弹）。
class NanoScaleTap extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final double scale;
  final Duration duration;
  final Curve curve;
  final MouseCursor? cursor;

  const NanoScaleTap({
    super.key,
    required this.child,
    this.onTap,
    this.scale = 0.96,
    this.duration = const Duration(milliseconds: 150),
    this.curve = Curves.easeOut,
    this.cursor,
  });

  @override
  State<NanoScaleTap> createState() => _NanoScaleTapState();
}

class _NanoScaleTapState extends State<NanoScaleTap> {
  bool _isDown = false;

  void _setDown(bool value) {
    if (_isDown != value) {
      setState(() => _isDown = value);
    }
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onTap != null;
    final effectiveCursor =
        widget.cursor ?? (enabled ? SystemMouseCursors.click : SystemMouseCursors.basic);

    return MouseRegion(
      cursor: effectiveCursor,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: enabled ? (_) => _setDown(true) : null,
        onTapUp: enabled ? (_) => _setDown(false) : null,
        onTapCancel: enabled ? () => _setDown(false) : null,
        onTap: widget.onTap,
        child: AnimatedScale(
          scale: _isDown ? widget.scale : 1.0,
          duration: widget.duration,
          curve: widget.curve,
          child: widget.child,
        ),
      ),
    );
  }
}
