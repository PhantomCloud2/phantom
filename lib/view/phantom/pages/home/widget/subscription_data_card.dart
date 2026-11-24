import 'package:phantom/view/shared/presentation/formatters.dart';
import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:phantom/core/theme/tokens.dart';
import 'package:phantom/gen/translations.g.dart';
import 'package:phantom/state/home.dart';
import 'package:phantom/state/providers.dart';
import 'package:phantom/view/phantom/pages/home/widget/data_card.dart';

/// 首页订阅与流量数据卡片（从 HomeView 提取的 Presentational/Consumer Widget）
class SubscriptionDataCard extends ConsumerWidget {
  final EdgeInsetsGeometry? margin;
  const SubscriptionDataCard({super.key, this.margin});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final store = ref.watch(globalStoreProvider);
    final sub = store.sub;
    final days = store.subRemainingDays;
    final isPermanent = store.isSubPermanent;
    final colorScheme = Theme.of(context).colorScheme;
    final tokens = PhantomTokens.of(context);

    return Container(
      margin: margin ?? const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
      decoration: BoxDecoration(
        color: colorScheme.surface,
        borderRadius: BorderRadius.circular(tokens.cardRadius),
        border: Border.all(
          color: colorScheme.outline.withValues(
            alpha: tokens.cardBorderOpacity,
          ),
          width: tokens.cardBorderWidth,
        ),
        boxShadow: [
          BoxShadow(
            color: colorScheme.shadow.withValues(alpha: 0.05),
            blurRadius: 2,
            offset: const Offset(0, 2),
            spreadRadius: 0,
          ),
        ],
        gradient: LinearGradient(
          colors: [colorScheme.onPrimary, colorScheme.surface],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ),
      ),
      child: Padding(
        padding: tokens.cardPadding,
        child: Row(
          children: [
            Expanded(
              child: buildDataItem(
                context,
                t.my.planLevel,
                store.displayPlanName,
                Icons.cloud_outlined,
                Colors.blue,
                store.isOfflineMode
                    ? null
                    : () {
                        context.go('/store');
                      },
              ),
            ),
            Container(
              width: 1,
              height: 60,
              margin: const EdgeInsets.symmetric(horizontal: 20),
              decoration: BoxDecoration(
                color: colorScheme.outline.withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(0.5),
              ),
            ),
            Expanded(
              child: store.isOfflineMode
                  ? buildDataItem(
                      context,
                      t.my.daysToExpire,
                      '--',
                      Icons.schedule_outlined,
                      Colors.grey,
                    )
                  : (store.isLogin
                        ? isPermanent
                              ? buildDataItem(
                                  context,
                                  t.my.daysToExpire,
                                  t.my.permanentValid,
                                  Icons.diamond_outlined,
                                  const Color.fromARGB(255, 143, 24, 255),
                                )
                              : (sub?.plan != null && (days ?? 0) >= 0)
                              ? buildDataItem(
                                  context,
                                  t.my.daysToExpire,
                                  '$days ${t.my.days}',
                                  Icons.schedule_outlined,
                                  (days ?? 0) > 7
                                      ? Colors.green
                                      : Colors.orange,
                                )
                              : buildDataItem(
                                  context,
                                  t.my.expired,
                                  sub?.expiredAt == 0
                                      ? '0 ${t.my.days}'
                                      : '${days?.abs() ?? 0} ${t.my.days}',
                                  Icons.schedule_outlined,
                                  Colors.red,
                                )
                        : buildDataItem(
                            context,
                            t.my.expTime,
                            t.my.expired,
                            Icons.schedule_outlined,
                            Colors.red,
                          )),
            ),
            Container(
              width: 1,
              height: 60,
              margin: const EdgeInsets.symmetric(horizontal: 20),
              decoration: BoxDecoration(
                color: colorScheme.outline.withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(0.5),
              ),
            ),
            Expanded(
              child: buildDataItem(
                context,
                t.my.remainingTraffic,
                store.isOfflineMode
                    ? '--'
                    : '${store.flowData['remainFlow']} GB',
                Icons.data_usage_outlined,
                colorScheme.secondary,
                store.isOfflineMode
                    ? null
                    : () {
                        ref
                            .read(homeControllerProvider.notifier)
                            .refreshSubscription();
                      },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
