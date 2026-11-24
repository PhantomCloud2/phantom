import 'package:phantom/view/shared/presentation/errors.dart';
import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:phantom/gen/translations.g.dart';

class CopyActionButton extends StatefulWidget {
  const CopyActionButton({
    super.key,
    required this.label,
    required this.icon,
    this.backgroundColor,
    required this.onGetText,
  });

  final String label;
  final IconData icon;
  final Color? backgroundColor;
  final Future<String?> Function() onGetText;

  @override
  State<CopyActionButton> createState() => _CopyActionButtonState();
}

class _CopyActionButtonState extends State<CopyActionButton> {
  bool _isCopied = false;
  bool _isLoading = false;
  Timer? _timer;

  Future<void> _handlePress() async {
    if (_isLoading) return;
    try {
      setState(() => _isLoading = true);
      final text = await widget.onGetText();
      if (!mounted) return;
      if (text != null && text.isNotEmpty) {
        await Clipboard.setData(ClipboardData(text: text));
        if (!mounted) return;
        setState(() {
          _isCopied = true;
        });
        _timer?.cancel();
        _timer = Timer(const Duration(seconds: 3), () {
          if (mounted) {
            setState(() {
              _isCopied = false;
            });
          }
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(describeError(e))));
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FilledButton.icon(
      icon: _isLoading
          ? null
          : Icon(_isCopied ? Icons.check_outlined : widget.icon),
      onPressed: _isLoading ? null : _handlePress,
      style: widget.backgroundColor != null
          ? FilledButton.styleFrom(backgroundColor: widget.backgroundColor)
          : null,
      label: _isLoading
          ? const SizedBox(
              width: 24,
              height: 24,
              child: CircularProgressIndicator(
                strokeWidth: 3,
                valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
              ),
            )
          : Text(_isCopied ? t.general.copy.suc : widget.label),
    );
  }
}
