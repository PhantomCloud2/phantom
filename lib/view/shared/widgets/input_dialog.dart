import 'dart:async';
import 'package:phantom/view/shared/dialogs/error_dialog.dart';
import 'package:material_ui/material_ui.dart';
import 'package:phantom/gen/translations.g.dart';

/// 可复用的输入对话框组件
class InputDialog {
  /// 显示输入对话框
  ///
  /// [context] - 上下文
  /// [title] - 对话框标题
  /// [hintText] - 输入框提示文本
  /// [initialValue] - 初始值
  /// [keyboardType] - 键盘类型
  /// [onReset] - 重置按钮回调
  /// [onConfirm] - 确认按钮回调，返回输入的值
  /// [useRootNavigator] - 是否使用根导航器
  /// [showResetButton] - 是否显示重置按钮
  /// [descText] - 输入框下边文字
  static Future<String?> show({
    required BuildContext context,
    required String title,
    String? hintText,
    String? initialValue,
    TextInputType? keyboardType,
    FutureOr<String> Function()? onReset,
    FutureOr<void> Function(String)? onConfirm,
    bool useRootNavigator = false,
    bool showResetButton = true,
    String? descText,
  }) {
    return showDialog<String>(
      context: context,
      useRootNavigator: useRootNavigator,
      builder: (BuildContext context) {
        return _InputDialogWidget(
          title: title,
          hintText: hintText,
          initialValue: initialValue,
          keyboardType: keyboardType,
          onReset: onReset,
          onConfirm: onConfirm,
          showResetButton: showResetButton,
          descText: descText,
        );
      },
    );
  }
}

class _InputDialogWidget extends StatefulWidget {
  final String title;
  final String? hintText;
  final String? initialValue;
  final TextInputType? keyboardType;
  final FutureOr<String> Function()? onReset;
  final FutureOr<void> Function(String)? onConfirm;
  final bool showResetButton;
  final String? descText;

  const _InputDialogWidget({
    required this.title,
    this.hintText,
    this.initialValue,
    this.keyboardType,
    this.onReset,
    this.onConfirm,
    this.showResetButton = true,
    this.descText,
  });

  @override
  State<_InputDialogWidget> createState() => _InputDialogWidgetState();
}

class _InputDialogWidgetState extends State<_InputDialogWidget> {
  late TextEditingController _controller;
  String _inputValue = '';

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialValue ?? '');
    _inputValue = widget.initialValue ?? '';
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  bool _busy = false;
  Future<void> _handleReset() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final value = await widget.onReset?.call() ?? widget.initialValue ?? '';
      if (!mounted) return;
      setState(() {
        _controller.text = value;
        _inputValue = value;
      });
    } catch (error) {
      if (mounted) showErrorDialog(context, error: error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _handleConfirm() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await widget.onConfirm?.call(_inputValue);
      if (mounted) Navigator.of(context).pop(_inputValue);
    } catch (error) {
      if (mounted) showErrorDialog(context, error: error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      title: Text(
        widget.title,
        style: Theme.of(
          context,
        ).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w600),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            controller: _controller,
            onChanged: (value) {
              setState(() {
                _inputValue = value;
              });
            },
            decoration: InputDecoration(
              hintText: widget.hintText,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            keyboardType: widget.keyboardType,
          ),
          if (widget.descText != null) ...[
            const SizedBox(height: 8),
            Text(widget.descText!),
          ],
        ],
      ),
      actions: [
        if (widget.showResetButton)
          TextButton(
            onPressed: _busy ? null : _handleReset,
            style: TextButton.styleFrom(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: Text(t.general.reset),
          ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          style: TextButton.styleFrom(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          child: Text(t.general.cancel),
        ),
        FilledButton(
          onPressed: _busy ? null : _handleConfirm,
          style: FilledButton.styleFrom(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          child: Text(t.general.confirm),
        ),
      ],
    );
  }
}
