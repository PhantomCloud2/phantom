import 'package:flutter/material.dart';
import 'package:phantom/gen/translations.g.dart';
import 'package:phantom/services/apis/invite.dart';
import 'package:phantom/types/invite.dart';
import 'package:phantom/view/page/my/invite/my_.dart';
import 'package:phantom/view/page/my/invite/stat.dart';
import 'package:phantom/view/page/my/invite/widget/copy_code.dart';
import 'package:phantom/view/page/my/invite/widget/copy_dl_link.dart';
import 'package:phantom/view/page/my/invite/widget/copy_invite_link.dart';

final inviteService = InviteService();

class InvitePage extends StatefulWidget {
  const InvitePage({super.key});

  @override
  State<InvitePage> createState() => _InvitePageState();
}

class _InvitePageState extends State<InvitePage> {
  List<InviteCode> codes = [];
  List<int> stat = [];

  @override
  void initState() {
    super.initState();
    fetchData();
  }

  Future<void> fetchData() async {
    try {
      final res = await inviteService.getInviteCodeList();
      setState(() {
        codes = res.data.codes;
        stat = res.data.stat;
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.toString()),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme color = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: Text(t.invite.pageTitle),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.center, // 水平居中
          children: [
            Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(50),
                boxShadow: [
                  BoxShadow(
                    color: color.primary.withOpacity(0.15), // 阴影颜色
                    spreadRadius: 0.3, // 扩散半径
                    blurRadius: 20, // 模糊半径
                  ),
                ],
              ),
              child: Padding(
                padding: const EdgeInsets.all(8.0),
                child: Icon(
                  Icons.savings_outlined,
                  size: 80,
                  color: color.primary,
                ),
              ),
            ),
            // Text('邀请好友', style: theme.textTheme.headlineMedium),
            Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                RichText(
                  text: TextSpan(
                    style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.textTheme.bodyMedium?.color
                            ?.withOpacity(0.7)), // 设置字透明度
                    children: [
                      TextSpan(
                        text: t.invite.description,
                      ),
                      const TextSpan(
                        text: ' ',
                      ),
                      TextSpan(
                        text: '${stat.isNotEmpty ? stat[3] : 0}%',
                        style: TextStyle(color: color.error),
                      ),
                      TextSpan(
                        text: t.invite.commissionRate,
                      ),
                    ],
                  ),
                  textAlign: TextAlign.center, // 文本居中
                ),
              ],
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: CopyCodeButton(
                inviteCode: codes,
                onInviteCodeCreated: fetchData,
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: CopyILButton(
                inviteCode: codes,
                onInviteCodeCreated: fetchData,
              ),
            ),
            const SizedBox(height: 8),
            const SizedBox(
              width: double.infinity,
              child: CopyDlLinkButton(),
            ),

            // CodeList(
            //   inviteCode: codes,
            //   onInviteCodeCreated: fetchData,
            // ),
            const SizedBox(height: 8),
            MyCB(stat: stat),
            const SizedBox(height: 8),
            Stat(stat: stat)
          ],
        ),
      ),
    );
  }
}
