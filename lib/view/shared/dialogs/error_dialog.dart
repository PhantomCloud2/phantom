import 'package:material_ui/material_ui.dart';
import 'package:phantom/config/brand_config.dart';
import 'package:phantom/core/theme/tokens.dart';
import 'package:phantom/gen/translations.g.dart';
import 'package:phantom/view/nano/widgets/nano_status_dialog.dart';
import 'package:phantom/view/shared/presentation/errors.dart';

/// 统一的轻量错误提示弹窗（Nano 品牌自动使用紫白光环卡片弹窗，Phantom 保持原生 Material 样式）
Future<void> showErrorDialog(
  BuildContext context, {
  String? title,
  dynamic error,
  String? message,
  bool useRootNavigator = false,
}) {
  final resolvedTitle = title ?? t.general.error;
  final contentText = message ?? describeError(error);
  final isNano =
      BrandConfig.current is NanoBrandConfig || PhantomTokens.of(context).isNano;

  if (isNano) {
    return NanoStatusAlertDialog.show(
      context: context,
      icon: Icons.error_outline_rounded,
      title: resolvedTitle,
      message: contentText,
      confirmText: t.general.confirm,
      isDestructive: true,
      useRootNavigator: useRootNavigator,
    );
  }

  return showDialog<void>(
    context: context,
    useRootNavigator: useRootNavigator,
    builder: (BuildContext ctx) {
      return AlertDialog(
        title: Text(resolvedTitle),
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
