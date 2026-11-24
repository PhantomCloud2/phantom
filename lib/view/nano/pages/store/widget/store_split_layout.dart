import 'package:material_ui/material_ui.dart';

/// 商城三步流程（选购 / 确认订单 / 收银台）进入 PC 双栏的内容区最小宽度。
/// 默认 900×630 窗口扣除 240px 侧栏后内容区为 660px，因此默认窗口即走双栏。
const double kNanoStoreSplitBreakpoint = 640;

bool nanoStoreUseSplit(double availableWidth) =>
    availableWidth >= kNanoStoreSplitBreakpoint;

/// PC 宽屏「左主右辅」双栏容器：
/// - 左栏（默认 flex 1，对等 50%）独立滚动，放置选择 / 填写类内容；
/// - 右栏（默认 flex 1，对等 50%）上方可滚动展示详情 / 账单，底部 [footer]（结账按钮）始终固定可见。
class NanoStoreSplitLayout extends StatelessWidget {
  const NanoStoreSplitLayout({
    super.key,
    required this.availableWidth,
    required this.bottomPadding,
    required this.left,
    required this.right,
    this.footer,
    this.header,
    this.leftTopInset = 0,
    this.leftFlex = 1,
    this.rightFlex = 1,
    this.columnGap,
  });

  final double availableWidth;
  final double bottomPadding;
  final List<Widget> left;
  final List<Widget> right;
  final Widget? footer;

  /// 横跨双栏的顶部内容（如在用套餐提示条）
  final Widget? header;

  /// 补齐左右栏首个卡片 margin 不一致造成的顶部错位
  final double leftTopInset;

  /// 左栏 flex 权重（默认 1，对等 50%）
  final int leftFlex;

  /// 右栏 flex 权重（默认 1，对等 50%）
  final int rightFlex;

  /// 左右双栏之间的间距（若未指定，宽屏默认 32.0，窄屏默认 24.0）
  final double? columnGap;

  /// 滚动视口左右预留，避免卡片投影被 ListView 裁切
  static const double _shadowInset = 6;

  @override
  Widget build(BuildContext context) {
    final isWideWindow = availableWidth >= 860;
    final outerPadding = isWideWindow ? 24.0 : 16.0;
    final gap = columnGap ?? (isWideWindow ? 32.0 : 24.0);

    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 980),
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            outerPadding - _shadowInset,
            8,
            outerPadding - _shadowInset,
            0,
          ),
          child: Column(
            children: [
              if (header != null)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: _shadowInset),
                  child: header,
                ),
              Expanded(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      flex: leftFlex,
                      child: ListView(
                        padding: EdgeInsets.fromLTRB(
                          _shadowInset,
                          leftTopInset,
                          _shadowInset,
                          bottomPadding,
                        ),
                        children: left,
                      ),
                    ),
                    SizedBox(width: gap - _shadowInset * 2),
                    Expanded(
                      flex: rightFlex,
                      child: Column(
                        children: [
                          Expanded(
                            child: ListView(
                              padding: const EdgeInsets.symmetric(
                                horizontal: _shadowInset,
                              ),
                              children: right,
                            ),
                          ),
                          if (footer != null)
                            Padding(
                              padding: EdgeInsets.fromLTRB(
                                _shadowInset,
                                14,
                                _shadowInset,
                                bottomPadding,
                              ),
                              child: footer,
                            )
                          else
                            SizedBox(height: bottomPadding),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
