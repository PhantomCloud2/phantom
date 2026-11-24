import 'package:phantom/view/shared/presentation/errors.dart';
import 'package:material_ui/material_ui.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:phantom/gen/translations.g.dart';
import 'package:phantom/state/invites.dart';
import 'package:phantom/models/invite.dart';
import 'package:phantom/view/phantom/pages/my/invite/my_.dart';
import 'package:phantom/view/phantom/pages/my/invite/stat.dart';
import 'package:phantom/view/phantom/pages/my/invite/widget/copy_action_button.dart';

class InvitePage extends ConsumerStatefulWidget {
  const InvitePage({super.key});

  @override
  ConsumerState<InvitePage> createState() => _InvitePageState();
}

class _InvitePageState extends ConsumerState<InvitePage> {
  InviteController get _controller => ref.read(inviteControllerProvider);
  List<InviteCode> get codes => _controller.state.data?.codes ?? [];
  List<int> get stat => _controller.state.data?.stat ?? [];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        fetchData();
      }
    });
  }

  Future<void> fetchData() async {
    try {
      await _controller.refresh();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(describeError(e))));
      }
    }
  }

  Future<String?> _getInviteCode() => _controller.inviteCode();
  Future<String?> _getInviteLink() => _controller.inviteLink();
  Future<String?> _getDownloadLink() => _controller.downloadLink();

  @override
  Widget build(BuildContext context) {
    ref.watch(inviteControllerProvider);
    final ThemeData theme = Theme.of(context);
    final ColorScheme color = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(title: Text(t.invite.pageTitle)),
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
                    color: color.primary.withValues(alpha: 0.15), // 阴影颜色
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
                      color: theme.textTheme.bodyMedium?.color?.withValues(
                        alpha: 0.7,
                      ),
                    ), // 设置字透明度
                    children: [
                      TextSpan(text: t.invite.description),
                      const TextSpan(text: ' '),
                      TextSpan(
                        text: '${stat.commissionRatePercent}%',
                        style: TextStyle(color: color.error),
                      ),
                      TextSpan(text: t.invite.commissionRate),
                    ],
                  ),
                  textAlign: TextAlign.center, // 文本居中
                ),
              ],
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: CopyActionButton(
                label: t.invite.copyInviteCode,
                icon: Icons.copy_all_outlined,
                onGetText: _getInviteCode,
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: CopyActionButton(
                label: t.invite.copyInviteLink,
                icon: Icons.copy_all_outlined,
                backgroundColor: color.tertiary,
                onGetText: _getInviteLink,
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: CopyActionButton(
                label: t.invite.copyDownloadLink,
                icon: Icons.play_for_work,
                backgroundColor: color.secondary,
                onGetText: _getDownloadLink,
              ),
            ),

            const SizedBox(height: 8),
            const MyCB(),
            const SizedBox(height: 8),
            Stat(stat: stat),
          ],
        ),
      ),
    );
  }
}
