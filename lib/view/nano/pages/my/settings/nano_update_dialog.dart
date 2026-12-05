import 'package:material_ui/material_ui.dart';
import 'package:phantom/gen/translations.g.dart';
import 'package:phantom/view/nano/pages/my/settings/settings_dialogs.dart';
import 'package:phantom/view/nano/theme/nano_theme.dart';
import 'package:url_launcher/url_launcher.dart';

/// Nano 专属高阶版本更新弹窗（纯净紧凑排版，无中间更新内容，与 HTML .dlg 严格对齐）
class NanoUpdateDialog extends StatelessWidget {
  final String currentVersion;
  final String newVersion;
  final String downloadUrl;
  final Uri? targetUri;
  final bool forceUpdate;

  const NanoUpdateDialog({
    super.key,
    required this.currentVersion,
    required this.newVersion,
    required this.downloadUrl,
    this.targetUri,
    this.forceUpdate = false,
  });

  static Future<void> show(
    BuildContext context, {
    required String currentVersion,
    required String newVersion,
    required String downloadUrl,
    Uri? targetUri,
    bool forceUpdate = false,
  }) {
    return showDialog<void>(
      context: context,
      useRootNavigator: false,
      barrierDismissible: !forceUpdate,
      barrierColor: const Color(0x57140A32),
      builder: (dialogCtx) => PopScope(
        canPop: !forceUpdate,
        child: NanoUpdateDialog(
          currentVersion: currentVersion,
          newVersion: newVersion,
          downloadUrl: downloadUrl,
          targetUri: targetUri,
          forceUpdate: forceUpdate,
        ),
      ),
    );
  }

  static String _formatVersionLabel(String version) {
    final trimmed = version.trim();
    if (trimmed.isEmpty) return '';
    return (trimmed.startsWith('v') || trimmed.startsWith('V'))
        ? trimmed
        : 'v$trimmed';
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final bg = isDark ? const Color(0xFF1C1730) : Colors.white;
    final titleColor = isDark ? const Color(0xFFF4F1FF) : const Color(0xFF241C4A);
    final subtitleColor = isDark ? const Color(0xFF9D98BC) : const Color(0xFF8F8AB0);
    final chipBg = isDark
        ? const Color(0x1F8B5CF6)
        : const Color(0xFF7C5CF2).withValues(alpha: 0.08);
    final chipBorder = isDark
        ? const Color(0x338B5CF6)
        : const Color(0xFF7C5CF2).withValues(alpha: 0.14);

    final resolvedUri =
        targetUri ?? (downloadUrl.isNotEmpty ? Uri.tryParse(downloadUrl) : null);
    final currentLabel = _formatVersionLabel(currentVersion);
    final newLabel = _formatVersionLabel(newVersion);
    final hasVersionPill = currentLabel.isNotEmpty || newLabel.isNotEmpty;
    final canLaunch = !forceUpdate || resolvedUri != null;

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 28),
      child: Container(
        constraints: const BoxConstraints(maxWidth: 340),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(32),
          border: Border.all(
            color: isDark
                ? const Color(0x2EFFFFFF)
                : Colors.white.withValues(alpha: 0.95),
            width: 1.2,
          ),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF2D2364).withValues(alpha: isDark ? 0.4 : 0.18),
              blurRadius: 36,
              offset: const Offset(0, 12),
            ),
          ],
        ),
        padding: const EdgeInsets.fromLTRB(22, 26, 22, 20),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // ── 顶部紫色光环图标 (HTML .halo.p) ─────────────────────
              const NanoHaloIcon(icon: Icons.cloud_download_rounded),
              const SizedBox(height: 14),

              // ── 标题 ───────────────────────────────────────────────────
              Text(
                forceUpdate
                    ? t.settings.support.update.forceUpdateTitle
                    : t.settings.support.update.newVersion,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 0.3,
                  color: titleColor,
                ),
              ),
              const SizedBox(height: 12),

              // ── 精致版本跨度胶囊 (无中间更新内容，聚焦版本流转) ─────────
              if (hasVersionPill) ...[
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: chipBg,
                    borderRadius: BorderRadius.circular(99),
                    border: Border.all(color: chipBorder, width: 1.0),
                  ),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (currentLabel.isNotEmpty)
                          Text(
                            currentLabel,
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                              color: subtitleColor,
                            ),
                          ),
                        if (currentLabel.isNotEmpty && newLabel.isNotEmpty)
                          const Padding(
                            padding: EdgeInsets.symmetric(horizontal: 10),
                            child: Icon(
                              Icons.arrow_forward_rounded,
                              size: 14,
                              color: Color(0xFF7C5CF2),
                            ),
                          ),
                        if (newLabel.isNotEmpty)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(
                                colors: [Color(0xFFA47FF8), Color(0xFF7A6CF4)],
                              ),
                              borderRadius: BorderRadius.circular(99),
                              boxShadow: [
                                BoxShadow(
                                  color: const Color(
                                    0xFF7C5CF2,
                                  ).withValues(alpha: 0.3),
                                  blurRadius: 6,
                                  offset: const Offset(0, 2),
                                ),
                              ],
                            ),
                            child: Text(
                              newLabel,
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                color: Colors.white,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
              ],

              // ── 提示文案 ───────────────────────────────────────────────
              Text(
                forceUpdate
                    ? t.settings.support.update.forceUpdateContent
                    : t.settings.support.update.clickToDownload,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13,
                  height: 1.4,
                  color: subtitleColor,
                ),
              ),
              const SizedBox(height: 22),

              // ── 底部操作按钮 (HTML .btns: 取消/稍后 + 渐变立即更新) ─────
              Row(
                children: [
                  if (!forceUpdate) ...[
                    Expanded(
                      child: SizedBox(
                        height: 46,
                        child: TextButton(
                          onPressed: () => Navigator.of(context).pop(),
                          style: TextButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            backgroundColor: isDark
                                ? const Color(0x29A07DFF)
                                : const Color(0x147C5CF2),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(99),
                            ),
                          ),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              t.general.cancel,
                              maxLines: 1,
                              style: TextStyle(
                                color: isDark
                                    ? const Color(0xFFB3A8EE)
                                    : const Color(0xFF7C5CF2),
                                fontSize: 14.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                  ],
                  Expanded(
                    child: SizedBox(
                      height: 46,
                      child: Opacity(
                        opacity: canLaunch ? 1.0 : 0.5,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: NanoColors.storeBtnGradientOf(context),
                            borderRadius: BorderRadius.circular(999),
                            boxShadow: [
                              BoxShadow(
                                color: NanoColors.storeBtnShadowOf(context),
                                blurRadius: 14,
                                offset: const Offset(0, 5),
                              ),
                            ],
                          ),
                          child: ElevatedButton(
                            onPressed: canLaunch
                                ? () async {
                                    if (!forceUpdate) {
                                      Navigator.of(context).pop();
                                    }
                                    if (resolvedUri != null) {
                                      await launchUrl(
                                        resolvedUri,
                                        mode: LaunchMode.externalApplication,
                                      );
                                    }
                                  }
                                : null,
                            style: ElevatedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                              ),
                              backgroundColor: Colors.transparent,
                              disabledBackgroundColor: Colors.transparent,
                              shadowColor: Colors.transparent,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(99),
                              ),
                            ),
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                t.settings.support.update.updateNow,
                                maxLines: 1,
                                style: const TextStyle(
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 0.5,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
