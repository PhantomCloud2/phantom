import 'package:material_ui/material_ui.dart';

/// 订单及支付详情通用键值信息展示行
class OrderItemRow extends StatelessWidget {
  final String label;
  final String value;
  final Color? color;

  const OrderItemRow({
    super.key,
    required this.label,
    required this.value,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        Text(
          label,
          style: const TextStyle(fontWeight: FontWeight.w500),
        ),
        const Spacer(),
        Text(
          value,
          style: TextStyle(color: color ?? theme.colorScheme.outline),
        ),
      ],
    );
  }
}
