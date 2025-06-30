import 'package:flutter/material.dart';
import 'package:phantom/singbox/model/singbox_stats.dart';
import 'package:phantom/data/settings.dart';
import 'package:slide_switcher/slide_switcher.dart';

Widget buildStatsFrame(SingboxStats stats, BuildContext context) {
  return Column(
    children: [
      Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [
        Expanded(
          child: buildStatCard(
              context, Icons.upload, Colors.blue, '上传', stats.formattedUplink),
        ),
        Expanded(
          child: buildStatCard(context, Icons.download, Colors.green, '下载',
              stats.formattedDownlink),
        ),
      ]),
      Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [
        Expanded(
          child: buildStatCard(context, Icons.arrow_upward, Colors.orange,
              '总上传', stats.formattedUplinkTotal),
        ),
        Expanded(
          child: buildStatCard(context, Icons.arrow_downward, Colors.purple,
              '总下载', stats.formattedDownlinkTotal),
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
  int selectedIndex = AppSettings.isGlobalMode.value ? 1 : 0;
  return SlideSwitcher(
    onSelect: (i) {
      setState(() {
        selectedIndex = i;
        AppSettings.isGlobalMode.value = (i == 1);
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(i == 1 ? '已切换至全局模式' : '已切换至智能模式'),
          duration: const Duration(seconds: 2),
        ),
      );
    },
    initialIndex: selectedIndex,
    containerHeight: 50,
    containerWight: 200,
    slidersColors: [
      theme.colorScheme.primary,
    ],
    containerColor: theme.colorScheme.surfaceContainer,
    indents: 6.0,
    children: [
      TextButton.icon(
        onPressed: null,
        icon: Icon(Icons.webhook,
            color: AppSettings.isGlobalMode.value
                ? Colors.black
                : theme.colorScheme.onPrimary),
        label: Text(
          '智能',
          style: TextStyle(
            color: AppSettings.isGlobalMode.value
                ? Colors.black
                : theme.colorScheme.onPrimary,
          ),
        ),
      ),
      TextButton.icon(
        onPressed: null,
        icon: Icon(Icons.public,
            color: AppSettings.isGlobalMode.value
                ? theme.colorScheme.onPrimary
                : Colors.black),
        label: Text(
          '全局',
          style: TextStyle(
            color: AppSettings.isGlobalMode.value
                ? theme.colorScheme.onPrimary
                : Colors.black,
          ),
        ),
      )
    ],
  );
}
