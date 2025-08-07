import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:phantom/gen/translations.g.dart';
import 'package:phantom/store/index.dart';
import 'package:provider/provider.dart';
import 'dart:io';
import 'dart:async';

class CopyDlLinkButton extends StatefulWidget {
  const CopyDlLinkButton({
    super.key,
  });

  @override
  CopyDlLinkButtonState createState() => CopyDlLinkButtonState();
}

class CopyDlLinkButtonState extends State<CopyDlLinkButton> {
  bool _isCopied = false;
  String _copyMessage = '';
  Timer? _timer;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);

    return FilledButton.icon(
      icon: Icon(_isCopied ? Icons.check_outlined : Icons.play_for_work),
      onPressed: _copyToClipboard,
      style: FilledButton.styleFrom(
        backgroundColor: theme.colorScheme.secondary,
      ),
      label: Text(_isCopied ? _copyMessage : t.invite.copyDownloadLink),
    );
  }

  Future<void> _copyToClipboard() async {
    String? downloadLink;
    final GlobalStore store = Provider.of<GlobalStore>(context, listen: false);

    // 判断当前系统并获取相应的下载链接
    // if (Platform.isWindows) {
    //   downloadLink = store.v?.windowsDownloadUrl;
    // } else if (Platform.isMacOS) {
    //   downloadLink = store.v?.macosDownloadUrl;
    // } else if (Platform.isAndroid) {
    //   downloadLink = store.v?.androidDownloadUrl;
    // }

    // 检查下载链接是否有效
    if (downloadLink == null) {
      showDialog(
        context: context,
        builder: (BuildContext context) {
          return AlertDialog(
            title: Text(t.general.error),
            content: Text(t.invite.downloadLinkFailed),
            actions: <Widget>[
              TextButton(
                child: Text(t.general.confirm),
                onPressed: () {
                  Navigator.of(context).pop(); // 关闭弹窗
                },
              ),
            ],
          );
        },
      );
      return;
    }

    if (mounted) {
      // 复制到剪切板
      await Clipboard.setData(ClipboardData(text: downloadLink));
      // 更新状态为成功
      setState(() {
        _isCopied = true;
        _copyMessage = t.general.copy.suc;
      });
      // 三秒后还原
      _timer = Timer(const Duration(seconds: 3), () {
        if (mounted) {
          setState(() {
            _isCopied = false;
            _copyMessage = '';
          });
        }
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
}
