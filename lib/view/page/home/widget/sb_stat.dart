import 'package:flutter/material.dart';
import 'package:phantom/singbox/model/singbox_stats.dart';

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
