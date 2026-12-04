import 'package:material_ui/material_ui.dart';
import 'package:phantom/view/nano/theme/nano_theme.dart';

/// 轻量级交互聚焦与点击容器：
/// 同时支持触屏/鼠标点击与电视遥控器（D-Pad 焦点导航 + OK/Enter 确认键激活）。
/// 仅在系统处于传统键盘/遥控器焦点模式（[FocusHighlightMode.traditional]）时绘制焦点框，
/// 触屏与正常点击保持零额外重绘开销，不改变原有视觉效果。
class NanoFocusable extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final ValueChanged<bool>? onPressedChanged;
  final BorderRadius? focusBorderRadius;
  final BoxShape focusShape;
  final Color? focusRingColor;
  final FocusNode? focusNode;
  final bool autofocus;
  final bool showFocusRing;
  final HitTestBehavior behavior;
  final MouseCursor? cursor;

  const NanoFocusable({
    super.key,
    required this.child,
    this.onTap,
    this.onPressedChanged,
    this.focusBorderRadius,
    this.focusShape = BoxShape.rectangle,
    this.focusRingColor,
    this.focusNode,
    this.autofocus = false,
    this.showFocusRing = true,
    this.behavior = HitTestBehavior.opaque,
    this.cursor,
  });

  @override
  State<NanoFocusable> createState() => _NanoFocusableState();
}

class _NanoFocusableState extends State<NanoFocusable> {
  bool _showFocusHighlight = false;
  late final Map<Type, Action<Intent>> _actions;

  @override
  void initState() {
    super.initState();
    _actions = <Type, Action<Intent>>{
      ActivateIntent: CallbackAction<ActivateIntent>(
        onInvoke: (_) {
          widget.onTap?.call();
          return null;
        },
      ),
      ButtonActivateIntent: CallbackAction<ButtonActivateIntent>(
        onInvoke: (_) {
          widget.onTap?.call();
          return null;
        },
      ),
    };
  }

  void _handleShowFocusHighlight(bool value) {
    if (_showFocusHighlight != value) {
      setState(() => _showFocusHighlight = value);
    }
  }

  void _notifyPressed(bool pressed) {
    widget.onPressedChanged?.call(pressed);
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onTap != null;
    final trackPress = enabled && widget.onPressedChanged != null;
    final effectiveCursor = widget.cursor ??
        (enabled ? SystemMouseCursors.click : SystemMouseCursors.basic);
    final showRing = enabled && widget.showFocusRing && _showFocusHighlight;

    final Decoration foregroundDecoration;
    if (showRing) {
      final ringColor =
          widget.focusRingColor ?? NanoPalette.of(context).brandPrimary;
      foregroundDecoration = BoxDecoration(
        shape: widget.focusShape,
        borderRadius: widget.focusShape == BoxShape.circle
            ? null
            : (widget.focusBorderRadius ?? BorderRadius.circular(14)),
        border: Border.all(color: ringColor, width: 2.2),
      );
    } else {
      foregroundDecoration = const BoxDecoration();
    }

    return FocusableActionDetector(
      enabled: enabled,
      focusNode: widget.focusNode,
      autofocus: widget.autofocus,
      mouseCursor: effectiveCursor,
      actions: _actions,
      onShowFocusHighlight: _handleShowFocusHighlight,
      child: GestureDetector(
        behavior: widget.behavior,
        onTapDown: trackPress ? (_) => _notifyPressed(true) : null,
        onTapUp: trackPress ? (_) => _notifyPressed(false) : null,
        onTapCancel: trackPress ? () => _notifyPressed(false) : null,
        onTap: widget.onTap,
        child: DecoratedBox(
          position: DecorationPosition.foreground,
          decoration: foregroundDecoration,
          child: widget.child,
        ),
      ),
    );
  }
}

/// 轻量级交互点击微缩放组件（按压时平滑缩小，抬起或取消时回弹），
/// 底层基于 [NanoFocusable] 原生支持遥控器 D-Pad 聚焦与确认键触发。
class NanoScaleTap extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final double scale;
  final Duration duration;
  final Curve curve;
  final MouseCursor? cursor;
  final BorderRadius? focusBorderRadius;
  final BoxShape focusShape;
  final FocusNode? focusNode;
  final bool autofocus;

  const NanoScaleTap({
    super.key,
    required this.child,
    this.onTap,
    this.scale = 0.96,
    this.duration = const Duration(milliseconds: 150),
    this.curve = Curves.easeOut,
    this.cursor,
    this.focusBorderRadius,
    this.focusShape = BoxShape.rectangle,
    this.focusNode,
    this.autofocus = false,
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
    return NanoFocusable(
      onTap: widget.onTap,
      onPressedChanged: _setDown,
      cursor: widget.cursor,
      focusBorderRadius: widget.focusBorderRadius,
      focusShape: widget.focusShape,
      focusNode: widget.focusNode,
      autofocus: widget.autofocus,
      child: AnimatedScale(
        scale: _isDown ? widget.scale : 1.0,
        duration: widget.duration,
        curve: widget.curve,
        child: widget.child,
      ),
    );
  }
}
