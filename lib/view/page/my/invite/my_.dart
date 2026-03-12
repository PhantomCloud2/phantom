import 'package:flutter/material.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:phantom/gen/translations.g.dart';
import 'package:phantom/services/apis/invite.dart';
import 'package:phantom/store/index.dart';
import 'package:phantom/store/providers.dart';
import 'package:phantom/view/page/my/invite/widget/withdraw.dart';
import 'package:phantom/view/page/my/invite/widget/transfer.dart';

final inviteService = InviteService();

class MyCB extends ConsumerStatefulWidget {
  MyCB({super.key, List<int>? stat}) : stat = stat ?? [];

  final List<int> stat;

  @override
  ConsumerState<MyCB> createState() => _MyCBState();
}

class _MyCBState extends ConsumerState<MyCB> {
  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme colorScheme = theme.colorScheme;
    final GlobalStore store = ref.watch(globalStoreProvider);
    final uC = store.uC;
    final u = store.userInfo;
    return Card(
      elevation: 0,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius:
                const BorderRadius.vertical(top: Radius.circular(8)), // 设置圆角半径
            child: Container(
              color: theme.colorScheme.surfaceContainer,
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    t.invite.myCommission,
                    style: TextStyle(
                      fontSize: theme.textTheme.titleMedium?.fontSize,
                      fontWeight: FontWeight.bold,
                    ),
                  )
                ],
              ),
            ),
          ),
          SizedBox(
            width: double.infinity,
            child: Padding(
              padding: const EdgeInsets.all(14.0),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.start,
                    children: [
                      Text(
                        ((u?.commissionBalance ?? 0) / 100).toStringAsFixed(2),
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
                      ),
                      const Spacer(),
                      Icon(Icons.attach_money,
                          size: 40.0, color: colorScheme.tertiary)
                    ],
                  ),
                  const SizedBox(height: 14.0),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      FilledButton.icon(
                        onPressed: () {
                          showDialog(
                            context: context,
                            useRootNavigator: false,
                            builder: (context) => TransferDialog(
                              availableBalance:
                                  (u?.commissionBalance ?? 0) / 100,
                            ),
                          );
                        },
                        icon: const Icon(Icons.currency_exchange),
                        label: Text(t.invite.transfer.title),
                      ),
                      if (uC?.withdrawClose != 1) const SizedBox(width: 16.0),
                      if (uC?.withdrawClose != 1)
                        FilledButton.icon(
                          onPressed: () {
                            showDialog(
                              context: context,
                              useRootNavigator: false,
                              builder: (context) => WithdrawDialog(
                                availableBalance:
                                    (u?.commissionBalance ?? 0) / 100,
                              ),
                            );
                          },
                          icon: const Icon(Icons.ios_share),
                          label: Text(t.invite.withdraw.title),
                          style: FilledButton.styleFrom(
                            backgroundColor: theme.colorScheme.tertiary,
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
