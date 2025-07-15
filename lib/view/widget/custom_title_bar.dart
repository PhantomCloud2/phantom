import 'package:flutter/material.dart';
import 'package:bitsdojo_window/bitsdojo_window.dart';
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
    this.height = 50.0,
  });

  @override
  State<CustomTitleBar> createState() => _CustomTitleBarState();
}

class _CustomTitleBarState extends State<CustomTitleBar> {
  bool _isMaximized = false;

  @override
  void initState() {
    super.initState();
    _updateMaximizedState();
  }

  void _updateMaximizedState() {
    if (Platform.isWindows || Platform.isMacOS || Platform.isLinux) {
      // 使用异步更新来确保窗口状态已经改变
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          setState(() {
            _isMaximized = appWindow.isMaximized;
          });
        }
      });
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
            color: colorScheme.shadow.withOpacity(0.1),
            offset: const Offset(0, 1),
            blurRadius: 3,
          ),
        ],
      ),
      child: WindowTitleBarBox(
        child: MoveWindow(
          child: Row(
            children: [
              // Leading widget
              if (widget.leading != null)
                Padding(
                  padding: const EdgeInsets.only(left: 16.0),
                  child: widget.leading!,
                ),

              // 可拖拽区域
              Expanded(
                child: Container(
                  alignment: widget.centerTitle
                      ? Alignment.center
                      : Alignment.centerLeft,
                  padding: EdgeInsets.only(
                    left: widget.centerTitle
                        ? 0
                        : (widget.leading == null ? 16.0 : 8.0),
                  ),
                  child: Text(
                    widget.title,
                    style: theme.textTheme.titleLarge?.copyWith(
                      color: widget.foregroundColor ?? colorScheme.onSurface,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ),

              // Actions
              if (widget.actions != null) ...widget.actions!,

              // 窗口控制按钮
              _buildWindowControls(context),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildWindowControls(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Row(
      children: [
        // 最小化按钮
        WindowTitleBarBox(
          child: MinimizeWindowButton(
            colors: WindowButtonColors(
              iconNormal: colorScheme.onSurface.withOpacity(0.7),
              iconMouseOver: colorScheme.onSurface,
              iconMouseDown: colorScheme.onSurface,
              mouseOver: colorScheme.onSurface.withOpacity(0.1),
              mouseDown: colorScheme.onSurface.withOpacity(0.2),
            ),
          ),
        ),

        // 最大化/还原按钮
        _buildMaximizeButton(context),

        // 关闭按钮
        WindowTitleBarBox(
          child: CloseWindowButton(
            colors: WindowButtonColors(
              iconNormal: colorScheme.onSurface.withOpacity(0.7),
              iconMouseOver: Colors.white,
              iconMouseDown: Colors.white,
              mouseOver: Colors.red.shade400,
              mouseDown: Colors.red.shade600,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildMaximizeButton(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return WindowTitleBarBox(
      child: _isMaximized
          ? RestoreWindowButton(
              onPressed: () {
                appWindow.restore();
                _updateMaximizedState();
              },
              colors: WindowButtonColors(
                iconNormal: colorScheme.onSurface.withOpacity(0.7),
                iconMouseOver: colorScheme.onSurface,
                iconMouseDown: colorScheme.onSurface,
                mouseOver: colorScheme.onSurface.withOpacity(0.1),
                mouseDown: colorScheme.onSurface.withOpacity(0.2),
              ),
            )
          : MaximizeWindowButton(
              onPressed: () {
                appWindow.maximize();
                _updateMaximizedState();
              },
              colors: WindowButtonColors(
                iconNormal: colorScheme.onSurface.withOpacity(0.7),
                iconMouseOver: colorScheme.onSurface,
                iconMouseDown: colorScheme.onSurface,
                mouseOver: colorScheme.onSurface.withOpacity(0.1),
                mouseDown: colorScheme.onSurface.withOpacity(0.2),
              ),
            ),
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
                    colorScheme.onSurface.withOpacity(0.2))
                : _isHovered
                    ? (widget.hoverColor ??
                        colorScheme.onSurface.withOpacity(0.1))
                    : Colors.transparent,
            borderRadius: BorderRadius.circular(4),
          ),
          child: Icon(
            widget.icon,
            size: 16,
            color: widget.iconColor ?? colorScheme.onSurface.withOpacity(0.7),
          ),
        ),
      ),
    );
  }
}
