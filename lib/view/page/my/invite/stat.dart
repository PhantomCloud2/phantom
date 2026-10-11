import 'package:flutter/material.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:phantom/gen/translations.g.dart';
import 'package:phantom/services/apis/invite.dart';
import 'package:phantom/store/index.dart';
import 'package:phantom/store/providers.dart';

final inviteService = InviteService();

class Stat extends ConsumerStatefulWidget {
  Stat({super.key, List<int>? stat}) : stat = stat ?? [];

  final List<int> stat;

  @override
  ConsumerState<Stat> createState() => _StatState();
}

class _StatState extends ConsumerState<Stat> {
  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme colorScheme = theme.colorScheme;
    final GlobalStore store = ref.watch(globalStoreProvider);
    final uC = store.uC;
    return IntrinsicHeight(
      child: Row(
        mainAxisAlignment: MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Card(
              elevation: 0.0,
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      t.invite.successfulRecommendations,
                      style: TextStyle(
                        fontSize: theme.textTheme.titleMedium?.fontSize,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 10.0),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.start,
                      children: [
                        Text(
                          '${widget.stat.isNotEmpty ? widget.stat[0] : 0}',
                          style: TextStyle(
                            fontSize: 30.0,
                            color: colorScheme.secondary,
                          ),
                        ),
                        const SizedBox(width: 4.0),
                        Text(
                          t.invite.people,
                          style: TextStyle(
                            fontSize: 20.0,
                            color: colorScheme.secondary,
                          ),
                        )
                      ],
                    )
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: 8.0),
          Expanded(
            child: Card(
              elevation: 0.0,
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      t.invite.totalCommission,
                      style: TextStyle(
                        fontSize: theme.textTheme.titleMedium?.fontSize,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 10.0),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.start,
                      children: [
                        Text(
                          ((widget.stat.isNotEmpty ? widget.stat[1] : 0) / 100)
                              .toStringAsFixed(2),
                          style: TextStyle(
                            fontSize: 30.0,
                            color: colorScheme.tertiary,
                          ),
                        ),
                        const SizedBox(width: 4.0),
                        Text(
                          uC?.currency ?? '￥',
                          style: TextStyle(
                            fontSize: 20.0,
                            color: colorScheme.tertiary,
                          ),
                        )
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
