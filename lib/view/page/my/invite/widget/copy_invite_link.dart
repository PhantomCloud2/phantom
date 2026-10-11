import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:phantom/gen/translations.g.dart';
import 'package:phantom/store/providers.dart';
import 'package:phantom/types/invite.dart';
import 'package:phantom/services/apis/invite.dart';
import 'dart:async';

final inviteService = InviteService();

class CopyILButton extends ConsumerStatefulWidget {
  CopyILButton(
      {super.key,
      List<InviteCode>? inviteCode,
      required this.onInviteCodeCreated})
      : inviteCode = inviteCode ?? [];

  final List<InviteCode> inviteCode;
  final AsyncCallback onInviteCodeCreated;

  @override
  CopyILButtonState createState() => CopyILButtonState();
}

class CopyILButtonState extends ConsumerState<CopyILButton> {
  bool _isCopied = false;
  String _copyMessage = '';
  bool addLoading = false;
  Timer? _timer;

  Future<void> createInviteCode() async {
    try {
      setState(() {
        addLoading = true;
      });
      await inviteService.createInviteCode();
      await widget.onInviteCodeCreated();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.toString()),
          ),
        );
      }
    } finally {
      setState(() {
        addLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return FilledButton.icon(
      icon: addLoading
          ? null
          : Icon(_isCopied ? Icons.check_outlined : Icons.copy_all_outlined),
      onPressed: _copyToClipboard,
      style: FilledButton.styleFrom(
        backgroundColor: theme.colorScheme.tertiary,
      ),
      label: addLoading
          ? const SizedBox(
              width: 24,
              height: 24,
              child: CircularProgressIndicator(
                strokeWidth: 3,
                valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
              ),
            )
          : Text(_isCopied ? _copyMessage : t.invite.copyInviteLink),
    );
  }

  Future<void> _copyToClipboard() async {
    if (widget.inviteCode.isEmpty) await createInviteCode();
    final store = ref.read(globalStoreProvider);

    if (mounted) {
      // 复制到剪切板
      await Clipboard.setData(ClipboardData(
          text:
              '${store.owUrl}/auth/register?code=${widget.inviteCode[0].code}'));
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
