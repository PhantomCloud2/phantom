import 'package:flutter/material.dart';
import 'package:window_manager/window_manager.dart';
import 'dart:io';

class CustomTitleBar extends StatefulWidget {
  final String title;
  final Color? backgroundColor;
  final Color? foregroundColor;
  final List<Widget>? actions;
  final Widget? leading;
  final bool centerTitle;
  final double height;

  const CustomTitleBar({
    super.key,
    required this.title,
    this.backgroundColor,
    this.foregroundColor,
    this.actions,
    this.leading,
    this.centerTitle = false,
    this.height = 40.0,
  });

  @override
  State<CustomTitleBar> createState() => _CustomTitleBarState();
}

class _CustomTitleBarState extends State<CustomTitleBar> with WindowListener {
  bool _isMaximized = false;

  @override
  void initState() {
    super.initState();
    if (Platform.isWindows || Platform.isMacOS || Platform.isLinux) {
      windowManager.addListener(this);
      _checkMaximized();
    }
  }

  @override
  void dispose() {
    if (Platform.isWindows || Platform.isMacOS || Platform.isLinux) {
      windowManager.removeListener(this);
    }
    super.dispose();
  }

  Future<void> _checkMaximized() async {
    final isMax = await windowManager.isMaximized();
    if (mounted) {
      setState(() {
        _isMaximized = isMax;
      });
    }
  }

  @override
  void onWindowMaximize() {
    setState(() {
      _isMaximized = true;
    });
  }

  @override
  void onWindowUnmaximize() {
    setState(() {
      _isMaximized = false;
    });
  }

  void maximizeOrRestore() async {
    final isMax = await windowManager.isMaximized();
    if (isMax) {
      await windowManager.unmaximize();
    } else {
      await windowManager.maximize();
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    // 如果不是桌面平台，返回普通的AppBar
    if (!Platform.isWindows && !Platform.isMacOS && !Platform.isLinux) {
      return AppBar(
        title: Text(widget.title),
        backgroundColor: widget.backgroundColor ?? colorScheme.surface,
        foregroundColor: widget.foregroundColor ?? colorScheme.onSurface,
        actions: widget.actions,
        leading: widget.leading,
        centerTitle: widget.centerTitle,
        elevation: 0,
      );
    }

    return Container(
      height: widget.height,
      decoration: BoxDecoration(
        color: widget.backgroundColor ?? colorScheme.surface,
        boxShadow: [
          BoxShadow(
            color: colorScheme.shadow.withValues(alpha: 0.1),
            offset: const Offset(0, 1),
            blurRadius: 3,
          ),
        ],
      ),
      child: DragToMoveArea(
        child: Row(
          children: [
            // Leading widget
            if (widget.leading != null)
              Padding(
                padding: const EdgeInsets.only(left: 16.0),
                child: widget.leading!,
              )
            else if (Platform.isMacOS)
              // macOS 左侧为系统原生的关闭/最小化/最大化红绿灯按钮，预留占位空间
              const SizedBox(width: 78.0),

            Expanded(
              child: Container(
                alignment: widget.centerTitle
                    ? Alignment.center
                    : Alignment.centerLeft,
                padding: EdgeInsets.only(
                  left: widget.centerTitle
                      ? 0
                      : (widget.leading == null && !Platform.isMacOS ? 16.0 : 8.0),
                ),
                child: Text(
                  widget.title,
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: widget.foregroundColor ?? colorScheme.onSurface,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ),

            // Actions
            if (widget.actions != null) ...widget.actions!,

            // 窗口控制按钮（Windows 和 Linux 显示；macOS 使用系统左侧红绿灯按钮）
            if (!Platform.isMacOS) _buildWindowControls(context),
          ],
        ),
      ),
    );
  }

  Widget _buildWindowControls(BuildContext context) {
    return Row(
      children: [
        // 最小化按钮
        MaterialWindowButton(
          icon: Icons.remove,
          onPressed: () => windowManager.minimize(),
        ),

        // 最大化/还原按钮
        MaterialWindowButton(
          icon: _isMaximized ? Icons.crop_din : Icons.crop_square,
          onPressed: maximizeOrRestore,
        ),

        // 关闭按钮
        MaterialWindowButton(
          icon: Icons.close,
          hoverColor: Colors.red.shade400,
          pressedColor: Colors.red.shade600,
          onPressed: () => windowManager.close(),
        ),
      ],
    );
  }
}

// 自定义Material Design风格的窗口按钮
class MaterialWindowButton extends StatefulWidget {
  final IconData icon;
  final VoidCallback onPressed;
  final Color? hoverColor;
  final Color? pressedColor;
  final Color? iconColor;
  final double size;

  const MaterialWindowButton({
    super.key,
    required this.icon,
    required this.onPressed,
    this.hoverColor,
    this.pressedColor,
    this.iconColor,
    this.size = 46.0,
  });

  @override
  State<MaterialWindowButton> createState() => _MaterialWindowButtonState();
}

class _MaterialWindowButtonState extends State<MaterialWindowButton> {
  bool _isHovered = false;
  bool _isPressed = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return MouseRegion(
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      child: GestureDetector(
        onTapDown: (_) => setState(() => _isPressed = true),
        onTapUp: (_) => setState(() => _isPressed = false),
        onTapCancel: () => setState(() => _isPressed = false),
        onTap: widget.onPressed,
        child: Container(
          width: widget.size,
          height: widget.size,
          decoration: BoxDecoration(
            color: _isPressed
                ? (widget.pressedColor ??
                    colorScheme.onSurface.withValues(alpha: 0.2))
                : _isHovered
                    ? (widget.hoverColor ??
                        colorScheme.onSurface.withValues(alpha: 0.1))
                    : Colors.transparent,
            borderRadius: BorderRadius.circular(4),
          ),
          child: Icon(
            widget.icon,
            size: 16,
            color: widget.iconColor ?? colorScheme.onSurface.withValues(alpha: 0.7),
          ),
        ),
      ),
    );
  }
}
