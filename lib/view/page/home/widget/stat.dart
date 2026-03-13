import 'package:flutter/material.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:phantom/gen/translations.g.dart';
import 'package:phantom/store/providers.dart';
import 'package:phantom/view/page/my/order.dart';
import 'package:phantom/view/page/my/ticket/index.dart';

class Stat extends ConsumerStatefulWidget {
  const Stat({bool o = true, bool t = true, super.key}) : _o = o, _t = t;

  final bool _o;
  final bool _t;

  @override
  ConsumerState<Stat> createState() => _StatState();
}

class _StatState extends ConsumerState<Stat> {
  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.of(context).size.width;
    return Column(
      children: [
        if (widget._o) _buildOrder(context, w),
        if (widget._t) _buildTicket(context, w),
      ],
    );
  }

  Widget _buildOrder(BuildContext context, double w) {
    final ThemeData theme = Theme.of(context);
    final store = ref.watch(globalStoreProvider);
    final stat = store.stat.isNotEmpty ? store.stat[0] : 0;

    return stat != 0
        ? Card(
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: BorderSide(
                color: theme.colorScheme.error.withOpacity(0.5),
                width: 1,
              ),
            ),
            margin: const EdgeInsets.symmetric(vertical: 6.0),
            color: theme.colorScheme.errorContainer.withOpacity(0.4),
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () {
                store.toggleBottomNav();
                Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const MyOrder()),
                    )
                    .then((_) => store.toggleBottomNav())
                    .then((_) => store.fetchStat());
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 2.0),
                child: ListTile(
                  title: Text(
                    t.stats.unpaid,
                    style: TextStyle(
                      fontWeight: FontWeight.w400,
                      color: theme.colorScheme.error,
                    ),
                  ),
                  trailing: Icon(
                    Icons.chevron_right,
                    color: theme.colorScheme.error,
                  ),
                ),
              ),
            ),
          )
        : const SizedBox();
  }

  Widget _buildTicket(BuildContext context, double w) {
    final ThemeData theme = Theme.of(context);
    final store = ref.watch(globalStoreProvider);
    final stat = store.stat.length > 1 ? store.stat[1] : 0;

    return stat != 0
        ? Card(
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: BorderSide(
                color: theme.colorScheme.primary.withOpacity(0.5),
                width: 1,
              ),
            ),
            margin: const EdgeInsets.symmetric(vertical: 6.0),
            color: theme.colorScheme.primaryContainer.withOpacity(0.4),
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () {
                store.toggleBottomNav();
                Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const TicketListPage()),
                    )
                    .then((_) => store.toggleBottomNav())
                    .then((_) => store.fetchStat());
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 2.0),
                child: ListTile(
                  title: Text(
                    t.stats.ticket(count: stat.toString()),
                    style: TextStyle(
                      fontWeight: FontWeight.w400,
                      color: theme.colorScheme.primary,
                    ),
                  ),

                  trailing: Icon(
                    Icons.chevron_right,
                    color: theme.colorScheme.primary,
                  ),
                ),
              ),
            ),
          )
        : const SizedBox();
  }
}
