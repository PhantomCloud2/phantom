import 'dart:math';
import 'package:material_ui/material_ui.dart';

/// 当头像获取失败或 302 目标丢失时自动轮换的美团备用高清头像列表
const List<String> fallbackAvatarUrls = [
  'https://img.meituan.net/content/abbf467649110967325ce6e25af71644124509.jpg',
  'https://img.meituan.net/content/85e60cd6b0280e3236ab2f09e086a7f628505.jpg',
  'https://img.meituan.net/content/1f1efeec6c8b3b5fc5a840bd5a627ff257319.jpg',
  'https://img.meituan.net/content/5b76c85fd82bec991a7802b0905da55820890.jpg',
  'https://img.meituan.net/content/8120cc181b526df27fb56f2bf2eaa50221585.jpg',
  'https://img.meituan.net/content/1bf19420294512bcc59172348e506c6561812.jpg',
];

/// 会话内备用头像缓存：确保同一会话或标识下，不会因页面重绘或组件切换导致头像频繁闪烁变动
final Map<String, String> _randomFallbackCache = {};

/// 从 6 张美团备用头像中随机选取一张头像
/// 若传入了 [seed]，在当前会话中保持稳定映射，避免页面局部重绘或多处展示同一用户时频繁跳变闪烁
String getFallbackAvatarUrl([String? seed, Random? random]) {
  final rng = random ?? Random();
  final key = seed?.trim();
  if (key != null && key.isNotEmpty) {
    return _randomFallbackCache.putIfAbsent(
      key,
      () => fallbackAvatarUrls[rng.nextInt(fallbackAvatarUrls.length)],
    );
  }
  return fallbackAvatarUrls[rng.nextInt(fallbackAvatarUrls.length)];
}

@visibleForTesting
void clearFallbackAvatarCache() {
  _randomFallbackCache.clear();
}

class UserAvatar extends StatelessWidget {
  final String? avatarUrl;
  final double radius;
  final Widget? fallback;
  final Color? backgroundColor;
  final String? seed;

  const UserAvatar({
    super.key,
    this.avatarUrl,
    this.radius = 20,
    this.fallback,
    this.backgroundColor,
    this.seed,
  });

  Widget _buildNetworkImage({
    required BuildContext context,
    required String url,
    required double diameter,
    required int cacheSize,
    required Widget fallbackWidget,
    Widget Function(BuildContext, Object, StackTrace?)? onError,
  }) {
    return Image.network(
      url,
      width: diameter,
      height: diameter,
      cacheWidth: cacheSize,
      cacheHeight: cacheSize,
      fit: BoxFit.cover,
      gaplessPlayback: true,
      errorBuilder: onError ?? (context, error, stackTrace) => Center(child: fallbackWidget),
      frameBuilder: (context, child, frame, wasSynchronouslyLoaded) {
        if (wasSynchronouslyLoaded || frame != null) {
          return child;
        }
        return Center(child: fallbackWidget);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final effectiveUrl = avatarUrl?.trim();
    final hasUrl = effectiveUrl != null && effectiveUrl.isNotEmpty;
    final bg = backgroundColor ?? theme.colorScheme.primary.withValues(alpha: 0.1);
    final defaultFallback = fallback ??
        Icon(
          Icons.person_outline_rounded,
          size: radius * 1.1,
          color: theme.colorScheme.onSurfaceVariant,
        );

    final diameter = radius * 2;

    if (!hasUrl) {
      return CircleAvatar(
        radius: radius,
        backgroundColor: bg,
        child: defaultFallback,
      );
    }

    final pixelRatio = MediaQuery.maybeDevicePixelRatioOf(context) ?? 2.0;
    final cacheSize = (diameter * pixelRatio).round().clamp(32, 512);

    final seedStr = (seed != null && seed!.trim().isNotEmpty) ? seed!.trim() : effectiveUrl;
    final fallbackUrl = getFallbackAvatarUrl(seedStr);

    return CircleAvatar(
      radius: radius,
      backgroundColor: bg,
      child: ClipOval(
        child: _buildNetworkImage(
          context: context,
          url: effectiveUrl,
          diameter: diameter,
          cacheSize: cacheSize,
          fallbackWidget: defaultFallback,
          onError: (effectiveUrl != fallbackUrl)
              ? (context, error, stackTrace) {
                  return _buildNetworkImage(
                    context: context,
                    url: fallbackUrl,
                    diameter: diameter,
                    cacheSize: cacheSize,
                    fallbackWidget: defaultFallback,
                  );
                }
              : null,
        ),
      ),
    );
  }
}
