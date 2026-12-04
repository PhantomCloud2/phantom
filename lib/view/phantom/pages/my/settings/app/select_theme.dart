import 'package:material_ui/material_ui.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:phantom/gen/translations.g.dart';
import 'package:phantom/state/providers.dart';

class SelectThemeDialog {
  static String labelOf(ThemeMode mode) {
    switch (mode) {
      case ThemeMode.system:
        return t.settings.general.theme.mode.system.name;
      case ThemeMode.light:
        return t.settings.general.theme.mode.light.name;
      case ThemeMode.dark:
        return t.settings.general.theme.mode.dark.name;
    }
  }

  static void show(BuildContext context) {
    showDialog(
      context: context,
      useRootNavigator: false,
      builder: (BuildContext dialogContext) {
        return Consumer(
          builder: (context, ref, _) {
            final controller = ref.watch(themeModeControllerProvider);
            final current = controller.state;
            final t = context.t;
            return AlertDialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(24),
              ),
              title: Text(
                t.settings.general.theme.dialogTitle,
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w500,
                ),
              ),
              content: RadioGroup<ThemeMode>(
                groupValue: current,
                onChanged: (ThemeMode? nextMode) {
                  if (nextMode != null) {
                    controller.setThemeMode(nextMode);
                  }
                },
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final mode in const [
                      ThemeMode.system,
                      ThemeMode.light,
                      ThemeMode.dark,
                    ])
                      _buildThemeOption(
                        mode,
                        current,
                        context,
                      ),
                  ],
                ),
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

  static Widget _buildThemeOption(
    ThemeMode mode,
    ThemeMode current,
    BuildContext context,
  ) {
    final isSelected = mode == current;
    final colorScheme = Theme.of(context).colorScheme;

    return Container(
      margin: const EdgeInsets.symmetric(vertical: 4),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isSelected
              ? colorScheme.primary
              : colorScheme.outlineVariant,
          width: isSelected ? 2 : 1,
        ),
      ),
      child: Material(
        color: isSelected
            ? colorScheme.primaryContainer.withValues(alpha: 0.3)
            : Colors.transparent,
        borderRadius: BorderRadius.circular(12),
        clipBehavior: Clip.antiAlias,
        child: RadioListTile<ThemeMode>(
          title: Text(
            labelOf(mode),
            style: Theme.of(context).textTheme.bodyLarge?.copyWith(
              fontWeight: FontWeight.w500,
            ),
          ),
          value: mode,
          activeColor: colorScheme.primary,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
    );
  }
}
