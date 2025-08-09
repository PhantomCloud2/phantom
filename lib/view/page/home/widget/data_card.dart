import 'package:flutter/material.dart';

Widget buildDataItem(BuildContext context, String title, String value,
    IconData icon, Color color,
    [Function()? onTap]) {
  return Container(
      padding: const EdgeInsets.all(0),
      // decoration: BoxDecoration(
      //   color: color.withOpacity(0.1),
      //   borderRadius: BorderRadius.circular(10),
      //   border: Border.all(color: color.withOpacity(0.2)),
      // ),
      child: InkWell(
        onTap: onTap,
        child: Column(
          children: [
            Icon(icon, color: color, size: 30),
            const SizedBox(height: 4),
            Text(
              value,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: color,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              title,
              style: TextStyle(
                fontSize: 12,
                color: Theme.of(context).colorScheme.onSurface.withOpacity(0.7),
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ));
}
