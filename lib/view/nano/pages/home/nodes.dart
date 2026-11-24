import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:phantom/gen/translations.g.dart';
import 'package:phantom/services/singbox/model/singbox_outbound.dart';
import 'package:phantom/services/singbox/model/singbox_status.dart';
import 'package:phantom/state/providers.dart';
import 'package:phantom/utils/index.dart';
import 'package:phantom/view/nano/widgets/home_node_card.dart';
import 'package:phantom/view/nano/widgets/nano_delay_widgets.dart';
import 'package:phantom/view/nano/widgets/nano_empty_state.dart';
import 'package:phantom/view/nano/widgets/nano_snackbar.dart';
import 'package:phantom/view/shared/dialogs/error_dialog.dart';
import 'package:phantom/view/shared/widgets/country_flag_icon.dart';

/// Nano 专属紫白节点选择列表页面 matching `.node-page` in 连接页面V20.html
class NanoNodesPage extends ConsumerStatefulWidget {
  const NanoNodesPage({super.key});

  @override
  ConsumerState<NanoNodesPage> createState() => _NanoNodesPageState();
}

class _NanoNodesPageState extends ConsumerState<NanoNodesPage>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulseDotController;
  bool _isTesting = false;
  Timer? _latencyMinSpinTimer;
  int _latencyTestEpoch = 0;

  List<SingboxOutboundGroup>? _cachedGroups;
  List<SingboxOutboundGroupItem> _cachedItems = const [];

  @override
  void initState() {
    super.initState();
    _pulseDotController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2000),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    if (disableAnimations) {
      if (_pulseDotController.isAnimating) {
        _pulseDotController.stop();
      }
    } else if (!_pulseDotController.isAnimating) {
      _pulseDotController.repeat();
    }
  }

  @override
  void dispose() {
    _latencyMinSpinTimer?.cancel();
    _pulseDotController.dispose();
    super.dispose();
  }

  List<SingboxOutboundGroupItem> _getSortedItems(
    List<SingboxOutboundGroup> groups,
  ) {
    if (identical(_cachedGroups, groups)) {
      return _cachedItems;
    }
    _cachedGroups = groups;
    _cachedItems = ref.read(singboxStateProvider).sortedOutboundItems;
    return _cachedItems;
  }

  Future<void> _runLatencyTest(List<SingboxOutboundGroup> groups) async {
    if (_isTesting || groups.isEmpty) return;
    final epoch = ++_latencyTestEpoch;
    var minSpinDone = false;
    var rpcDone = false;

    void finishIfReady() {
      if (!mounted || epoch != _latencyTestEpoch) return;
      if (minSpinDone && rpcDone) {
        setState(() => _isTesting = false);
      }
    }

    setState(() => _isTesting = true);
    HapticFeedback.lightImpact();

    // 底层 urlTest 为异步下发指令并立即返回，保留至少两圈（1400ms）旋转反馈与 HTML 动效对齐
    _latencyMinSpinTimer?.cancel();
    _latencyMinSpinTimer = Timer(const Duration(milliseconds: 1400), () {
      minSpinDone = true;
      finishIfReady();
    });

    try {
      await ref
          .read(singboxStateProvider)
          .service
          .urlTest(groups.first.tag)
          .run();
    } catch (error) {
      _latencyMinSpinTimer?.cancel();
      minSpinDone = true;
      if (mounted) {
        showErrorDialog(context, error: error);
      }
    } finally {
      rpcDone = true;
      finishIfReady();
    }
  }

  @override
  Widget build(BuildContext context) {
    final groups = ref.watch(singboxStateProvider.select((s) => s.groups));
    final selected = ref.watch(singboxStateProvider.select((s) => s.selected));
    final status = ref.watch(singboxStateProvider.select((s) => s.status));

    final allItems = _getSortedItems(groups);

    // Separate auto/smart item and physical nodes
    final autoItem = allItems.where((i) => i.isAutoSelect).firstOrNull;
    final physicalNodes = allItems.where((i) => !i.isAutoSelect).toList();

    // 兼容可能从后端或内核配置直出的中文标签
    const legacySmartTag = '智能首选';

    final isSmartSelected = selected.isEmpty ||
        selected == legacySmartTag ||
        selected == t.connection.smartSelect ||
        (autoItem != null && selected == autoItem.tag);

    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color(0xFFF0EAFF),
            Color(0xFFF7F4FF),
            Color(0xFFFBFAFF),
            Colors.white,
          ],
          stops: [0.0, 0.3, 0.65, 1.0],
        ),
      ),
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          backgroundColor: const Color(0xD4F9F6FF),
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          shape: const Border(
            bottom: BorderSide(
              color: Color(0xA6DCD3F6), // rgba(220, 211, 246, 0.65)
              width: 1,
            ),
          ),
          leadingWidth: 52,
          leading: Padding(
            padding: const EdgeInsets.only(left: 18),
            child: Center(
              child: NanoBackButton(
                onTap: () {
                  if (Navigator.of(context).canPop()) {
                    Navigator.of(context).pop();
                  } else {
                    context.go('/home');
                  }
                },
              ),
            ),
          ),
          centerTitle: true,
          title: Text(
            t.nodes.pageTitle,
            style: const TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w600,
              color: Color(0xFF211B39),
              letterSpacing: -0.3,
            ),
          ),
          actions: [
            Padding(
              padding: const EdgeInsets.only(right: 18),
              child: Center(
                child: NanoLatencyTestButton(
                  isTesting: _isTesting,
                  onTap: () {
                    if (_isTesting) return;
                    if (status != const SingboxStatus.started()) {
                      HapticFeedback.lightImpact();
                      showNanoSnackBar(context, t.nodes.plsLaunch);
                      return;
                    }
                    if (groups.isNotEmpty) {
                      _runLatencyTest(groups);
                    } else {
                      showNanoSnackBar(context, t.nodes.empty);
                    }
                  },
                ),
              ),
            ),
          ],
        ),
        body: SafeArea(
          top: false,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final double maxW = constraints.maxWidth >= 640 ? 640.0 : 430.0;
              return Center(
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: maxW),
              child: allItems.isEmpty
                  ? (status == const SingboxStatus.started() ||
                          status == const SingboxStatus.starting()
                      ? const Center(
                          child: CircularProgressIndicator(
                            color: Color(0xFF6542FF),
                          ),
                        )
                      : NanoEmptyState(
                          icon: Icons.hub_rounded,
                          title: t.nodes.empty,
                          subtitle: t.nodes.plsLaunch,
                        ))
                  : CustomScrollView(
                      physics: const BouncingScrollPhysics(),
                      slivers: [
                        SliverPadding(
                          padding: const EdgeInsets.fromLTRB(16, 17, 16, 0),
                          sliver: SliverToBoxAdapter(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                // ── 智能首选卡片 (.smart-card) ──
                                _buildSmartCard(
                                  isSelected: isSmartSelected,
                                  onTap: () async {
                                    HapticFeedback.selectionClick();
                                    try {
                                      final targetTag = autoItem?.tag ??
                                          (groups.isNotEmpty &&
                                                  groups.first.items.isNotEmpty
                                              ? groups.first.items.first.tag
                                              : '');
                                      if (targetTag.isNotEmpty) {
                                        await ref
                                            .read(singboxStateProvider)
                                            .selectNode(targetTag);
                                      }
                                      if (context.mounted) {
                                        Navigator.of(context).pop();
                                      }
                                    } catch (error) {
                                      if (context.mounted) {
                                        showErrorDialog(context, error: error);
                                      }
                                    }
                                  },
                                ),
                                const SizedBox(height: 23),

                                // ── 分组标题: 可用节点 + X条线路 ──
                                _buildGroupTitle(physicalNodes.length),
                                const SizedBox(height: 12),
                              ],
                            ),
                          ),
                        ),
                        SliverPadding(
                          padding: const EdgeInsets.fromLTRB(16, 0, 16, 30),
                          sliver: DecoratedSliver(
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: [
                                  Color(0xFFF0EAFF),
                                  Color(0xFFF7F4FF),
                                  Color(0xFFF1ECFF),
                                ],
                                stops: [0.0, 0.48, 1.0],
                              ),
                              borderRadius: BorderRadius.circular(21),
                              border: Border.all(
                                color: const Color(0xE5D8CDF6),
                                width: 1,
                              ),
                              boxShadow: const [
                                BoxShadow(
                                  color: Color(0x125B419E),
                                  blurRadius: 20,
                                  offset: Offset(0, 7),
                                ),
                              ],
                            ),
                            sliver: SliverPadding(
                              padding: const EdgeInsets.all(8),
                              sliver: SliverList.builder(
                                itemCount: physicalNodes.length,
                                itemBuilder: (context, i) {
                                  final item = physicalNodes[i];
                                  final isSelected = selected == item.tag;
                                  return RepaintBoundary(
                                    child: Padding(
                                      padding: EdgeInsets.only(
                                        bottom:
                                            i < physicalNodes.length - 1 ? 8 : 0,
                                      ),
                                      child: _buildNodeRow(item, isSelected),
                                    ),
                                  );
                                },
                              ),
                            ),
                          ),
                        ),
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

  Widget _buildSmartCard({
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 70),
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment(-0.8, -0.6),
            end: Alignment(0.8, 0.6),
            colors: [
              Color(0xFFEAE3FF),
              Color(0xFFF5F1FF),
              Colors.white,
            ],
            stops: [0.0, 0.48, 1.0],
          ),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: isSelected
                ? const Color(0xFF6542FF)
                : const Color(0xE5CFC1F7),
            width: isSelected ? 1.5 : 1.0,
          ),
          boxShadow: [
            BoxShadow(
              color: isSelected
                  ? const Color(0x246542FF)
                  : const Color(0x13533D96),
              blurRadius: isSelected ? 18 : 15,
              offset: const Offset(0, 5),
            ),
          ],
        ),
        child: Row(
          children: [
            // Smart Icon squircle
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [Color(0xFF9B86FF), Color(0xFF6542E8)],
                ),
                borderRadius: BorderRadius.circular(13),
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.5),
                  width: 1,
                ),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x336542FF),
                    blurRadius: 10,
                    offset: Offset(0, 4),
                  ),
                ],
              ),
              alignment: Alignment.center,
              child: const SizedBox(
                width: 22,
                height: 22,
                child: CustomPaint(
                  painter: SmartHomeIconPainter(),
                ),
              ),
            ),
            const SizedBox(width: 11),
            // Texts
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    t.connection.smartSelect,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF30245B),
                      letterSpacing: 0.1,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    t.connection.smartSelectDetail,
                    style: const TextStyle(
                      fontSize: 10,
                      color: Color(0xFF9188AD),
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            // Right badge + chevron
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.85),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: const Color(0xBFDACFFA),
                      width: 1,
                    ),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x096542FF),
                        blurRadius: 5,
                        offset: Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Text(
                    t.connection.smartSelectAuto,
                    style: const TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF745BD1),
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                const Text(
                  '›',
                  style: TextStyle(
                    fontSize: 19,
                    color: Color(0xFFA99FC0),
                    fontWeight: FontWeight.w300,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildGroupTitle(int count) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 3),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              Container(
                width: 4,
                height: 16,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(5),
                  gradient: const LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0xFFA991FF), Color(0xFF6542FF)],
                  ),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x386542FF),
                      blurRadius: 5,
                      offset: Offset(0, 2),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Text(
                t.connection.availableNodes,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF34275F),
                  letterSpacing: 0.2,
                ),
              ),
            ],
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFFEEE8FF), Color(0xFFFAF8FF)],
              ),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: const Color(0xD9DBD0FA),
                width: 1,
              ),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x0B6542FF),
                  blurRadius: 6,
                  offset: Offset(0, 2),
                ),
              ],
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                RepaintBoundary(
                  child: AnimatedBuilder(
                    animation: _pulseDotController,
                    builder: (context, _) {
                      final t = _pulseDotController.value;
                      final rippleScale = 0.55 + 1.3 * t;
                      final rippleOpacity = (1.0 - t).clamp(0.0, 1.0) * 0.75;
                      return SizedBox(
                        width: 12,
                        height: 12,
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            Transform.scale(
                              scale: rippleScale,
                              child: Container(
                                width: 8,
                                height: 8,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: const Color(0xFF7958E8)
                                        .withValues(alpha: rippleOpacity),
                                    width: 1,
                                  ),
                                ),
                              ),
                            ),
                            Container(
                              width: 6,
                              height: 6,
                              decoration: const BoxDecoration(
                                shape: BoxShape.circle,
                                color: Color(0xFF7958E8),
                                boxShadow: [
                                  BoxShadow(
                                    color: Color(0x217958E8),
                                    spreadRadius: 2,
                                  ),
                                  BoxShadow(
                                    color: Color(0x6B7958E8),
                                    blurRadius: 6,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(width: 5),
                Text(
                  t.connection.linesCount(count: count),
                  style: const TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF755BD0),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNodeRow(SingboxOutboundGroupItem item, bool isSelected) {
    final delayInfo = resolveDelay(item.urlTestDelay);

    return GestureDetector(
      onTap: () async {
        HapticFeedback.selectionClick();
        try {
          await ref.read(singboxStateProvider).selectNode(item.tag);
          if (mounted) {
            Navigator.of(context).pop();
          }
        } catch (error) {
          if (mounted) {
            showErrorDialog(context, error: error);
          }
        }
      },
      child: Container(
        height: 66,
        padding: const EdgeInsets.symmetric(horizontal: 13),
        decoration: BoxDecoration(
          gradient: isSelected
              ? const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [Color(0xFFE9E1FF), Color(0xFFF0EAFF)],
                )
              : const LinearGradient(
                  begin: Alignment(-0.8, -0.6),
                  end: Alignment(0.8, 0.6),
                  colors: [
                    Color(0xFFF3EFFF),
                    Color(0xFFF8F6FF),
                    Color(0xFFEFEBFA),
                  ],
                  stops: [0.0, 0.48, 1.0],
                ),
          borderRadius: BorderRadius.circular(15),
          border: Border.all(
            color: isSelected
                ? const Color(0xF2997EED)
                : const Color(0xF5D8CFEF),
            width: 1,
          ),
          boxShadow: [
            BoxShadow(
              color: isSelected
                  ? const Color(0x1C6542FF)
                  : const Color(0x0E483579),
              blurRadius: isSelected ? 12 : 9,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Stack(
          alignment: Alignment.centerLeft,
          children: [
            // Left selection indicator accent line
            if (isSelected)
              Positioned(
                left: -13,
                top: 13,
                bottom: 13,
                child: Container(
                  width: 3,
                  decoration: const BoxDecoration(
                    borderRadius: BorderRadius.horizontal(
                      right: Radius.circular(4),
                    ),
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color(0xFFB49FFF), Color(0xFF6542FF)],
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Color(0x386542FF),
                        blurRadius: 6,
                        offset: Offset(1, 0),
                      ),
                    ],
                  ),
                ),
              ),

            Row(
              children: [
                // Flag circle
                Container(
                  width: 39,
                  height: 39,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: const LinearGradient(
                      colors: [Color(0xFFF1EFF8), Colors.white],
                    ),
                    border: Border.all(color: Colors.white, width: 2),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0xCCCECED5),
                        spreadRadius: 1,
                      ),
                      BoxShadow(
                        color: Color(0x1C2E2153),
                        blurRadius: 8,
                        offset: Offset(0, 3),
                      ),
                    ],
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Center(
                    child: CountryFlagIcon(
                      nodeTag: item.tag,
                      height: 26,
                      width: 26,
                    ),
                  ),
                ),
                const SizedBox(width: 12),

                // Node Name
                Expanded(
                  child: Text(
                    removeFlagEmojis(item.tag).trim(),
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: isSelected
                          ? const Color(0xFF4C35A7)
                          : const Color(0xFF302A42),
                      letterSpacing: 0.05,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 8),

                // Signal icon + Latency badge + Checkmark
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    NanoSignalBars(level: delayInfo.level),
                    const SizedBox(width: 7),
                    NanoLatencyBadge(info: delayInfo),
                    const SizedBox(width: 8),
                    _buildCheckmark(isSelected),
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCheckmark(bool isSelected) {
    return Container(
      width: 19,
      height: 19,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: isSelected
            ? const LinearGradient(
                colors: [Color(0xFFA38AFF), Color(0xFF6542FF)],
              )
            : const LinearGradient(
                colors: [Color(0xFFF5F1FF), Color(0xFFE9E3F7)],
              ),
        border: Border.all(
          color: isSelected
              ? const Color(0xFF7658EF)
              : const Color(0xFFD5CBEA),
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: isSelected
                ? const Color(0x476542FF)
                : const Color(0x0A4A3678),
            blurRadius: isSelected ? 7 : 2,
            offset: const Offset(0, 1),
          ),
        ],
      ),
      alignment: Alignment.center,
      child: isSelected
          ? const Icon(
              Icons.check_rounded,
              size: 13,
              color: Colors.white,
            )
          : null,
    );
  }
}

/// Exact SVG lightning bolt painter matching `.header-right svg path` in 连接页面V20.html:
/// `<path d="M13.2 2.8 5.8 13h5.1l-.7 8.2L18.2 10h-5.1l.1-7.2Z" fill="currentColor" stroke="currentColor" stroke-width="1.1" stroke-linejoin="round"/>`
class NanoLatencyBoltPainter extends CustomPainter {
  final Color color;
  final double strokeWidth;

  const NanoLatencyBoltPainter({
    this.color = const Color(0xFF6542FF),
    this.strokeWidth = 1.1,
  });

  static final Paint _fillPaint = Paint()..style = PaintingStyle.fill;
  static final Paint _strokePaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeJoin = StrokeJoin.round;
  static final Path _path = Path();

  @override
  void paint(Canvas canvas, Size size) {
    final double sx = size.width / 24.0;
    final double sy = size.height / 24.0;

    _fillPaint.color = color;
    _strokePaint.color = color;
    _strokePaint.strokeWidth = strokeWidth * sx;

    _path.reset();
    _path.moveTo(13.2 * sx, 2.8 * sy);
    _path.lineTo(5.8 * sx, 13.0 * sy);
    _path.lineTo(10.9 * sx, 13.0 * sy);
    _path.lineTo(10.2 * sx, 21.2 * sy);
    _path.lineTo(18.2 * sx, 10.0 * sy);
    _path.lineTo(13.1 * sx, 10.0 * sy);
    _path.close();

    canvas.drawPath(_path, _fillPaint);
    canvas.drawPath(_path, _strokePaint);
  }

  @override
  bool shouldRepaint(covariant NanoLatencyBoltPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.strokeWidth != strokeWidth;
}

class NanoLatencyTestButton extends StatefulWidget {
  final bool isTesting;
  final VoidCallback onTap;

  const NanoLatencyTestButton({
    super.key,
    required this.isTesting,
    required this.onTap,
  });

  @override
  State<NanoLatencyTestButton> createState() => _NanoLatencyTestButtonState();
}

class _NanoLatencyTestButtonState extends State<NanoLatencyTestButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _rotateController;
  bool _isPressed = false;

  @override
  void initState() {
    super.initState();
    _rotateController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    );
    if (widget.isTesting) {
      _rotateController.repeat();
    }
  }

  @override
  void didUpdateWidget(NanoLatencyTestButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isTesting != oldWidget.isTesting) {
      if (widget.isTesting) {
        final disableAnimations =
            MediaQuery.maybeDisableAnimationsOf(context) ?? false;
        if (!disableAnimations) {
          _rotateController.repeat();
        }
      } else {
        if (_rotateController.isAnimating && _rotateController.value > 0) {
          final remainingMs =
              ((1.0 - _rotateController.value) * 700).round().clamp(1, 700);
          _rotateController
              .animateTo(
                1.0,
                duration: Duration(milliseconds: remainingMs),
                curve: Curves.linear,
              )
              .whenComplete(() {
                if (mounted && !widget.isTesting) {
                  _rotateController.reset();
                }
              });
        } else {
          _rotateController.stop();
          _rotateController.reset();
        }
      }
    }
  }

  @override
  void dispose() {
    _rotateController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bool active = _isPressed && !widget.isTesting;

    return Semantics(
      label: widget.isTesting ? '正在检测节点延迟' : '检测节点延迟',
      button: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => setState(() => _isPressed = true),
        onTapUp: (_) => setState(() => _isPressed = false),
        onTapCancel: () => setState(() => _isPressed = false),
        onTap: widget.onTap,
        child: AnimatedScale(
          scale: active ? 0.9 : 1.0,
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeInOut,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeInOut,
            width: 35,
            height: 35,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: widget.isTesting
                  ? const LinearGradient(
                      colors: [Color(0xFFE8E0FF), Color(0xFFE8E0FF)],
                    )
                  : (active
                      ? const LinearGradient(
                          colors: [Color(0xFFE2D9FF), Color(0xFFE2D9FF)],
                        )
                      : const LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [Colors.white, Color(0xFFEEE9FF)],
                        )),
              border: Border.all(
                color: const Color(0xCCDCD3F6), // rgba(220,211,246,.8)
                width: 1,
              ),
              boxShadow: widget.isTesting
                  ? const [
                      // 0 0 0 4px rgba(101,66,255,.09)
                      BoxShadow(
                        color: Color(0x176542FF),
                        spreadRadius: 4,
                        blurRadius: 0,
                        offset: Offset.zero,
                      ),
                      BoxShadow(
                        color: Color(0x146542FF),
                        blurRadius: 8,
                        offset: Offset(0, 2),
                      ),
                    ]
                  : const [
                      // 0 2px 8px rgba(101,66,255,.08)
                      BoxShadow(
                        color: Color(0x146542FF),
                        blurRadius: 8,
                        offset: Offset(0, 2),
                      ),
                    ],
            ),
            alignment: Alignment.center,
            child: RotationTransition(
              turns: _rotateController,
              child: const SizedBox(
                width: 18,
                height: 18,
                child: CustomPaint(
                  painter: NanoLatencyBoltPainter(
                    color: Color(0xFF6542FF),
                    strokeWidth: 1.1,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class NanoBackButton extends StatefulWidget {
  final VoidCallback onTap;

  const NanoBackButton({super.key, required this.onTap});

  @override
  State<NanoBackButton> createState() => _NanoBackButtonState();
}

class _NanoBackButtonState extends State<NanoBackButton> {
  bool _isPressed = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => setState(() => _isPressed = true),
      onTapUp: (_) => setState(() => _isPressed = false),
      onTapCancel: () => setState(() => _isPressed = false),
      onTap: widget.onTap,
      child: AnimatedScale(
        scale: _isPressed ? 0.92 : 1.0,
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeInOut,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeInOut,
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: _isPressed
                ? const LinearGradient(
                    colors: [Color(0xFFE7E0F7), Color(0xFFE7E0F7)],
                  )
                : const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Colors.white, Color(0xFFF1EDFF)],
                  ),
            border: Border.all(
              color: const Color(0xCCDCD3F6), // rgba(220,211,246,.8)
              width: 1,
            ),
            boxShadow: const [
              BoxShadow(
                color: Color(0x0F5239A0), // 0 2px 7px rgba(82,57,160,.06)
                blurRadius: 7,
                offset: Offset(0, 2),
              ),
            ],
          ),
          alignment: Alignment.center,
          child: const Icon(
            Icons.arrow_back_ios_new_rounded,
            size: 16,
            color: Color(0xFF6542D8),
          ),
        ),
      ),
    );
  }
}
