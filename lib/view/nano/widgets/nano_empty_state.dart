import 'package:material_ui/material_ui.dart';
import 'package:phantom/view/nano/theme/nano_theme.dart';

/// Nano 专属优雅紫白空状态组件
class NanoEmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? subtitle;
  final Widget? action;
  final EdgeInsetsGeometry padding;

  const NanoEmptyState({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.action,
    this.padding = const EdgeInsets.symmetric(horizontal: 24, vertical: 48),
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: padding,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            // ── 淡紫柔光球形底盘与线性图标 ──
            Container(
              width: 88,
              height: 88,
              decoration: BoxDecoration(
                color: NanoColors.lightPurple,
                shape: BoxShape.circle,
                border: Border.all(
                  color: const Color(0xFFE6E1FA),
                  width: 1.5,
                ),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x146F32E8),
                    blurRadius: 20,
                    offset: Offset(0, 8),
                  ),
                ],
              ),
              child: Icon(
                icon,
                size: 40,
                color: NanoColors.primaryPurple,
              ),
            ),
            const SizedBox(height: 20),

            // ── 主标题 ──
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: NanoColors.textPrimary,
              ),
            ),

            // ── 副标题 ──
            if (subtitle != null && subtitle!.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                subtitle!,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 13,
                  color: NanoColors.textSecondary,
                  height: 1.4,
                ),
              ),
            ],

            // ── 可选操作按钮 ──
            if (action != null) ...[
              const SizedBox(height: 24),
              action!,
            ],
          ],
        ),
      ),
    );
  }
}
