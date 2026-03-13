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
    final stat = store.stat[0];

    return stat != 0
        ? Card(
            elevation: 0.0,
            margin: const EdgeInsets.symmetric(vertical: 6.0),
            color: theme.colorScheme.errorContainer,
            child: ListTile(
              // leading: const Icon(Icons.error_outline),
              title: Text(t.stats.unpaid),
              trailing: TextButton(
                onPressed: () {
                  store.toggleBottomNav();
                  Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const MyOrder()),
                      )
                      .then((_) => store.toggleBottomNav())
                      .then((_) => store.fetchStat());
                },
                child: Text(
                  t.stats.unpaidBtn,
                  style: TextStyle(color: theme.colorScheme.error),
                ),
              ),
            ),
          )
        : const SizedBox();
  }

  Widget _buildTicket(BuildContext context, double w) {
    final ThemeData theme = Theme.of(context);
    final store = ref.watch(globalStoreProvider);
    final stat = store.stat[1];

    return stat != 0
        ? Card(
            elevation: 0.0,
            margin: const EdgeInsets.symmetric(vertical: 6.0),
            color: theme.colorScheme.secondaryContainer,
            child: ListTile(
              // leading: const Icon(Icons.info_outline),
              title: Text(t.stats.ticket(count: stat.toString())),
              trailing: TextButton(
                onPressed: () {
                  store.toggleBottomNav();
                  Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const TicketListPage(),
                        ),
                      )
                      .then((_) => store.toggleBottomNav())
                      .then((_) => store.fetchStat());
                },
                child: Text(
                  t.stats.ticketBtn,
                  style: TextStyle(color: theme.colorScheme.secondary),
                ),
              ),
            ),
          )
        : const SizedBox();
  }
}
