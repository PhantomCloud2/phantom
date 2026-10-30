import 'package:flutter/material.dart';
import 'package:phantom/view/shared/presentation/errors.dart';
import 'package:phantom/gen/translations.g.dart';

/// 统一的轻量错误提示弹窗
Future<void> showErrorDialog(
  BuildContext context, {
  String? title,
  dynamic error,
  String? message,
  bool useRootNavigator = false,
}) {
  final contentText = message ?? describeError(error);
  return showDialog<void>(
    context: context,
    useRootNavigator: useRootNavigator,
    builder: (BuildContext ctx) {
      return AlertDialog(
        title: Text(title ?? t.general.error),
        content: Text(contentText),
        actions: <Widget>[
          TextButton(
            child: Text(t.general.confirm),
            onPressed: () {
              Navigator.of(ctx).pop();
            },
          ),
        ],
      );
    },
  );
}
