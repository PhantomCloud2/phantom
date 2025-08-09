import 'package:flutter/material.dart';
import 'package:phantom/gen/translations.g.dart';
import 'package:phantom/types/user.dart';

Widget buildSubInfoCard(
  BuildContext context,
  Subscribe sub,
) {
  final now = DateTime.now().millisecondsSinceEpoch;
  final expAt =
      DateTime.fromMillisecondsSinceEpoch((sub.expiredAt ?? 0) * 1000);
  final exp =
      ((expAt.millisecondsSinceEpoch - now) / (1000 * 60 * 60 * 24)).floor();

  final ThemeData theme = Theme.of(context);
  final ColorScheme colorScheme = theme.colorScheme;
  final TextTheme textTheme = theme.textTheme;

  bool hasPlan = sub.plan?.name.isNotEmpty == true;

  return Card(
    elevation: 0.0,
    color: Colors.transparent,
    child: Padding(
      padding: const EdgeInsets.all(14.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Text(
            (sub.planId != null || sub.planId != 0)
                ? '${t.my.expTime}: ${expAt.toString().split(' ')[0]}'
                : t.my.noBuy,
            style: TextStyle(
              fontSize: textTheme.titleMedium?.fontSize,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    ),
  );
}

Widget buildSubscribeCard(
    BuildContext context, Subscribe sub, Map<String, double> flowData) {
  final now = DateTime.now().millisecondsSinceEpoch;
  final expAt =
      DateTime.fromMillisecondsSinceEpoch((sub.expiredAt ?? 0) * 1000);
  final exp =
      ((expAt.millisecondsSinceEpoch - now) / (1000 * 60 * 60 * 24)).floor();

  final ThemeData theme = Theme.of(context);
  final ColorScheme colorScheme = theme.colorScheme;
  final TextTheme textTheme = theme.textTheme;

  bool hasPlan = sub.plan?.name.isNotEmpty == true;
  return Card(
    elevation: 0.0,
    color: theme.colorScheme.onPrimary,
    child: Padding(
      padding: const EdgeInsets.all(14.0),
      // padding: const EdgeInsets.fromLTRB(14.0, 0, 14.0, 14.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Row(
          //   mainAxisAlignment: MainAxisAlignment.spaceBetween,
          //   children: [
          //     // Icon(
          //     //   Icons.forest_outlined,
          //     //   color: colorScheme.primary,
          //     // ),
          //     // const SizedBox(width: 8.0),
          //     Text(
          //       sub.plan?.name ?? '',
          //       style: TextStyle(
          //         fontSize:
          //             textTheme.titleMedium?.fontSize,
          //         fontWeight: FontWeight.w500,
          //       ),
          //     ),
          //     const Spacer(),
          //     TextButton(
          //       child: Text(
          //         '购买 >',
          //         style: TextStyle(
          //           fontSize:
          //               textTheme.bodySmall?.fontSize,
          //           fontWeight: FontWeight.w500,
          //         ),
          //       ),
          //       onPressed: () {},
          //     ),
          //     // IconButton(
          //     //   padding: EdgeInsets.zero,
          //     //   icon: const Icon(Icons.more_vert),
          //     //   onPressed: () {},
          //     // ),
          //   ],
          // ),
          Text(
            sub.plan?.name ?? t.home.subCard.title,
            style: TextStyle(
              fontSize: theme.textTheme.titleMedium?.fontSize,
              fontWeight: FontWeight.w500,
            ),
          ),
          SizedBox(height: hasPlan ? 4.0 : 10.0),
          Row(
            mainAxisAlignment: MainAxisAlignment.start,
            children: [
              Text(
                (hasPlan) ? (exp <= 0 ? '0' : '$exp') : t.home.subCard.noBuy,
                style: TextStyle(
                    fontSize: (hasPlan) ? 36.0 : 26.0,
                    fontWeight: FontWeight.normal,
                    color: exp > 15 ? colorScheme.primary : colorScheme.error),
              ),
              const SizedBox(width: 4.0),
              (hasPlan)
                  ? Text(
                      t.home.subCard.day,
                      style: TextStyle(
                        fontSize: 24.0,
                        color:
                            exp > 15 ? colorScheme.primary : colorScheme.error,
                      ),
                    )
                  : const SizedBox(),
            ],
          ),
          Text(
            hasPlan
                ? t.home.subCard.expiredText(
                    status: exp < 0
                        ? t.home.subCard.expired
                        : t.home.subCard.willExpire,
                    date: expAt.toString().split(' ')[0],
                  )
                : '',
            style: TextStyle(
                fontSize: textTheme.bodySmall?.fontSize,
                color: colorScheme.secondary),
          ),
        ],
      ),
    ),
  );
}

Widget buildSubFlowCard(
    BuildContext context, Subscribe sub, Map<String, double> flowData) {
  final ThemeData theme = Theme.of(context);
  final ColorScheme colorScheme = theme.colorScheme;
  final TextTheme textTheme = theme.textTheme;
  final rF = flowData['remainFlow']!;
  final uP = flowData['usedPercent'];
  return Card(
    elevation: 0.0,
    color: theme.colorScheme.onPrimary,
    child: Padding(
      padding: const EdgeInsets.all(14.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Row(
          //   mainAxisAlignment: MainAxisAlignment.start,
          //   children: [
          //     // const Icon(Icons.forest_outlined),
          //     // const SizedBox(width: 8.0),

          //     const Spacer(),
          //     IconButton(
          //       icon: const Icon(Icons.more_vert),
          //       onPressed: () {},
          //     ),
          //   ],
          // ),
          Text(
            t.home.subCard.remainingTraffic,
            style: TextStyle(
              fontSize: textTheme.titleMedium?.fontSize,
              fontWeight: FontWeight.w500,
            ),
          ),

          const SizedBox(height: 4.0),
          Row(
            mainAxisAlignment: MainAxisAlignment.start,
            // crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                rF.toStringAsFixed(2),
                style: TextStyle(
                  fontSize: 36.0,
                  fontWeight: FontWeight.normal,
                  color: (uP ?? 0) < 80 ? Colors.amber[600] : colorScheme.error,
                ),
              ),
              const SizedBox(width: 4.0),
              Text(
                'GB',
                style: TextStyle(
                  fontSize: 24.0,
                  color: (uP ?? 0) < 80 ? Colors.amber[600] : colorScheme.error,
                ),
              ),
            ],
          ),
          Text(
            (sub.resetDay != null && sub.resetDay! > 0)
                ? t.home.subCard.trafficResetText(days: sub.resetDay!)
                : t.home.subCard.pleaseRecharge,
            style: TextStyle(
                fontSize: textTheme.bodySmall?.fontSize,
                color: colorScheme.secondary),
          ),
          // Row(
          //   mainAxisAlignment: MainAxisAlignment.spaceBetween,
          //   children: [
          //     // _buildDataUsageColumn('套餐流量', '10.00G', Colors.green),
          //     // _buildDataUsageColumn('已用上行', '0.00G', Colors.brown),
          //     // _buildDataUsageColumn('已用下行', '0.00G', Colors.brown),
          //     // _buildDataUsageColumn('剩余流量',
          //     //     flowData['remainFlow']!.toStringAsFixed(2), Colors.green),
          //   ],
          // ),
        ],
      ),
    ),
  );
}

Widget buildDataUsageColumn(String title, String value, Color valueColor) {
  return Column(
    children: [
      Text(
        value,
        style: TextStyle(
          fontSize: 18.0,
          fontWeight: FontWeight.bold,
          color: valueColor,
        ),
      ),
      const SizedBox(height: 4.0),
      Text(
        title,
        style: TextStyle(
          fontSize: 14.0,
          color: Colors.grey[700],
        ),
      ),
    ],
  );
}
