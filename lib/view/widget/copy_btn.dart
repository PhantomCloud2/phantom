import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:phantom/gen/translations.g.dart';

class CopyButton extends StatefulWidget {
  final String text;
  final bool isFilled;
  final String? btnText;

  const CopyButton(
      {required this.text,
      this.isFilled = false,
      this.btnText,
      super.key});

  @override
  CopyButtonState createState() => CopyButtonState();
}

class CopyButtonState extends State<CopyButton> {
  bool _isCopied = false;
  String _copyMessage = '';

  @override
  Widget build(BuildContext context) {
    final buttonText = widget.btnText ?? t.general.copy.name;
    final button = widget.isFilled
        ? FilledButton.icon(
            icon: Icon(_isCopied ? Icons.check_outlined : Icons.copy),
            onPressed: _copyToClipboard,
            label: Text(_isCopied ? _copyMessage : buttonText),
          )
        : TextButton.icon(
            icon: Icon(_isCopied ? Icons.check_outlined : Icons.copy),
            onPressed: _copyToClipboard,
            label: Text(_isCopied ? _copyMessage : buttonText),
          );

    return button;
  }

  Future<void> _copyToClipboard() async {
    // 复制到剪切板
    await Clipboard.setData(ClipboardData(text: widget.text));
    // 更新状态为成功
    setState(() {
      _isCopied = true;
      _copyMessage = t.general.copy.suc;
    });
    // 三秒后还原
    await Future.delayed(const Duration(seconds: 3));
    if (mounted) {
      setState(() {
        _isCopied = false;
        _copyMessage = '';
      });
    }
  }
}
