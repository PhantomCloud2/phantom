import 'package:material_ui/material_ui.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:phantom/gen/translations.g.dart';
import 'package:phantom/state/providers.dart';
import 'package:phantom/view/nano/pages/my/invite/widget/invite_painters.dart';
import 'package:phantom/view/nano/pages/my/invite/widget/invite_theme.dart';

/// Nano 邀请模块通用半屏抽屉容器
/// 严格对齐《邀请好友 (1).html》中的 .sheet, .sp, .grab, .sbal 规范
class InviteSheetContainer extends ConsumerWidget {
  final String title;
  final double availableBalance;
  final Widget child;

  const InviteSheetContainer({
    super.key,
    required this.title,
    required this.availableBalance,
    required this.child,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = InviteThemeColors.of(context);
    final store = ref.watch(globalStoreProvider);
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final bottomSafe = MediaQuery.paddingOf(context).bottom;

    return Center(
      child: Container(
        constraints: const BoxConstraints(maxWidth: 480),
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        ),
        child: AnimatedPadding(
          duration: const Duration(milliseconds: 150),
          curve: Curves.easeOut,
          padding: EdgeInsets.only(bottom: bottomInset),
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(20, 10, 20, 20 + bottomSafe),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // 顶部滑块 .grab (40px x 4px, 圆角 4px, 居中)
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 14),
                    decoration: BoxDecoration(
                      color: colors.line,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),

                // 抽屉标题 .sp h3
                Text(
                  title,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: colors.ink,
                  ),
                ),

                // 佣金余额卡片 .sbal
                Container(
                  margin: const EdgeInsets.only(top: 16),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 14,
                  ),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [colors.soft, colors.surface],
                    ),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: colors.line, width: 1.0),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            t.invite.withdraw.yourBalanceWithoutColon,
                            style: TextStyle(
                              fontSize: 12,
                              color: colors.mute,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          const SizedBox(height: 2),
                          RichText(
                            text: TextSpan(
                              children: [
                                TextSpan(
                                  text: availableBalance.toStringAsFixed(2),
                                  style: TextStyle(
                                    fontSize: 28,
                                    fontWeight: FontWeight.w800,
                                    color: colors.brandDark,
                                    fontFeatures: const [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                                TextSpan(
                                  text:
                                      ' ${store.uC?.currencySymbol ?? '¥'}',
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                    color: colors.mute,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const RepaintBoundary(
                        child: CustomPaint(
                          size: Size(66, 46),
                          painter: CoinsPainter(),
                        ),
                      ),
                    ],
                  ),
                ),

                // 抽屉特定主体内容
                child,
              ],
            ),
          ),
        ),
      ),
    );
  }
}
