import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:phantom/gen/translations.g.dart';
import 'package:phantom/store/index.dart';
import 'package:phantom/view/page/my/order.dart';
import 'package:phantom/view/page/my/ticket/index.dart';
import 'package:provider/provider.dart';

class Stat extends StatefulWidget {
  const Stat({bool o = true, bool t = true, super.key})
      : _o = o,
        _t = t;

  final bool _o;
  final bool _t;

  @override
  State<Stat> createState() => _StatState();
}

class _StatState extends State<Stat> {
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
    final store = Provider.of<GlobalStore>(context);
    final stat = store.stat[0];
    final goRouter = GoRouter.of(context);

    return stat != 0
        ? Card(
            elevation: 0.0,
            margin: const EdgeInsets.symmetric(vertical: 6.0),
            color: theme.colorScheme.errorContainer,
            child: ListTile(
              leading: const Icon(Icons.error_outline),
              title: Text(t.stats.unpaid),
              trailing: TextButton(
                onPressed: () {
                  if (w > 768) {
                    goRouter.replace('/order');
                  } else {
                    store.toggleBottomNav();
                    Navigator.push(context,
                            MaterialPageRoute(builder: (_) => const MyOrder()))
                        .then((_) => store.toggleBottomNav())
                        .then((_) => store.fetchStat());
                  }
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
    final store = Provider.of<GlobalStore>(context);
    final stat = store.stat[1];
    final goRouter = GoRouter.of(context);
    return stat != 0
        ? Card(
            elevation: 0.0,
            margin: const EdgeInsets.symmetric(vertical: 6.0),
            color: theme.colorScheme.secondaryContainer,
            child: ListTile(
              leading: const Icon(Icons.info_outline),
              title: Text(t.stats.ticket(count: stat.toString())),
              trailing: TextButton(
                onPressed: () {
                  if (w > 768) {
                    goRouter.replace('/ticket');
                  } else {
                    store.toggleBottomNav();
                    Navigator.push(
                            context,
                            MaterialPageRoute(
                                builder: (_) => const TicketListPage()))
                        .then((_) => store.toggleBottomNav())
                        .then((_) => store.fetchStat());
                  }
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
