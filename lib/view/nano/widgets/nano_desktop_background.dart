import 'package:material_ui/material_ui.dart';

/// 告知子树当前是否处于「桌面端浅色随机窗口背景」激活态。
///
/// 仅在桌面端、浅色模式且随机背景开关开启时为 `true`，
/// 以便全屏外壳与各页面将底色调整为半透明/透明，透出底层随机背景。
class NanoDesktopBackgroundScope extends InheritedWidget {
  final bool isActive;

  const NanoDesktopBackgroundScope({
    super.key,
    required this.isActive,
    required super.child,
  });

  static bool isActiveOf(BuildContext context) {
    return context
            .dependOnInheritedWidgetOfExactType<NanoDesktopBackgroundScope>()
            ?.isActive ??
        false;
  }

  @override
  bool updateShouldNotify(NanoDesktopBackgroundScope oldWidget) =>
      isActive != oldWidget.isActive;
}

/// 桌面端整个窗口底层的高透明度随机背景图层。
///
/// 保持较高透明度（低不透明度）且静默回退加载失败，确保不遮挡或干扰主体功能显示。
class NanoDesktopWindowBackground extends StatelessWidget {
  static const double imageOpacity = 0.24;

  final ImageProvider imageProvider;
  final VoidCallback? onImageError;

  const NanoDesktopWindowBackground({
    super.key,
    required this.imageProvider,
    this.onImageError,
  });

  @override
  Widget build(BuildContext context) {
    return Image(
      image: imageProvider,
      fit: BoxFit.cover,
      alignment: Alignment.center,
      gaplessPlayback: true,
      opacity: const AlwaysStoppedAnimation<double>(imageOpacity),
      errorBuilder: (context, error, stackTrace) {
        if (onImageError != null) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            onImageError?.call();
          });
        }
        return const SizedBox.shrink();
      },
      frameBuilder: (context, child, frame, wasSynchronouslyLoaded) {
        if (!wasSynchronouslyLoaded && frame == null) {
          return const SizedBox.shrink();
        }
        return child;
      },
    );
  }
}

/// 将不透明页面渐变按比例转为半透明，以便桌面端窗口随机背景自然透出。
LinearGradient nanoTranslucentGradient(
  LinearGradient gradient, {
  double alphaScale = 0.35,
}) {
  return LinearGradient(
    begin: gradient.begin,
    end: gradient.end,
    stops: gradient.stops,
    tileMode: gradient.tileMode,
    transform: gradient.transform,
    colors: [
      for (final color in gradient.colors)
        color.withValues(alpha: color.a * alphaScale),
    ],
  );
}

/// 当桌面端随机背景激活时自动将页面背景渐变转为半透明。
LinearGradient nanoPageGradient(
  BuildContext context,
  LinearGradient gradient, {
  double alphaScale = 0.35,
}) {
  return NanoDesktopBackgroundScope.isActiveOf(context)
      ? nanoTranslucentGradient(gradient, alphaScale: alphaScale)
      : gradient;
}
