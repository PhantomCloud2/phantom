import 'package:material_ui/material_ui.dart';
import 'package:phantom/gen/translations.g.dart';
import 'package:phantom/view/nano/pages/my/settings/nano_settings_tiles.dart';
import 'package:phantom/view/nano/theme/nano_theme.dart';
import 'package:phantom/view/nano/widgets/nano_scale_tap.dart';

/// Nano 首页顶栏居中的软件更新提示胶囊
///
/// 采用与顶栏左右圆钮一致的白紫微渐变及淡紫边框体系，高度 34px，
/// 内部使用脉冲圆点 + 截断文案 + 版本标签，避免在窄屏下挤压左右操作按钮。
class NanoUpdatePill extends StatelessWidget {
  final String? version;
  final VoidCallback onTap;

  const NanoUpdatePill({
    super.key,
    this.version,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final trimmedVersion = version?.trim() ?? '';
    final hasVersion = trimmedVersion.isNotEmpty;
    final p = NanoPalette.of(context);
    final isDark = p.isDark;

    return Semantics(
      button: true,
      label: t.settings.support.update.dialogTitle,
      child: Tooltip(
        message: t.settings.support.update.dialogTitle,
        child: NanoScaleTap(
          onTap: onTap,
          focusBorderRadius: BorderRadius.circular(999),
          child: Container(
            height: 34,
            padding: EdgeInsets.fromLTRB(10, 0, hasVersion ? 6 : 8, 0),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(999),
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: isDark
                    ? const [Color(0xFF282046), Color(0xFF1E1736)]
                    : const [Colors.white, Color(0xFFF6F2FF)],
              ),
              border: Border.all(
                color: isDark
                    ? const Color(0xFF3E3368)
                    : const Color(0xD9DAD2F5),
                width: 1,
              ),
              boxShadow: [
                BoxShadow(
                  color: isDark
                      ? const Color(0x40000000)
                      : const Color(0x145239A0),
                  blurRadius: 10,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const NanoPulsingDot(),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    t.settings.support.update.newVersion,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: p.textPrimary,
                      height: 1.1,
                    ),
                  ),
                ),
                if (hasVersion) ...[
                  const SizedBox(width: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: isDark
                          ? const Color(0xFF352B5C)
                          : const Color(0x177C5CF2),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      trimmedVersion.startsWith('v')
                          ? trimmedVersion
                          : 'v$trimmedVersion',
                      maxLines: 1,
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        color: p.brandPrimary,
                        height: 1.1,
                      ),
                    ),
                  ),
                ],
                const SizedBox(width: 2),
                Icon(
                  Icons.chevron_right_rounded,
                  size: 16,
                  color: p.brandPrimary,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
