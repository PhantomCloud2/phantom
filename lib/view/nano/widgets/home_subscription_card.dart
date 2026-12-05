import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:phantom/gen/translations.g.dart';
import 'package:phantom/state/commerce.dart';
import 'package:phantom/state/providers.dart';
import 'package:phantom/view/nano/pages/store/widget/store_theme.dart';
import 'package:phantom/view/nano/theme/nano_theme.dart';
import 'package:phantom/view/nano/widgets/home_subscription_effects.dart';
import 'package:phantom/view/shared/presentation/formatters.dart';

class _PlanStatusStyle {
  final String label;
  final Color textColor;
  final Color bgColor;
  final Color borderColor;
  final Color dotColor;
  final bool animate;

  const _PlanStatusStyle({
    required this.label,
    required this.textColor,
    required this.bgColor,
    required this.borderColor,
    required this.dotColor,
    required this.animate,
  });
}

/// Nano 首页订阅与流量卡片（对齐 `连接页(套餐卡片).html`）
class HomeSubscriptionCard extends ConsumerWidget {
  final double verticalPadding;
  final double spacingScale;

  const HomeSubscriptionCard({
    super.key,
    this.verticalPadding = 12.0,
    this.spacingScale = 1.0,
  });

  static const _cardRadius = BorderRadius.all(Radius.circular(17));

  static const _cardDecorationLight = BoxDecoration(
    borderRadius: _cardRadius,
    gradient: LinearGradient(
      begin: Alignment(-0.17, -0.98),
      end: Alignment(0.17, 0.98),
      colors: [Colors.white, Color(0xFFF7F5FC)],
    ),
    boxShadow: [
      BoxShadow(
        color: Color(0x13412D6E),
        blurRadius: 13,
        offset: Offset(0, 4),
      ),
      BoxShadow(
        color: Color(0x0B412D6E),
        blurRadius: 3,
        offset: Offset(0, 1),
      ),
    ],
  );

  static const _cardDecorationDark = BoxDecoration(
    borderRadius: _cardRadius,
    gradient: LinearGradient(
      begin: Alignment(-0.17, -0.98),
      end: Alignment(0.17, 0.98),
      colors: [Color(0xFF1E1836), Color(0xFF17122B)],
    ),
    boxShadow: [
      BoxShadow(
        color: Color(0x4D000000),
        blurRadius: 16,
        offset: Offset(0, 6),
      ),
    ],
  );

  // Draw the card border in foregroundDecoration so PlanCardBackground (which fills
  // to the outer clip radius) never paints over the 1px border at edges/corners.
  static const _cardForegroundDecorationLight = BoxDecoration(
    borderRadius: _cardRadius,
    border: Border.fromBorderSide(
      BorderSide(color: Color(0xFFDED5EF), width: 1),
    ),
  );

  static const _cardForegroundDecorationDark = BoxDecoration(
    borderRadius: _cardRadius,
    border: Border.fromBorderSide(
      BorderSide(color: Color(0xFF382F5E), width: 1),
    ),
  );

  static const _rowBorderDecorationLight = BoxDecoration(
    border: Border(top: BorderSide(color: Color(0x336E82C8), width: 1)),
  );

  static const _rowBorderDecorationDark = BoxDecoration(
    border: Border(top: BorderSide(color: Color(0xFF312952), width: 1)),
  );

  static const _iconGradientNormal = LinearGradient(
    begin: Alignment(-0.7, -0.7),
    end: Alignment(0.7, 0.7),
    colors: [Color(0xFFA38AFF), Color(0xFF7958E8), Color(0xFF5835D5)],
    stops: [0.0, 0.52, 1.0],
  );

  static const _iconGradientLow = LinearGradient(
    begin: Alignment(-0.6, -0.8),
    end: Alignment(0.6, 0.8),
    colors: [Color(0xFFFBBF4D), Color(0xFFE5902A)],
  );

  static const _iconShadowsNormal = [
    BoxShadow(
      color: Color(0x736542FF),
      blurRadius: 12,
      spreadRadius: -3,
      offset: Offset(0, 5),
    ),
    BoxShadow(color: Color(0x148968F4), spreadRadius: 3),
  ];

  static const _iconShadowsLow = [
    BoxShadow(
      color: Color(0x55E5902A),
      blurRadius: 12,
      spreadRadius: -3,
      offset: Offset(0, 5),
    ),
    BoxShadow(color: Color(0x14E5902A), spreadRadius: 3),
  ];

  static const _remainGradientLight = LinearGradient(
    begin: Alignment(-0.98, -0.17),
    end: Alignment(0.98, 0.17),
    colors: [Color(0xFF5A3FE0), Color(0xFF8A63F5)],
  );

  static const _remainGradientDark = LinearGradient(
    begin: Alignment(-0.98, -0.17),
    end: Alignment(0.98, 0.17),
    colors: [Color(0xFFA58BFF), Color(0xFFD6C7FF)],
  );

  static const _usedGradientNormal = LinearGradient(
    colors: [Color(0xFFF2A31C), Color(0xFFEE8416)],
  );

  static const _usedGradientLow = LinearGradient(
    colors: [Color(0xFFE5601C), Color(0xFFD9304F)],
  );

  static String _fmtGb(double value) {
    final rounded = (value * 10).round() / 10.0;
    return rounded == rounded.roundToDouble()
        ? rounded.toStringAsFixed(0)
        : rounded.toStringAsFixed(1);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = NanoPalette.of(context);
    final isDark = p.isDark;
    final cardDecoration = isDark ? _cardDecorationDark : _cardDecorationLight;
    final cardForegroundDecoration = isDark
        ? _cardForegroundDecorationDark
        : _cardForegroundDecorationLight;
    final metaIconColor = isDark
        ? const Color(0xFFA78BFF)
        : const Color(0xFF7553EC);
    final metaValueGradient = isDark
        ? NanoColors.resetGradientDark
        : NanoColors.resetGradient;
    final rowDividerColor = isDark
        ? const Color(0xFF312952)
        : const Color(0x336E82C8);
    final rowBorderDecoration = isDark
        ? _rowBorderDecorationDark
        : _rowBorderDecorationLight;
    final mutedLabelColor = isDark
        ? const Color(0xFF968EB6)
        : const Color(0xFF9A98BD);
    final usedPrefixColor = isDark
        ? const Color(0xFF9A92BA)
        : const Color(0xFFA29CC2);
    final snap = ref.watch(
      globalStoreProvider.select((s) {
        final f = s.flowData;
        return (
          isLogin: s.isLogin,
          isOffline: s.isOfflineMode,
          isPermanent: s.isSubPermanent,
          remainingDays: s.subRemainingDays,
          subPlanId: s.sub?.planId,
          subPlan: s.sub?.plan,
          subExpiredAt: s.sub?.expiredAt,
          resetDay: s.sub?.resetDay,
          userExpiredAt: s.userInfo?.expiredAt,
          userPlanId: s.userInfo?.planId,
          totalFlow: f['totalFlow'],
          usedFlow: f['usedFlow'],
          remainFlow: f['remainFlow'],
        );
      }),
    );

    final isPermanent = snap.isPermanent;
    final isOffline = snap.isOffline;
    final bool hasPlan =
        (snap.subPlan?.name.isNotEmpty ?? false) ||
        (snap.subPlanId ?? 0) > 0 ||
        (snap.userPlanId ?? 0) > 0;

    // Plan name
    final String planName;
    if (isOffline) {
      planName = t.home.offlinePlan;
    } else if (!snap.isLogin) {
      planName = t.my.notPurchased;
    } else if (snap.subPlan?.name != null && snap.subPlan!.name.isNotEmpty) {
      planName = snap.subPlan!.name;
    } else {
      planName = t.my.notPurchased;
    }

    final constellation = NanoPlanMeta.resolveIconChar(snap.subPlan, planName);

    // Expiration check (mirrors NanoMyInfoPage logic)
    final int? rawExpiredAt = snap.subExpiredAt ?? snap.userExpiredAt;
    final bool hasPositiveExpiredAt = rawExpiredAt != null && rawExpiredAt > 0;
    final bool isExpired;
    if (isOffline || !snap.isLogin || isPermanent) {
      isExpired = false;
    } else if (rawExpiredAt != null) {
      isExpired = hasPositiveExpiredAt
          ? rawExpiredAt * 1000 <= DateTime.now().millisecondsSinceEpoch
          : hasPlan;
    } else {
      final days = snap.remainingDays;
      isExpired = days != null && days < 0;
    }

    // Traffic values
    final bool hasTotalFlow = snap.totalFlow != null && snap.totalFlow! > 0;
    final double totalFlow = hasTotalFlow ? snap.totalFlow! : 0.0;
    final double usedFlow = hasTotalFlow ? (snap.usedFlow ?? 0.0) : 0.0;
    final double remainFlow = hasTotalFlow
        ? (snap.remainFlow != null && snap.remainFlow! >= 0
              ? snap.remainFlow!
              : 0.0)
        : 0.0;
    final double remainingFraction = hasTotalFlow
        ? trafficRemainingFraction({
            'totalFlow': totalFlow,
            'remainFlow': remainFlow,
          })
        : 0.0;
    final bool isLow =
        !isOffline &&
        snap.isLogin &&
        hasPlan &&
        !isExpired &&
        hasTotalFlow &&
        (remainFlow / totalFlow) <= 0.2;

    // Status badge styling
    final _PlanStatusStyle statusStyle;
    if (isExpired) {
      statusStyle = _PlanStatusStyle(
        label: t.connection.subscriptionExpired,
        textColor: p.dangerFg,
        bgColor: p.dangerBg,
        borderColor: p.dangerBorder,
        dotColor: isDark ? const Color(0xFFFB7185) : const Color(0xFFF04438),
        animate: true,
      );
    } else if (isLow) {
      statusStyle = _PlanStatusStyle(
        label: t.connection.trafficLow,
        textColor: p.warningFg,
        bgColor: p.warningBg,
        borderColor: p.warningBorder,
        dotColor: isDark ? const Color(0xFFFBBF24) : const Color(0xFFF79009),
        animate: true,
      );
    } else if (isOffline) {
      statusStyle = _PlanStatusStyle(
        label: t.splash.offlineMode,
        textColor: isDark ? const Color(0xFFC4B2FF) : const Color(0xFF6B53D3),
        bgColor: p.surfaceSoft,
        borderColor: isDark ? const Color(0xFF42366F) : const Color(0xFFDCD2FA),
        dotColor: isDark ? const Color(0xFFA78BFF) : const Color(0xFF7C5CF5),
        animate: false,
      );
    } else if (!snap.isLogin || !hasPlan) {
      statusStyle = _PlanStatusStyle(
        label: t.my.notPurchased,
        textColor: isDark ? const Color(0xFFABA3CB) : const Color(0xFF7B7494),
        bgColor: isDark ? const Color(0xFF262040) : const Color(0xFFF4F2FA),
        borderColor: isDark ? const Color(0xFF3A325C) : const Color(0xFFE3DDF2),
        dotColor: isDark ? const Color(0xFF8B83AA) : const Color(0xFFA09AB8),
        animate: false,
      );
    } else {
      statusStyle = _PlanStatusStyle(
        label: t.connection.subscriptionActive,
        textColor: p.successFg,
        bgColor: p.successBg,
        borderColor: p.successBorder,
        dotColor: isDark ? const Color(0xFF34D399) : const Color(0xFF12B76A),
        animate: true,
      );
    }

    // Bottom 3-column metadata
    final int? resetDay = snap.resetDay;
    final String resetText;
    if (isOffline ||
        !snap.isLogin ||
        !hasPlan ||
        resetDay == null ||
        resetDay < 0) {
      resetText = '--';
    } else if (resetDay == 0) {
      resetText = t.connection.todayReset;
    } else {
      resetText = t.connection.resetInDays(days: resetDay);
    }

    final catalogPlans = ref.read(catalogControllerProvider.exists)
        ? ref.read(catalogControllerProvider).state.data
        : null;
    final int? deviceCount = NanoPlanMeta.resolveDevices(
      snap.subPlan,
      isLogin: snap.isLogin,
      isOffline: isOffline,
      planId: snap.subPlanId ?? snap.userPlanId,
      catalogPlans: catalogPlans,
    );
    final String deviceText = deviceCount != null
        ? t.connection.devicesUnit(count: deviceCount)
        : '--';

    final String expiryText;
    if (isOffline || !snap.isLogin || !hasPlan) {
      expiryText = '--';
    } else if (isPermanent) {
      expiryText = t.my.permanentValid;
    } else if (hasPositiveExpiredAt) {
      final date = DateTime.fromMillisecondsSinceEpoch(rawExpiredAt * 1000);
      final y = date.year.toString();
      final m = date.month.toString().padLeft(2, '0');
      final d = date.day.toString().padLeft(2, '0');
      expiryText = '$y-$m-$d';
    } else if (isExpired) {
      expiryText = t.my.expired;
    } else {
      final days = snap.remainingDays;
      expiryText = (days != null && days >= 0) ? '$days ${t.my.days}' : '--';
    }

    final remainStr = _fmtGb(remainFlow);
    final usedStr = _fmtGb(usedFlow);
    final totalStr = _fmtGb(totalFlow);
    final rowGap = (8.0 * spacingScale).clamp(6.0, 12.0);

    return RepaintBoundary(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isCompact =
              constraints.hasBoundedWidth && constraints.maxWidth < 316;
          final hPad = isCompact ? 13.0 : 16.0;
          final topPad = isCompact ? 13.0 : verticalPadding;
          final bottomPad = math.max(9.0, verticalPadding - 1.0);

          return Container(
            margin: const EdgeInsets.only(top: 4),
            decoration: cardDecoration,
            foregroundDecoration: cardForegroundDecoration,
            clipBehavior: Clip.antiAlias,
            child: Stack(
              children: [
                // 背景动态特效层 (.pa-bg，深色模式下取消)
                if (!isDark) const Positioned.fill(child: PlanCardBackground()),

                // 前景内容层
                Padding(
                  padding: EdgeInsets.fromLTRB(hPad, topPad, hPad, bottomPad),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // ── 1. 顶部行 (.pa-top) ──
                      Row(
                        children: [
                          NanoPlanIconCard(
                            iconChar: constellation,
                            size: 32,
                            iconSize: 19,
                            borderRadius: 10,
                            isSelected: true,
                            gradient: isLow
                                ? _iconGradientLow
                                : _iconGradientNormal,
                            boxShadow: isDark
                                ? null
                                : (isLow
                                      ? _iconShadowsLow
                                      : _iconShadowsNormal),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  planName,
                                  style: TextStyle(
                                    fontSize: isCompact ? 14.0 : 15.5,
                                    fontWeight: FontWeight.w800,
                                    color: p.textPrimary,
                                    letterSpacing: 0.5,
                                    height: 1.15,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                if (!isCompact) ...[
                                  const SizedBox(height: 2),
                                  Text(
                                    t.connection.currentPlan,
                                    style: TextStyle(
                                      fontSize: 10,
                                      color: mutedLabelColor,
                                      height: 1.2,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ],
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          _PlanStatusBadge(style: statusStyle),
                        ],
                      ),

                      SizedBox(height: rowGap),

                      // ── 2. 流量主数值行 (.pa-big) ──
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.baseline,
                        textBaseline: TextBaseline.alphabetic,
                        children: [
                          NanoGradientText(
                            remainStr,
                            gradient: isDark
                                ? _remainGradientDark
                                : _remainGradientLight,
                            style: TextStyle(
                              fontSize: isCompact ? 24 : 26,
                              height: 1.0,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.5,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            t.connection.gbRemaining,
                            style: TextStyle(
                              fontSize: 12,
                              color: mutedLabelColor,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Align(
                              alignment: Alignment.centerRight,
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: Alignment.centerRight,
                                child: Padding(
                                  padding: const EdgeInsets.only(bottom: 2),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    crossAxisAlignment:
                                        CrossAxisAlignment.baseline,
                                    textBaseline: TextBaseline.alphabetic,
                                    children: [
                                      Text(
                                        t.connection.usedPrefix,
                                        style: TextStyle(
                                          fontSize: isCompact ? 10 : 11,
                                          color: usedPrefixColor,
                                          fontFeatures: const [
                                            FontFeature.tabularFigures(),
                                          ],
                                        ),
                                      ),
                                      NanoGradientText(
                                        usedStr,
                                        gradient: isLow
                                            ? _usedGradientLow
                                            : _usedGradientNormal,
                                        style: TextStyle(
                                          fontSize: isCompact ? 10 : 11,
                                          fontWeight: FontWeight.w800,
                                          fontFeatures: const [
                                            FontFeature.tabularFigures(),
                                          ],
                                        ),
                                      ),
                                      Text(
                                        ' GB / $totalStr GB',
                                        style: TextStyle(
                                          fontSize: isCompact ? 10 : 11,
                                          color: usedPrefixColor,
                                          fontFeatures: const [
                                            FontFeature.tabularFigures(),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),

                      SizedBox(height: rowGap),

                      // ── 3. 刻度进度条 + 仙女棒火花 (.pa-bar + #paFx) ──
                      PlanSparklerProgressBar(
                        factor: remainingFraction,
                        isLow: isLow,
                        showSparkler:
                            hasTotalFlow &&
                            !isExpired &&
                            !isOffline &&
                            snap.isLogin &&
                            hasPlan,
                      ),

                      SizedBox(height: rowGap),

                      // ── 4. 底部三列网格 (.pa-row) ──
                      Container(
                        decoration: rowBorderDecoration,
                        padding: const EdgeInsets.only(top: 8),
                        child: IntrinsicHeight(
                          child: Row(
                            children: [
                              Expanded(
                                flex: 10,
                                child: _PlanMetaCell(
                                  iconType: PlanMetaIconType.clock,
                                  iconColor: metaIconColor,
                                  label: t.my.trafficReset,
                                  labelColor: mutedLabelColor,
                                  value: resetText,
                                  valueGradient: metaValueGradient,
                                  isCompact: isCompact,
                                ),
                              ),
                              VerticalDivider(
                                width: 1,
                                thickness: 1,
                                color: rowDividerColor,
                              ),
                              Expanded(
                                flex: 10,
                                child: _PlanMetaCell(
                                  iconType: PlanMetaIconType.device,
                                  iconColor: metaIconColor,
                                  label: t.connection.availableDevices,
                                  labelColor: mutedLabelColor,
                                  value: deviceText,
                                  valueGradient: metaValueGradient,
                                  isCompact: isCompact,
                                ),
                              ),
                              VerticalDivider(
                                width: 1,
                                thickness: 1,
                                color: rowDividerColor,
                              ),
                              Expanded(
                                flex: isCompact ? 13 : 12,
                                child: _PlanMetaCell(
                                  iconType: PlanMetaIconType.calendar,
                                  iconColor: metaIconColor,
                                  label: t.my.expTime,
                                  labelColor: mutedLabelColor,
                                  value: expiryText,
                                  valueGradient: metaValueGradient,
                                  isCompact: isCompact,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _PlanStatusBadge extends StatelessWidget {
  final _PlanStatusStyle style;

  const _PlanStatusBadge({required this.style});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(8, 4, 10, 4),
      decoration: BoxDecoration(
        color: style.bgColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: style.borderColor, width: 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          PulsingStatusDot(color: style.dotColor, animate: style.animate),
          const SizedBox(width: 5),
          Text(
            style.label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: style.textColor,
              height: 1.15,
            ),
          ),
        ],
      ),
    );
  }
}

class _PlanMetaCell extends StatelessWidget {
  final PlanMetaIconType iconType;
  final Color iconColor;
  final String label;
  final Color labelColor;
  final String value;
  final Gradient valueGradient;
  final bool isCompact;

  const _PlanMetaCell({
    required this.iconType,
    required this.iconColor,
    required this.label,
    required this.labelColor,
    required this.value,
    required this.valueGradient,
    required this.isCompact,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (!isCompact) ...[
                SizedBox(
                  width: 11,
                  height: 11,
                  child: CustomPaint(
                    painter: PlanMetaIconPainter(
                      type: iconType,
                      color: iconColor,
                    ),
                  ),
                ),
                const SizedBox(width: 4),
              ],
              Flexible(
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: isCompact ? 9.5 : 10,
                    color: labelColor,
                    height: 1.2,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: NanoGradientText(
              value,
              gradient: valueGradient,
              style: TextStyle(
                fontSize: isCompact ? 12 : 13.5,
                fontWeight: FontWeight.w700,
                height: 1.15,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
