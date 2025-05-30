import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class CopyButton extends StatefulWidget {
  final String text;
  final bool isFilled;
  final String btnText;

  const CopyButton(
      {required this.text,
      this.isFilled = false,
      this.btnText = '复制',
      super.key});

  @override
  CopyButtonState createState() => CopyButtonState();
}

class CopyButtonState extends State<CopyButton> {
  bool _isCopied = false;
  String _copyMessage = '';

  @override
  Widget build(BuildContext context) {
    final button = widget.isFilled
        ? FilledButton.icon(
            icon: Icon(_isCopied ? Icons.check_outlined : Icons.copy),
            onPressed: _copyToClipboard,
            label: Text(_isCopied ? _copyMessage : widget.btnText),
          )
        : TextButton.icon(
            icon: Icon(_isCopied ? Icons.check_outlined : Icons.copy),
            onPressed: _copyToClipboard,
            label: Text(_isCopied ? _copyMessage : widget.btnText),
          );

    return button;
  }

  Future<void> _copyToClipboard() async {
    // 复制到剪切板
    await Clipboard.setData(ClipboardData(text: widget.text));
    // 更新状态为成功
    setState(() {
      _isCopied = true;
      _copyMessage = '复制成功';
    });
    // 三秒后还原
    await Future.delayed(const Duration(seconds: 3));
    setState(() {
      _isCopied = false;
      _copyMessage = '';
    });
  }
}
