import 'package:material_ui/material_ui.dart';
import 'package:phantom/core/theme/tokens.dart';
import 'package:phantom/utils/platform_utils.dart';
import 'package:phantom/view/nano/layout/responsive_layout.dart';
import 'package:phantom/view/nano/theme/nano_theme.dart';

/// Nano 专属紫白高质感悬浮通知工具（桌面端自适应文案宽度，并避让常驻左侧栏）
void showNanoSnackBar(
  BuildContext context,
  String message, {
  bool isError = false,
  Duration duration = const Duration(seconds: 3),
  double bottomMargin = 14.0,
}) {
  if (!context.mounted) return;
  final messenger = ScaffoldMessenger.maybeOf(context);
  if (messenger == null) return;

  final screenWidth = MediaQuery.sizeOf(context).width;
  final isWide = PlatformUtils.isDesktop || screenWidth >= 540;
  final hasSidebar =
      isWide &&
      screenWidth >= PhantomTokens.of(context).breakpointWide &&
      context.findAncestorWidgetOfExactType<NanoResponsiveLayout>() != null;
  final double leftMargin = (hasSidebar ? 240.0 : 0.0) + 20.0;

  final p = NanoPalette.of(context);
  final pillBg = p.isDark ? p.surfaceElevated : Colors.white;

  final pillContent = Row(
    mainAxisSize: isWide ? MainAxisSize.min : MainAxisSize.max,
    children: [
      Container(
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: isError ? p.dangerBg : p.surfaceSoft,
        ),
        child: Icon(
          isError
              ? Icons.error_outline_rounded
              : Icons.check_circle_outline_rounded,
          size: 18,
          color: isError ? p.dangerFg : p.brandPrimary,
        ),
      ),
      const SizedBox(width: 12),
      Flexible(
        fit: isWide ? FlexFit.loose : FlexFit.tight,
        child: Text(
          message,
          style: TextStyle(
            color: p.textPrimary,
            fontSize: 14,
            fontWeight: FontWeight.w600,
            letterSpacing: -0.2,
          ),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
      ),
    ],
  );

  final shape = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(16),
    side: BorderSide(
      color: isError ? p.dangerBorder : p.border,
      width: 1.2,
    ),
  );

  messenger.hideCurrentSnackBar();
  messenger.showSnackBar(
    SnackBar(
      behavior: SnackBarBehavior.floating,
      duration: duration,
      elevation: isWide ? 0 : 6,
      backgroundColor: isWide ? Colors.transparent : pillBg,
      shape: isWide ? null : shape,
      margin: EdgeInsets.fromLTRB(leftMargin, 14, 20, bottomMargin),
      padding: isWide
          ? EdgeInsets.zero
          : const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      clipBehavior: isWide ? Clip.none : Clip.hardEdge,
      hitTestBehavior: isWide ? HitTestBehavior.deferToChild : null,
      content: isWide
          ? Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: Material(
                  elevation: 6,
                  color: pillBg,
                  shape: shape,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    child: pillContent,
                  ),
                ),
              ),
            )
          : pillContent,
    ),
  );
}
