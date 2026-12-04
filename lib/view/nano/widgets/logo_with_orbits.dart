import 'package:material_ui/material_ui.dart';
import 'package:phantom/config/brand_ui_config.dart';
import 'package:phantom/view/nano/theme/nano_theme.dart';

/// 方案 A：带星轨光晕与 Nano 专属 3D 拟态圆角徽章的 Logo 组件
///
/// 视觉规范：
/// - 双层同心淡紫宇宙轨道环（0x0E6B45E8 / 0x186B45E8）
/// - 环绕微型行星微粒子点（0x406B45E8 / 0x596B45E8 / 0x336B45E8）
/// - 白紫双色漫反射高光球体底座（渐变 [Colors.white, Color(0xFFF3F2FF)]）
/// - 核心嵌置 Nano 官方原生图标（连续超圆角 Squircle 徽章 + 柔光投影）
class LogoWithOrbits extends StatelessWidget {
  final double size;
  final String? imagePath;

  const LogoWithOrbits({
    super.key,
    this.size = 160,
    this.imagePath,
  });

  @override
  Widget build(BuildContext context) {
    final double scale = size / 240.0;
    final path = imagePath ?? BrandUiConfig.nano.appLogo;
    final isDark = NanoPalette.of(context).isDark;

    return SizedBox(
      height: size,
      width: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          // ── 外层星轨环 ──
          SizedBox(
            width: 230 * scale,
            height: 230 * scale,
            child: DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.fromBorderSide(
                  BorderSide(
                    color: isDark
                        ? const Color(0x24A78BFF)
                        : const Color(0x0E6B45E8),
                    width: 1,
                  ),
                ),
              ),
            ),
          ),
          // ── 内层星轨环 ──
          SizedBox(
            width: 190 * scale,
            height: 190 * scale,
            child: DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.fromBorderSide(
                  BorderSide(
                    color: isDark
                        ? const Color(0x36A78BFF)
                        : const Color(0x186B45E8),
                    width: 1,
                  ),
                ),
              ),
            ),
          ),
          // ── 环绕微型行星点 ──
          Positioned(
            top: 40 * scale,
            left: 30 * scale,
            child: SizedBox(
              width: 8 * scale,
              height: 8 * scale,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: isDark
                      ? const Color(0x70A78BFF)
                      : const Color(0x406B45E8),
                ),
              ),
            ),
          ),
          Positioned(
            bottom: 50 * scale,
            right: 20 * scale,
            child: SizedBox(
              width: 6 * scale,
              height: 6 * scale,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: isDark
                      ? const Color(0x8CA78BFF)
                      : const Color(0x596B45E8),
                ),
              ),
            ),
          ),
          Positioned(
            top: 80 * scale,
            right: 40 * scale,
            child: SizedBox(
              width: 4 * scale,
              height: 4 * scale,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: isDark
                      ? const Color(0x59A78BFF)
                      : const Color(0x336B45E8),
                ),
              ),
            ),
          ),
          // ── 高光球体底座与 Nano 专属圆角徽章 ──
          _GlossySquircleSphere(
            size: 144 * scale,
            imagePath: path,
            scale: scale,
            isDark: isDark,
          ),
        ],
      ),
    );
  }
}

class _GlossySquircleSphere extends StatelessWidget {
  final double size;
  final String imagePath;
  final double scale;
  final bool isDark;

  const _GlossySquircleSphere({
    required this.size,
    required this.imagePath,
    required this.scale,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    final badgeSize = size * 0.58;
    final badgeRadius = BorderRadius.circular(size * 0.16);

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: isDark ? const Color(0xFF221C3A) : Colors.white,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isDark
              ? const [
                  Color(0xFF2B224B),
                  Color(0xFF1A1432),
                ]
              : const [
                  Colors.white,
                  Color(0xFFF3F2FF),
                ],
        ),
        border: isDark
            ? Border.all(color: const Color(0xFF3A3063), width: 1.2)
            : null,
        boxShadow: isDark
            ? [
                BoxShadow(
                  color: const Color(0x4005030D),
                  blurRadius: 24 * scale,
                  offset: Offset(0, 10 * scale),
                ),
                BoxShadow(
                  color: const Color(0x28A78BFF),
                  blurRadius: 14 * scale,
                  offset: Offset(0, -2 * scale),
                ),
              ]
            : [
                BoxShadow(
                  color: const Color(0x1F6B45E8),
                  blurRadius: 24 * scale,
                  offset: Offset(0, 10 * scale),
                ),
                BoxShadow(
                  color: const Color(0xCCFFFFFF),
                  blurRadius: 10 * scale,
                  offset: Offset(-4 * scale, -4 * scale),
                ),
              ],
      ),
      child: Center(
        child: Container(
          width: badgeSize,
          height: badgeSize,
          decoration: BoxDecoration(
            borderRadius: badgeRadius,
            boxShadow: [
              BoxShadow(
                color: const Color(0x1A6F32E8),
                blurRadius: 10 * scale,
                offset: Offset(0, 4 * scale),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: badgeRadius,
            child: Image.asset(
              imagePath,
              width: badgeSize,
              height: badgeSize,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => ColoredBox(
                color: isDark ? const Color(0xFF2A2246) : Colors.white,
                child: Center(
                  child: Icon(
                    Icons.shield_outlined,
                    color: isDark
                        ? NanoColors.accentPurple
                        : const Color(0xFF6F32E8),
                    size: size * 0.3,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
