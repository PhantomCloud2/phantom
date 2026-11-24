import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:phantom/gen/translations.g.dart';
import 'package:phantom/state/home.dart';
import 'package:phantom/view/nano/theme/nano_theme.dart';

/// Nano 专属离线模式横幅
class NanoOfflineBanner extends ConsumerWidget {
  const NanoOfflineBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.orange.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: Colors.orange.withValues(alpha: 0.35),
          width: 1,
        ),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.cloud_off_rounded,
            size: 20,
            color: Colors.orange,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              t.home.offlineBanner,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: NanoColors.textPrimary,
              ),
            ),
          ),
          TextButton(
            onPressed: () {
              ref.read(homeControllerProvider.notifier).exitOfflineMode();
              context.go('/');
            },
            style: TextButton.styleFrom(
              foregroundColor: NanoColors.primaryPurple,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: Text(
              t.home.offlineRetry,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
