import 'package:material_ui/material_ui.dart';
import 'package:phantom/view/nano/theme/nano_theme.dart';

/// 与 Nano 弹窗/表单 `.sheet` 规范对齐的明暗双色语义调色板
class NanoDialogPalette {
  final bool isDark;
  final Color sheetBg;
  final Color titleText;
  final Color subText;
  final Color optionBg;
  final Color optionBorder;
  final Color selectedBg;
  final Color selectedBorder;
  final Color radioUnselected;
  final Color inputFill;
  final Color primary;
  final Color error;

  const NanoDialogPalette._({
    required this.isDark,
    required this.sheetBg,
    required this.titleText,
    required this.subText,
    required this.optionBg,
    required this.optionBorder,
    required this.selectedBg,
    required this.selectedBorder,
    required this.radioUnselected,
    required this.inputFill,
    required this.primary,
    required this.error,
  });

  static const _light = NanoDialogPalette._(
    isDark: false,
    sheetBg: Color(0xFFFFFFFF),
    titleText: Color(0xFF241C4A),
    subText: Color(0xFF8F8AB0),
    optionBg: Color(0xFFF8F8FB),
    optionBorder: Color(0xFFECECF3),
    selectedBg: Color(0xFFF8F4FF),
    selectedBorder: Color(0xFFA58BF5),
    radioUnselected: Color(0xFFCDCDD8),
    inputFill: Color(0x147C60F2),
    primary: Color(0xFF7C5CF2),
    error: Color(0xFFEF4455),
  );

  static const _dark = NanoDialogPalette._(
    isDark: true,
    sheetBg: Color(0xFF1C1730),
    titleText: Color(0xFFF4F1FF),
    subText: Color(0xFF9D98BC),
    optionBg: Color(0x0DFFFFFF),
    optionBorder: Color(0x1AFFFFFF),
    selectedBg: Color(0x298B5CF6),
    selectedBorder: Color(0xFF9B7DF5),
    radioUnselected: Color(0x47FFFFFF),
    inputFill: Color(0x29A07DFF),
    primary: Color(0xFFB3A8EE),
    error: Color(0xFFFF6B7A),
  );

  factory NanoDialogPalette.of(BuildContext context) {
    return Theme.of(context).brightness == Brightness.dark ? _dark : _light;
  }
}

/// HTML `.halo` 光环渐变圆形图标（支持紫色 `.halo.p` 与红色 `.halo.red` 变体）
class NanoHaloIcon extends StatelessWidget {
  final IconData icon;
  final bool isDestructive;

  const NanoHaloIcon({
    super.key,
    required this.icon,
    this.isDestructive = false,
  });

  static const _purpleHaloDecoration = BoxDecoration(
    shape: BoxShape.circle,
    gradient: RadialGradient(
      colors: [
        Color(0x387C60F2),
        Color(0x147C60F2),
        Color(0x007C60F2),
      ],
      stops: [0.44, 0.70, 0.71],
    ),
  );

  static const _destructiveHaloDecoration = BoxDecoration(
    shape: BoxShape.circle,
    gradient: RadialGradient(
      colors: [
        Color(0x38EF4455),
        Color(0x14EF4455),
        Color(0x00EF4455),
      ],
      stops: [0.44, 0.70, 0.71],
    ),
  );

  static const _purpleCoreDecoration = BoxDecoration(
    shape: BoxShape.circle,
    gradient: LinearGradient(
      colors: [Color(0xFFA47FF8), Color(0xFF7A6CF4)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    ),
    boxShadow: [
      BoxShadow(
        color: Color(0x597C60F2),
        blurRadius: 16,
        offset: Offset(0, 6),
      ),
    ],
  );

  static const _destructiveCoreDecoration = BoxDecoration(
    shape: BoxShape.circle,
    gradient: LinearGradient(
      colors: [Color(0xFFFF8A96), Color(0xFFEE3F4D)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    ),
    boxShadow: [
      BoxShadow(
        color: Color(0x57EE3F4D),
        blurRadius: 16,
        offset: Offset(0, 6),
      ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 80,
      height: 80,
      decoration:
          isDestructive ? _destructiveHaloDecoration : _purpleHaloDecoration,
      child: Center(
        child: Container(
          width: 52,
          height: 52,
          decoration: isDestructive
              ? _destructiveCoreDecoration
              : _purpleCoreDecoration,
          child: Center(
            child: Icon(icon, color: Colors.white, size: 26),
          ),
        ),
      ),
    );
  }
}

/// Nano 统一明暗双色状态/确认/错误模态弹窗（对齐 `.dlg` 高质感紫白光环规范）
class NanoStatusAlertDialog extends StatelessWidget {
  final IconData icon;
  final String title;
  final String message;
  final String confirmText;
  final VoidCallback? onConfirm;
  final String? cancelText;
  final VoidCallback? onCancel;
  final bool isDestructive;

  const NanoStatusAlertDialog({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    required this.confirmText,
    this.onConfirm,
    this.cancelText,
    this.onCancel,
    this.isDestructive = false,
  });

  static final _lightCardDecoration = BoxDecoration(
    color: const Color(0xEBFFFFFF),
    borderRadius: BorderRadius.circular(30),
    border: Border.all(color: const Color(0xE6FFFFFF), width: 1.0),
    boxShadow: const [
      BoxShadow(
        color: Color(0x382D2364),
        blurRadius: 36,
        offset: Offset(0, 14),
      ),
    ],
  );

  static final _darkCardDecoration = BoxDecoration(
    color: const Color(0xE6221C42),
    borderRadius: BorderRadius.circular(30),
    border: Border.all(color: const Color(0x1FFFFFFF), width: 1.0),
    boxShadow: const [
      BoxShadow(
        color: Color(0x6B2D2364),
        blurRadius: 36,
        offset: Offset(0, 14),
      ),
    ],
  );

  static final _purpleConfirmDecoration = BoxDecoration(
    gradient: NanoColors.storeBtnGradient,
    borderRadius: BorderRadius.circular(999),
    boxShadow: const [
      BoxShadow(
        color: NanoColors.storeBtnShadow,
        blurRadius: 14,
        offset: Offset(0, 5),
      ),
    ],
  );

  static final _purpleConfirmDecorationDark = BoxDecoration(
    gradient: NanoColors.storeBtnGradientDark,
    borderRadius: BorderRadius.circular(999),
    boxShadow: const [
      BoxShadow(
        color: NanoColors.storeBtnShadowDark,
        blurRadius: 14,
        offset: Offset(0, 5),
      ),
    ],
  );

  static final _destructiveConfirmDecoration = BoxDecoration(
    gradient: const LinearGradient(
      colors: [Color(0xFFFF8A96), Color(0xFFEE3F4D)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    ),
    borderRadius: BorderRadius.circular(999),
    boxShadow: const [
      BoxShadow(
        color: Color(0x57EE3F4D),
        blurRadius: 14,
        offset: Offset(0, 5),
      ),
    ],
  );

  static const _pillShape = RoundedRectangleBorder(
    borderRadius: BorderRadius.all(Radius.circular(999)),
  );

  static Future<bool?> show({
    required BuildContext context,
    required IconData icon,
    required String title,
    required String message,
    required String confirmText,
    VoidCallback? onConfirm,
    String? cancelText,
    VoidCallback? onCancel,
    bool isDestructive = false,
    bool barrierDismissible = true,
    bool useRootNavigator = false,
  }) {
    return showDialog<bool>(
      context: context,
      useRootNavigator: useRootNavigator,
      barrierDismissible: barrierDismissible,
      barrierColor: const Color(0x57140A32),
      builder: (dialogContext) => PopScope(
        canPop: barrierDismissible,
        child: NanoStatusAlertDialog(
          icon: icon,
          title: title,
          message: message,
          confirmText: confirmText,
          onConfirm: onConfirm,
          cancelText: cancelText,
          onCancel: onCancel,
          isDestructive: isDestructive,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = NanoDialogPalette.of(context);
    final cancelBg = palette.isDark
        ? const Color(0x29A07DFF)
        : const Color(0x147C5CF2);

    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 320,
          maxHeight: MediaQuery.sizeOf(context).height * 0.8,
        ),
        child: Container(
          decoration:
              palette.isDark ? _darkCardDecoration : _lightCardDecoration,
          padding: const EdgeInsets.fromLTRB(20, 24, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              NanoHaloIcon(icon: icon, isDestructive: isDestructive),
              const SizedBox(height: 12),
              Text(
                title,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: palette.titleText,
                ),
              ),
              const SizedBox(height: 8),
              Flexible(
                child: SingleChildScrollView(
                  child: Text(
                    message,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 13.5,
                      color: palette.subText,
                      height: 1.5,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  if (cancelText != null) ...[
                    Expanded(
                      child: SizedBox(
                        height: 44,
                        child: TextButton(
                          onPressed: onCancel ??
                              () => Navigator.of(context).pop(false),
                          style: TextButton.styleFrom(
                            backgroundColor: cancelBg,
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            shape: _pillShape,
                          ),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              cancelText!,
                              maxLines: 1,
                              style: TextStyle(
                                color: palette.primary,
                                fontSize: 14.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                  ],
                  Expanded(
                    child: SizedBox(
                      height: 44,
                      child: DecoratedBox(
                        decoration: isDestructive
                            ? _destructiveConfirmDecoration
                            : (palette.isDark
                                  ? _purpleConfirmDecorationDark
                                  : _purpleConfirmDecoration),
                        child: ElevatedButton(
                          onPressed: onConfirm ??
                              () => Navigator.of(context).pop(true),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.transparent,
                            shadowColor: Colors.transparent,
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            shape: _pillShape,
                          ),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              confirmText,
                              maxLines: 1,
                              style: const TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w600,
                                color: Colors.white,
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
