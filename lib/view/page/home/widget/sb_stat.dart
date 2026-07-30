import 'package:flutter/material.dart';
import 'package:phantom/gen/translations.g.dart';
import 'package:phantom/singbox/model/singbox_stats.dart';
import 'package:phantom/data/settings.dart';
import 'package:custom_sliding_segmented_control/custom_sliding_segmented_control.dart';

Widget buildStatsFrame(SingboxStats stats, BuildContext context) {
  return Column(
    children: [
      Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [
        Expanded(
          child: buildStatCard(
              context, Icons.upload, Colors.blue, t.general.upload, stats.formattedUplink),
        ),
        Expanded(
          child: buildStatCard(context, Icons.download, Colors.green, t.general.download,
              stats.formattedDownlink),
        ),
      ]),
      Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [
        Expanded(
          child: buildStatCard(context, Icons.arrow_upward, Colors.orange,
              t.general.totalUpload, stats.formattedUplinkTotal),
        ),
        Expanded(
          child: buildStatCard(context, Icons.arrow_downward, Colors.purple,
              t.general.totalDownload, stats.formattedDownlinkTotal),
        ),
      ]),
    ],
  );
}

Widget buildStatCard(BuildContext context, IconData icon, Color color,
    String label, String value) {
  return Card(
      elevation: 0,
      margin: const EdgeInsets.all(8),
      child: Padding(
          padding: const EdgeInsets.all(8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 4, 4, 8),
                child: Row(
                  children: [
                    Text(label, style: Theme.of(context).textTheme.bodySmall),
                  ],
                ),
              ),
              Row(
                children: [
                  Icon(
                    icon,
                    color: color,
                    size: 26,
                  ),
                  const Spacer(),
                  Text(value.toString(),
                      style: Theme.of(context).textTheme.titleMedium),
                ],
              )
            ],
          )));
}

Widget buildToggleModeTabs(
  BuildContext context,
  Function setState,
) {
  final ThemeData theme = Theme.of(context);
  return CustomSlidingSegmentedControl(
    onValueChanged: (i) {
      setState(() {
        AppSettings.isGlobalMode.value = (i == 1);
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(t.toggleMode
              .msg(mode: i == 1 ? t.toggleMode.global : t.toggleMode.mixed)),
          duration: const Duration(seconds: 2),
        ),
      );
    },
    decoration: BoxDecoration(
      color: theme.colorScheme.onPrimary,
      borderRadius: BorderRadius.circular(28),
    ),
    thumbDecoration: BoxDecoration(
      color: theme.colorScheme.primary,
      borderRadius: BorderRadius.circular(20),
    ),
    padding: 4.0,
    innerPadding: const EdgeInsets.all(6),
    duration: const Duration(milliseconds: 300),
    curve: Curves.easeInToLinear,
    initialValue: AppSettings.isGlobalMode.value ? 1 : 0,
    children: {
      0: TextButton.icon(
        onPressed: null,
        icon: Icon(Icons.webhook,
            color: AppSettings.isGlobalMode.value
                ? Colors.black
                : theme.colorScheme.onPrimary),
        label: Text(
          t.toggleMode.mixed,
          style: TextStyle(
            color: AppSettings.isGlobalMode.value
                ? Colors.black
                : theme.colorScheme.onPrimary,
          ),
        ),
      ),
      1: TextButton.icon(
        onPressed: null,
        icon: Icon(Icons.public,
            color: AppSettings.isGlobalMode.value
                ? theme.colorScheme.onPrimary
                : Colors.black),
        label: Text(
          t.toggleMode.global,
          style: TextStyle(
            color: AppSettings.isGlobalMode.value
                ? theme.colorScheme.onPrimary
                : Colors.black,
          ),
        ),
      )
    },
  );
}
