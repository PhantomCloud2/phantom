import 'package:material_ui/material_ui.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:phantom/gen/translations.g.dart';
import 'package:phantom/localization/i18n.dart';

class SelectLanguageDialog {
  /// 获取当前语言选项
  // static LanguageOption getCurrentLanguageOption(BuildContext context) {
  //   final i18n = Provider.of<I18nManager>(context, listen: false);
  //   return LanguageOption.fromAppLocale(i18n.currentLocale);
  // }

  /// 显示语言选择对话框
  static void show(BuildContext context) {
    showDialog(
      context: context,
      useRootNavigator: false,
      builder: (BuildContext dialogContext) {
        return Consumer(
          builder: (context, ref, _) {
            final i18n = ref.watch(i18nManagerProvider);
            final t = context.t;
            return AlertDialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(24),
              ),
              title: Text(
                t.settings.general.lang.dialogTitle,
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w500,
                ),
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ...i18n.supportedLocales.map(
                    (locale) => _buildLanguageOption(
                      locale,
                      dialogContext,
                      context,
                      ref,
                    ),
                  ),
                  const SizedBox(height: 8),
                  // Text(
                  //   '修改后需要重启应用',
                  //   textAlign: TextAlign.left,
                  //   textWidthBasis: TextWidthBasis.longestLine,
                  //   style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  //         color: Theme.of(context).colorScheme.onSurfaceVariant,
                  //       ),
                  // )
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(),
                  style: TextButton.styleFrom(
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: Text(t.general.close),
                ),
              ],
            );
          },
        );
      },
    );
  }

  /// 构建对话框中的语言选项
  static Widget _buildLanguageOption(
    AppLocale locale,
    BuildContext dialogContext,
    BuildContext context,
    WidgetRef ref,
  ) {
    final i18n = ref.watch(i18nManagerProvider);
    final isSelected = locale == i18n.currentLocale;

    return Container(
      margin: const EdgeInsets.symmetric(vertical: 4),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isSelected
              ? Theme.of(context).colorScheme.primary
              : Theme.of(context).colorScheme.outlineVariant,
          width: isSelected ? 2 : 1,
        ),
      ),
      child: Material(
        color: isSelected
            ? Theme.of(context).colorScheme.primaryContainer.withValues(alpha: 0.3)
            : Colors.transparent,
        borderRadius: BorderRadius.circular(12),
        clipBehavior: Clip.antiAlias,
        child: RadioGroup<AppLocale>(
          groupValue: i18n.currentLocale,
          onChanged: (AppLocale? newLanguage) {
            if (newLanguage != null) {
              i18n.changeLanguage(newLanguage);
            }
          },
          child: RadioListTile<AppLocale>(
            title: Text(
              i18n.languageName(locale.languageCode),
              style: Theme.of(
                context,
              ).textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w500),
            ),
            value: locale,
            activeColor: Theme.of(context).colorScheme.primary,
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
        ),
      ),
    );
  }
}
