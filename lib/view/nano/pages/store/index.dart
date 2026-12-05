import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:phantom/core/theme/tokens.dart';
import 'package:phantom/gen/translations.g.dart';
import 'package:phantom/models/plan.dart';
import 'package:phantom/state/commerce.dart';
import 'package:phantom/state/providers.dart';
import 'package:phantom/view/nano/pages/store/widget/rules_sheet.dart';
import 'package:phantom/view/nano/pages/store/widget/store_split_layout.dart';
import 'package:phantom/view/nano/pages/store/widget/store_theme.dart';
import 'package:phantom/view/nano/widgets/nano_bottom_nav.dart';
import 'package:phantom/view/nano/widgets/nano_desktop_background.dart';
import 'package:phantom/view/nano/widgets/nano_empty_state.dart';
import 'package:phantom/view/nano/widgets/nano_snackbar.dart';
import 'package:phantom/view/shared/presentation/errors.dart';

/// Nano 订购中心首页（第一步：选择付费方式与套餐）
/// 深度自适应桌面端与移动端，动态计算真实折扣，精准展示年付/月付价格
class NanoStorePage extends ConsumerStatefulWidget {
  const NanoStorePage({super.key});

  @override
  ConsumerState<NanoStorePage> createState() => _NanoStorePageState();
}

class _NanoStorePageState extends ConsumerState<NanoStorePage> {
  String _cycle = 'year'; // 'year' | 'month'
  int _selectedIndex = 0;

  List<Plan> get _apiPlans =>
      ref.read(catalogControllerProvider).state.data ?? const [];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) fetchPlans();
    });
  }

  Future<void> fetchPlans() async {
    try {
      await ref.read(catalogControllerProvider).refresh();
      if (mounted && _apiPlans.isNotEmpty && _selectedIndex == 0) {
        final ariesIdx = _apiPlans.indexWhere(
          (p) => p.name.contains('白羊') || p.name.toLowerCase().contains('aries'),
        );
        if (ariesIdx != -1) {
          setState(() => _selectedIndex = ariesIdx);
        }
      }
    } catch (e) {
      if (mounted && _apiPlans.isNotEmpty) {
        showNanoSnackBar(context, describeError(e), isError: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final catalogState = ref.watch(catalogControllerProvider).state;
    final sub = ref.watch(globalStoreProvider.select((s) => s.sub));
    final currencySymbol = ref.watch(
      globalStoreProvider.select((s) => s.uC?.currencySymbol),
    );
    final cs = (currencySymbol != null && currencySymbol.isNotEmpty) ? currencySymbol : '¥';

    final st = NanoStoreTheme.of(context);
    final apiPlans = catalogState.data;
    final plans = apiPlans ?? const <Plan>[];
    if (_selectedIndex >= plans.length) {
      _selectedIndex = 0;
    }

    return Container(
      decoration: BoxDecoration(
        gradient: nanoPageGradient(context, st.pageBackground),
      ),
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          scrolledUnderElevation: 0,
          toolbarHeight: 62,
          centerTitle: false,
          titleSpacing: 16,
          title: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const NanoBrandLogo(size: 38, borderRadius: 12),
              const SizedBox(width: 10),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  NanoGradientText(
                    t.store.pageTitle,
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      letterSpacing: -0.2,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    t.store.nanoServiceCenter,
                    style: TextStyle(
                      fontSize: 12,
                      color: st.textSub,
                      fontWeight: FontWeight.normal,
                    ),
                  ),
                ],
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => showNanoStoreRulesSheet(context),
              style: TextButton.styleFrom(
                foregroundColor: st.primaryDeep,
                textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
              ),
              child: Text(t.store.rules),
            ),
            IconButton(
              tooltip: t.order.pageTitle,
              onPressed: () => context.push('/order'),
              icon: Icon(Icons.receipt_long_rounded, color: st.textSub),
            ),
            const SizedBox(width: 8),
          ],
        ),
        body: RefreshIndicator(
          color: st.primaryDeep,
          onRefresh: fetchPlans,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final tokens = PhantomTokens.of(context);
              final isWide = MediaQuery.sizeOf(context).width >= tokens.breakpointWide;
              final bottomPadding = isWide ? 32.0 : getFloatingBottomNavPadding(context, extra: 20.0);

              if (plans.isEmpty &&
                  (catalogState.loading ||
                      (apiPlans == null && catalogState.error == null))) {
                return Center(
                  child: CircularProgressIndicator(color: st.primaryDeep),
                );
              }

              if (plans.isEmpty && catalogState.error != null) {
                return _buildStatePlaceholder(
                  constraints: constraints,
                  bottomPadding: bottomPadding,
                  icon: Icons.wifi_off_rounded,
                  title: t.general.loadFailed,
                  subtitle: describeError(catalogState.error),
                  actionLabel: t.general.retry,
                  onAction: fetchPlans,
                );
              }

              if (plans.isEmpty) {
                return _buildStatePlaceholder(
                  constraints: constraints,
                  bottomPadding: bottomPadding,
                  icon: Icons.inventory_2_outlined,
                  title: t.store.emptyPlans,
                  subtitle: t.store.emptyPlansDesc,
                  actionLabel: t.store.refresh,
                  onAction: fetchPlans,
                );
              }

              final selectedPlan = plans[_selectedIndex];
              final selectedMeta = NanoPlanMeta.fromPlan(selectedPlan);
              final isYear = _cycle == 'year';
              final isSelectedSoldOut = selectedPlan.isSoldOutFor(currentPlanId: sub?.planId);
              final isSelectedRenew = !isSelectedSoldOut &&
                  sub?.planId != null &&
                  sub?.planId == selectedPlan.id &&
                  selectedPlan.renew == 1;

              final banner = (sub != null && sub.plan != null)
                  ? _buildUserBanner(st, sub)
                  : null;
              final pickerWidgets = _buildPlanPicker(
                st,
                plans,
                selectedMeta,
                isYear,
                cs,
                currentPlanId: sub?.planId,
              );
              final specCard = _buildSpecCard(
                st,
                selectedMeta,
                isYear,
                cs,
                isSoldOut: isSelectedSoldOut,
              );
              final ctaButton = _buildCtaButton(
                st,
                selectedPlan,
                selectedMeta,
                isYear,
                cs,
                isSoldOut: isSelectedSoldOut,
                isRenew: isSelectedRenew,
              );

              // PC 宽屏（内容区 ≥ 640px）：「左选右看」双栏，右侧规格随选择联动，结账按钮固定在右栏底部
              if (nanoStoreUseSplit(constraints.maxWidth)) {
                return NanoStoreSplitLayout(
                  availableWidth: constraints.maxWidth,
                  bottomPadding: bottomPadding,
                  header: banner,
                  left: pickerWidgets,
                  right: [
                    _buildSectionTitle(
                      st,
                      t.store.currentPlan.detailTitle(name: selectedMeta.name),
                    ),
                    specCard,
                  ],
                  footer: ctaButton,
                );
              }

              // 移动端 / 窄窗口：竖排单列
              return Align(
                alignment: Alignment.topCenter,
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: constraints.maxWidth >= 500 ? 460.0 : 440.0,
                  ),
                  child: ListView(
                    padding: EdgeInsets.fromLTRB(16, 8, 16, bottomPadding),
                    children: [
                      banner ?? const SizedBox(height: 4),
                      ...pickerWidgets,
                      _buildPlanDetailDivider(st, selectedMeta.name),
                      specCard,
                      const SizedBox(height: 18),
                      ctaButton,
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildStatePlaceholder({
    required BoxConstraints constraints,
    required double bottomPadding,
    required IconData icon,
    required String title,
    String? subtitle,
    required String actionLabel,
    required VoidCallback onAction,
  }) {
    return SingleChildScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: constraints.maxHeight),
        child: Padding(
          padding: EdgeInsets.only(bottom: bottomPadding),
          child: NanoEmptyState(
            icon: icon,
            title: title,
            subtitle: subtitle,
            action: NanoStoreRetryButton(
              label: actionLabel,
              onPressed: onAction,
            ),
          ),
        ),
      ),
    );
  }

  /// 左侧选择区：付费周期 + 套餐网格（单列 / 双栏共用）
  List<Widget> _buildPlanPicker(
    NanoStorePalette st,
    List<Plan> plans,
    NanoPlanMeta? selectedMeta,
    bool isYear,
    String cs, {
    int? currentPlanId,
  }) {
    return [
      _buildSectionTitle(st, t.store.steps.step1),
      _buildCycleSegment(st, selectedMeta, cs),
      _buildSectionTitle(st, t.store.steps.step2),
      _buildPlansGrid(st, plans, isYear, cs, currentPlanId: currentPlanId),
    ];
  }

  /// 分组标题（100% 对齐 HTML .label 规范：带紫粉色圆角小胶囊竖条）
  Widget _buildSectionTitle(NanoStorePalette st, String title) {
    return Padding(
      padding: const EdgeInsets.only(top: 18, bottom: 8),
      child: Row(
        children: [
          Container(
            width: 4,
            height: 14,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(2),
              gradient: const LinearGradient(
                colors: [Color(0xFF8E65F7), Color(0xFF7B70F6)],
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            title,
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
              color: st.primaryDeep,
            ),
          ),
        ],
      ),
    );
  }

  /// 套餐与规格之间的精致分割线（100% 对齐 HTML .dv：左右渐变线 + 45° 菱形星标）
  Widget _buildPlanDetailDivider(NanoStorePalette st, String planName) {
    return Padding(
      padding: const EdgeInsets.only(top: 18, bottom: 12),
      child: Row(
        children: [
          Expanded(
            child: Container(
              height: 1,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    Colors.transparent,
                    st.primary.withValues(alpha: 0.55),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Transform.rotate(
            angle: 0.785398, // 45°
            child: Container(
              width: 5,
              height: 5,
              decoration: BoxDecoration(
                color: st.primary,
                borderRadius: const BorderRadius.all(Radius.circular(0.8)),
              ),
            ),
          ),
          const SizedBox(width: 6),
          Text(
            t.store.currentPlan.detailTitle(name: planName),
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: st.textSub,
            ),
          ),
          const SizedBox(width: 6),
          Transform.rotate(
            angle: 0.785398,
            child: Container(
              width: 5,
              height: 5,
              decoration: BoxDecoration(
                color: st.primary,
                borderRadius: const BorderRadius.all(Radius.circular(0.8)),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Container(
              height: 1,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    st.primary.withValues(alpha: 0.55),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// 顶部老用户在用套餐提示条
  Widget _buildUserBanner(NanoStorePalette st, dynamic sub) {
    final planName = sub.plan?.name ?? t.store.currentPlan.defaultName;
    final remainingBytes = (sub.transferEnable ?? 0) - (sub.u ?? 0) - (sub.d ?? 0);
    final remainingGB = (remainingBytes / (1024 * 1024 * 1024)).clamp(0, 99999).toStringAsFixed(0);
    final resetPlan = sub.plan is Plan ? (sub.plan as Plan) : null;
    final canResetTraffic =
        resetPlan != null &&
        resetPlan.resetPrice != null &&
        resetPlan.resetPrice! > 0;

    return Container(
      margin: const EdgeInsets.only(bottom: 4),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            st.primarySoft,
            const Color(0x298E65F7), // rgba(142,101,247, 0.16)
          ],
        ),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: st.primaryLine, width: 1),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: RichText(
              text: TextSpan(
                style: TextStyle(fontSize: 13, color: st.text),
                children: [
                  TextSpan(text: t.store.currentPlan.using),
                  TextSpan(
                    text: planName,
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: st.primaryDeep,
                    ),
                  ),
                  TextSpan(text: t.store.currentPlan.remaining),
                  TextSpan(
                    text: '${remainingGB}GB',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: st.primaryDeep,
                    ),
                  ),
                ],
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
          if (canResetTraffic)
            InkWell(
              onTap: () {
                context.push(
                  '/create-order',
                  extra: {
                    'plan': resetPlan,
                    'cycle': 'month',
                    'reset': true,
                  },
                );
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                child: Text(
                  t.store.currentPlan.resetTraffic,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: st.primaryDeep,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  /// 周期切换分段器（按实际计算真实折扣，无折扣则不展示角标）
  Widget _buildCycleSegment(
    NanoStorePalette st,
    NanoPlanMeta? meta,
    String cs,
  ) {
    final isYear = _cycle == 'year';
    final discountChip = meta?.discountChipLabel;
    final save = meta?.yearlySavings ?? 0.0;
    final avgMonth = meta != null ? (meta.yearPrice / 12) : 0.0;

    return Column(
      children: [
        Container(
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: st.card,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: st.primaryLine, width: 1.5),
          ),
          child: Row(
            children: [
              Expanded(
                child: _buildSegItem(
                  st: st,
                  title: t.store.billing.month,
                  isSelected: !isYear,
                  onTap: () => setState(() => _cycle = 'month'),
                ),
              ),
              Container(
                width: 1,
                height: 24,
                color: st.primaryLine,
                margin: const EdgeInsets.symmetric(horizontal: 2),
              ),
              Expanded(
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    _buildSegItem(
                      st: st,
                      title: t.store.billing.year,
                      isSelected: isYear,
                      onTap: () => setState(() => _cycle = 'year'),
                    ),
                    if (discountChip != null)
                      Positioned(
                        top: -9,
                        right: 10,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                          decoration: BoxDecoration(
                            color: st.red,
                            borderRadius: const BorderRadius.only(
                              topLeft: Radius.circular(6),
                              topRight: Radius.circular(6),
                              bottomRight: Radius.circular(6),
                              bottomLeft: Radius.circular(2),
                            ),
                          ),
                          child: Text(
                            discountChip,
                            style: const TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Text(
          isYear
              ? (save > 0
                  ? t.store.billing.savePerMonth(
                      price: '$cs${avgMonth.toStringAsFixed(2)}',
                      save: '$cs${save.toStringAsFixed(2)}',
                    )
                  : t.store.billing.yearDesc)
              : t.store.billing.monthDesc,
          style: TextStyle(
            fontSize: 12,
            color: st.textSub,
          ),
          textAlign: TextAlign.center,
        ),
      ],
    );
  }

  Widget _buildSegItem({
    required NanoStorePalette st,
    required String title,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(11),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        height: 42,
        decoration: BoxDecoration(
          color: isSelected ? st.primarySoft : Colors.transparent,
          borderRadius: BorderRadius.circular(11),
          border: isSelected
              ? Border.all(color: st.primary, width: 1.5)
              : null,
        ),
        alignment: Alignment.center,
        child: Text(
          title,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: isSelected ? st.primaryDeep : st.textSub,
          ),
        ),
      ),
    );
  }

  /// 套餐 2x2 方卡网格（采用无损 Column + Row 弹性布局，按内容紧凑排布）
  Widget _buildPlansGrid(
    NanoStorePalette st,
    List<Plan> plans,
    bool isYear,
    String cs, {
    int? currentPlanId,
  }) {
    final rows = <Widget>[];
    for (int i = 0; i < plans.length; i += 2) {
      if (i > 0) rows.add(const SizedBox(height: 10));
      final hasSecond = i + 1 < plans.length;
      rows.add(
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: _buildPlanCardItem(
                  st,
                  plans[i],
                  i,
                  isYear,
                  cs,
                  currentPlanId: currentPlanId,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: hasSecond
                    ? _buildPlanCardItem(
                        st,
                        plans[i + 1],
                        i + 1,
                        isYear,
                        cs,
                        currentPlanId: currentPlanId,
                      )
                    : const SizedBox.shrink(),
              ),
            ],
          ),
        ),
      );
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: rows,
    );
  }

  Widget _buildPlanCardItem(
    NanoStorePalette st,
    Plan plan,
    int index,
    bool isYear,
    String cs, {
    int? currentPlanId,
  }) {
    final meta = NanoPlanMeta.fromPlan(plan);
    final isSelected = index == _selectedIndex;
    final isSoldOut = plan.isSoldOutFor(currentPlanId: currentPlanId);

    return RepaintBoundary(
      child: InkWell(
        onTap: () => setState(() => _selectedIndex = index),
        borderRadius: BorderRadius.circular(16),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: isSelected ? null : st.card,
            gradient: isSelected ? st.selectedPlanGradient : null,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: isSelected ? st.primary : st.primaryLine,
              width: 1.5,
            ),
            boxShadow: isSelected
                ? [
                    BoxShadow(
                      color: st.primary.withValues(alpha: st.isDark ? 0.25 : 0.18),
                      blurRadius: 14,
                      offset: const Offset(0, 4),
                    ),
                  ]
                : null,
          ),
          child: Stack(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 12, 12, 11),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        NanoPlanIconCard(
                          iconChar: meta.iconChar,
                          size: 32,
                          iconSize: 16,
                          borderRadius: 10,
                          isSelected: isSelected,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Padding(
                            padding: EdgeInsets.only(
                              right: (isSoldOut || meta.hotTag != null) ? 24.0 : 0.0,
                            ),
                            child: Text(
                              meta.name,
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.bold,
                                color: st.text,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      meta.tagline,
                      style: TextStyle(
                        fontSize: 11.5,
                        color: st.textSub,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 10),
                    Padding(
                      padding: EdgeInsets.only(right: isSelected ? 20.0 : 0.0),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: RichText(
                          text: TextSpan(
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.bold,
                              color: st.primaryDeep,
                            ),
                            children: [
                              TextSpan(text: cs),
                              TextSpan(
                                text: (isYear && meta.hasYearPrice)
                                    ? (meta.yearPrice / 12).toStringAsFixed(2)
                                    : meta.monthPrice.toStringAsFixed(2),
                                style: const TextStyle(fontSize: 17),
                              ),
                              TextSpan(
                                text: t.store.billing.perMonth,
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.normal,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // 右上角售罄或推荐角标
              if (isSoldOut)
                Positioned(
                  top: 0,
                  right: 0,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1.5),
                    decoration: BoxDecoration(
                      color: st.soldOutTagBg,
                      borderRadius: const BorderRadius.only(
                        bottomLeft: Radius.circular(10),
                        topRight: Radius.circular(14),
                      ),
                    ),
                    child: Text(
                      t.store.soldOut,
                      style: TextStyle(
                        color: st.soldOutTagText,
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                )
              else if (meta.hotTag != null)
                Positioned(
                  top: 0,
                  right: 0,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1.5),
                    decoration: BoxDecoration(
                      color: st.red,
                      borderRadius: const BorderRadius.only(
                        bottomLeft: Radius.circular(10),
                        topRight: Radius.circular(14),
                      ),
                    ),
                    child: Text(
                      meta.hotTag!,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),

              // 右下角选中对勾标
              if (isSelected)
                Positioned(
                  bottom: 10,
                  right: 10,
                  child: Container(
                    width: 18,
                    height: 18,
                    decoration: BoxDecoration(
                      color: st.primary,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.check, size: 11, color: Colors.white),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  /// 规格参数详情面板（清晰展示年付/月付价格）
  Widget _buildSpecCard(
    NanoStorePalette st,
    NanoPlanMeta meta,
    bool isYear,
    String cs, {
    bool isSoldOut = false,
  }) {
    final save = meta.yearlySavings;
    final discountChip = meta.discountChipLabel;

    return Container(
      padding: const EdgeInsets.fromLTRB(14, 13, 14, 13),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            st.primarySoft,
            st.card,
          ],
          stops: const [0.0, 0.6],
        ),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: st.primaryLine, width: 1),
        boxShadow: [
          BoxShadow(
            color: st.isDark
                ? const Color(0x40000000)
                : st.primaryDeep.withValues(alpha: 0.1),
            blurRadius: 20,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (isSoldOut) ...[
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6.5),
              margin: const EdgeInsets.only(bottom: 10),
              decoration: BoxDecoration(
                color: st.soldOutNoticeBg,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: st.soldOutBorder, width: 1),
              ),
              child: Row(
                children: [
                  Icon(Icons.info_outline, size: 14, color: st.soldOutTagText),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      t.store.card.soldOutNotice,
                      style: TextStyle(
                        fontSize: 11.5,
                        color: st.soldOutTagText,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],

          // 头部名称与立省标签
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Row(
                  children: [
                    NanoPlanIconCard(
                      iconChar: meta.iconChar,
                      size: 25,
                      iconSize: 13,
                      borderRadius: 8,
                      isSelected: true,
                    ),
                    const SizedBox(width: 7),
                    Expanded(
                      child: Text(
                        meta.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.bold,
                          color: st.text,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              if (isYear && meta.hasYearPrice && save > 0) ...[
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6.5, vertical: 1.5),
                  decoration: BoxDecoration(
                    color: st.redBg,
                    borderRadius: BorderRadius.circular(5),
                  ),
                  child: Text(
                    discountChip != null
                        ? t.store.billing.yearDiscountChip(
                            chip: discountChip,
                            save: '$cs${save.toStringAsFixed(2)}',
                          )
                        : t.store.billing.saveChip(
                            save: '$cs${save.toStringAsFixed(2)}',
                          ),
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.bold,
                      color: st.red,
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 7),

          // 价格行（年付大字展示年付金额，月付大字展示月付金额）
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text(
                  '$cs${(isYear && meta.hasYearPrice) ? meta.yearPrice.toStringAsFixed(2) : meta.monthPrice.toStringAsFixed(2)}',
                  style: TextStyle(
                    fontSize: 27,
                    fontWeight: FontWeight.w800,
                    color: st.primaryDeep,
                  ),
                ),
                Text(
                  (isYear && meta.hasYearPrice) ? t.store.billing.perYear : t.store.billing.perMonth,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: st.textSub,
                  ),
                ),
                if (isYear && meta.hasYearPrice && save > 0) ...[
                  const SizedBox(width: 6),
                  Text(
                    '$cs${(meta.monthPrice * 12).toStringAsFixed(2)}',
                    style: TextStyle(
                      fontSize: 12,
                      color: st.textMute,
                      decoration: TextDecoration.lineThrough,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 1.5),
          Text(
            isYear
                ? (meta.hasYearPrice
                    ? (save > 0
                        ? t.store.billing.yearOnceSave(
                            price: '$cs${meta.yearPrice.toStringAsFixed(2)}',
                            monthPrice: '$cs${(meta.yearPrice / 12).toStringAsFixed(2)}',
                            save: '$cs${save.toStringAsFixed(2)}',
                          )
                        : t.store.billing.yearOnceNoSave(
                            price: '$cs${meta.yearPrice.toStringAsFixed(2)}',
                            monthPrice: '$cs${(meta.yearPrice / 12).toStringAsFixed(2)}',
                          ))
                    : t.store.billing.monthOnly)
                : t.store.billing.monthFlexible,
            style: TextStyle(fontSize: 11, color: st.textSub),
          ),
          const SizedBox(height: 10),

          // 三格特性栏
          Row(
            children: [
              Expanded(
                child: _buildAttributeItem(
                  st,
                  '${meta.trafficGB}GB',
                  t.store.card.trafficMonthly,
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: _buildAttributeItem(
                  st,
                  t.store.card.devicesCount(n: meta.devices),
                  t.store.card.onlineDevices,
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: _buildAttributeItem(
                  st,
                  meta.speedText,
                  t.store.card.maxSpeed,
                ),
              ),
            ],
          ),

          // 提示条（如猎户座无售后）
          if (meta.tip != null) ...[
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6.5),
              decoration: BoxDecoration(
                color: st.redBg,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                meta.tip!,
                style: TextStyle(
                  fontSize: 11.5,
                  color: st.red,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildAttributeItem(
    NanoStorePalette st,
    String value,
    String label,
  ) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: BoxDecoration(
        color: st.primarySoft,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Text(
                value,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.bold,
                  color: st.primaryDeep,
                ),
              ),
            ),
          ),
          const SizedBox(height: 1.5),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 10.5,
                  color: st.textSub,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// 底部结算 CTA 按钮
  Widget _buildCtaButton(
    NanoStorePalette st,
    Plan plan,
    NanoPlanMeta meta,
    bool isYear,
    String cs, {
    required bool isSoldOut,
    bool isRenew = false,
  }) {
    final actualYear = isYear && meta.hasYearPrice;
    final payAmount = actualYear ? meta.yearPrice : meta.monthPrice;

    final String buttonText;
    if (isSoldOut) {
      buttonText = t.store.soldOut;
    } else if (isRenew) {
      buttonText = t.store.card.renewBtn(amount: '$cs${payAmount.toStringAsFixed(2)}');
    } else {
      buttonText = t.store.card.checkoutBtn(amount: '$cs${payAmount.toStringAsFixed(2)}');
    }

    return SizedBox(
      width: double.infinity,
      height: 46,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: isSoldOut ? st.soldOutBg : null,
          gradient: isSoldOut ? null : st.btnGradient,
          borderRadius: const BorderRadius.all(Radius.circular(999)),
          border: isSoldOut
              ? Border.all(color: st.soldOutBorder, width: 1.2)
              : null,
          boxShadow: isSoldOut
              ? null
              : [
                  BoxShadow(
                    color: st.btnShadow,
                    blurRadius: 18,
                    offset: const Offset(0, 6),
                  ),
                ],
        ),
        child: ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.transparent,
            shadowColor: Colors.transparent,
            disabledBackgroundColor: Colors.transparent,
            disabledForegroundColor: st.soldOutText,
            shape: const RoundedRectangleBorder(
              borderRadius: BorderRadius.all(Radius.circular(999)),
            ),
          ),
          onPressed: isSoldOut
              ? null
              : () {
                  context.push(
                    '/create-order',
                    extra: {
                      'plan': plan,
                      'cycle': actualYear ? 'year' : 'month',
                      'reset': false,
                    },
                  );
                },
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              buttonText,
              maxLines: 1,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.bold,
                color: isSoldOut ? st.soldOutText : Colors.white,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
