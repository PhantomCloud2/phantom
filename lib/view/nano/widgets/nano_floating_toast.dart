import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:phantom/view/nano/theme/nano_theme.dart';

/// 页面内悬浮胶囊 Toast 控制器（基于 ValueNotifier 局部刷新，不触发父页重建）。
class NanoFloatingToastController {
  final ValueNotifier<({bool visible, String message})> notifier =
      ValueNotifier((visible: false, message: ''));
  Timer? _dismissTimer;

  void show(
    String message, {
    Duration duration = const Duration(milliseconds: 1600),
  }) {
    _dismissTimer?.cancel();
    notifier.value = (visible: true, message: message);
    _dismissTimer = Timer(duration, () {
      notifier.value = (visible: false, message: notifier.value.message);
    });
  }

  void clearIfHidden(String expectedMessage) {
    final current = notifier.value;
    if (!current.visible && current.message == expectedMessage) {
      notifier.value = (visible: false, message: '');
    }
  }

  void dispose() {
    _dismissTimer?.cancel();
    notifier.dispose();
  }
}

/// 页面内底部悬浮胶囊 Toast 组件（配合 `Stack` 使用，可被局部 Widget 测试直接命中文本）。
class NanoFloatingToast extends StatelessWidget {
  final NanoFloatingToastController controller;
  final double bottomPadding;
  final double horizontalMargin;
  final Color? backgroundColor;
  final Color textColor;
  final EdgeInsetsGeometry padding;
  final double fontSize;
  final FontWeight fontWeight;
  final Duration animationDuration;
  final List<BoxShadow> boxShadow;

  const NanoFloatingToast({
    super.key,
    required this.controller,
    this.bottomPadding = 24.0,
    this.horizontalMargin = 16.0,
    this.backgroundColor,
    this.textColor = Colors.white,
    this.padding = const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
    this.fontSize = 14.0,
    this.fontWeight = FontWeight.w500,
    this.animationDuration = const Duration(milliseconds: 250),
    this.boxShadow = const [
      BoxShadow(
        color: Color(0x33000000),
        blurRadius: 14,
        offset: Offset(0, 4),
      ),
    ],
  });

  @override
  Widget build(BuildContext context) {
    final safeBottom = MediaQuery.paddingOf(context).bottom;

    return Positioned(
      left: horizontalMargin,
      right: horizontalMargin,
      bottom: safeBottom + bottomPadding,
      child: ValueListenableBuilder<({bool visible, String message})>(
        valueListenable: controller.notifier,
        builder: (context, state, _) {
          if (state.message.isEmpty && !state.visible) {
            return const SizedBox.shrink();
          }
          final p = NanoPalette.of(context);
          final resolvedBg = backgroundColor ??
              (p.isDark ? p.surfaceElevated : const Color(0xFF1F1640));
          return IgnorePointer(
            ignoring: true,
            child: Center(
              child: AnimatedOpacity(
                opacity: state.visible ? 1.0 : 0.0,
                duration: animationDuration,
                onEnd: () => controller.clearIfHidden(state.message),
                child: AnimatedSlide(
                  offset: state.visible ? Offset.zero : const Offset(0, 0.4),
                  duration: animationDuration,
                  curve: Curves.easeOutCubic,
                  child: Container(
                    constraints: const BoxConstraints(maxWidth: 440),
                    padding: padding,
                    decoration: BoxDecoration(
                      color: resolvedBg,
                      borderRadius: BorderRadius.circular(999),
                      border: p.isDark && backgroundColor == null
                          ? Border.all(color: p.border, width: 1)
                          : null,
                      boxShadow: boxShadow,
                    ),
                    child: Text(
                      state.message,
                      style: TextStyle(
                        color: textColor,
                        fontSize: fontSize,
                        fontWeight: fontWeight,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
