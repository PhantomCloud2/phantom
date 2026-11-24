import 'package:material_ui/material_ui.dart';
import 'package:phantom/gen/translations.g.dart';
import 'package:phantom/models/ticket.dart';

/// 工单优先级 UI 展示扩展
extension TicketLevelUI on TicketLevel {
  String get label {
    switch (this) {
      case TicketLevel.low:
        return t.ticket.level.low;
      case TicketLevel.medium:
        return t.ticket.level.medium;
      case TicketLevel.high:
        return t.ticket.level.high;
      case TicketLevel.unknown:
        return t.ticket.level.unknown;
    }
  }

  Color get color {
    switch (this) {
      case TicketLevel.low:
        return Colors.blue;
      case TicketLevel.medium:
        return Colors.orange;
      case TicketLevel.high:
        return Colors.red;
      case TicketLevel.unknown:
        return Colors.grey;
    }
  }
}

/// 弹出关闭工单确认对话框，返回用户是否确认
Future<bool?> showCloseTicketConfirmDialog(BuildContext context) {
  return showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(t.general.warn),
      content: Text(t.ticket.detail.closeConfirmContent),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: Text(t.general.cancel),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context, true),
          child: Text(t.general.confirm),
        ),
      ],
    ),
  );
}
