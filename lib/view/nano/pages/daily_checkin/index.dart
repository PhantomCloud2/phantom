import 'dart:async';
import 'dart:math';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:phantom/gen/translations.g.dart';
import 'package:phantom/models/user.dart';
import 'package:phantom/state/checkin.dart';
import 'package:phantom/state/providers.dart';
import 'package:phantom/utils/platform_utils.dart';
import 'package:phantom/view/nano/theme/nano_theme.dart';
import 'package:phantom/view/nano/widgets/nano_desktop_background.dart';
import 'package:phantom/view/nano/widgets/nano_floating_toast.dart';
import 'package:phantom/view/nano/widgets/nano_layout_helpers.dart';
import 'package:phantom/view/nano/widgets/nano_scale_tap.dart';
import 'package:phantom/view/shared/presentation/errors.dart';

/// Nano 每日签到页面（与 HTML 原型 100% 像素级对齐，并自适应移动端与桌面端）
class NanoDailyCheckinPage extends ConsumerStatefulWidget {
  const NanoDailyCheckinPage({super.key});

  @override
  ConsumerState<NanoDailyCheckinPage> createState() =>
      _NanoDailyCheckinPageState();
}

class _NanoDailyCheckinPageState extends ConsumerState<NanoDailyCheckinPage>
    with TickerProviderStateMixin {
  // 每 7 天一轮（单位 MB）：1GB, 1.5GB, 2GB, 2.5GB, 3GB, 4GB, 10GB
  static const List<int> _rewards = [1024, 1536, 2048, 2560, 3072, 4096, 10240];
  static const String _prefTotalMbKey = 'nano_checkin_total_mb';
  static const String _prefTimesKey = 'nano_checkin_total_times';

  CheckinController get _controller => ref.read(checkinControllerProvider);
  bool get _isLoading =>
      _controller.state.loading ||
      (_controller.state.data == null && _controller.state.error == null);
  bool get _isChecking => _controller.state.busy;
  CheckStatus? get _checkStatus => _controller.state.data;
  String? get _errorMessage => _controller.state.error == null
      ? null
      : describeError(_controller.state.error);

  // 本地持久化与统计数据
  int _totalMb = 0;
  int _totalTimes = 0;
  final ValueNotifier<int> _displayTotalMbNotifier = ValueNotifier<int>(0);

  // 动画控制器
  late final AnimationController _breathController;
  late final AnimationController _progressController;
  late final AnimationController _totalCountController;
  late final AnimationController _popController;
  late final AnimationController _confettiController;

  // 粒子系统与发射源位置
  static const List<Color> _confettiColors = [
    Color(0xFF9479FF),
    Color(0xFFB7A5FF),
    Color(0xFFFFC857),
    Color(0xFFFF9BC2),
    Color(0xFF5EDBB4),
    Color(0xFF7C5CF4),
  ];
  List<_ConfettiParticle> _particles = const [];
  Offset _confettiOrigin = Offset.zero;
  final GlobalKey _buttonKey = GlobalKey();
  final GlobalKey _stackKey = GlobalKey();

  // 倒计时 ValueNotifier（避免整页每秒重绘）
  late final ValueNotifier<String> _countdownNotifier;
  Timer? _countdownTimer;
  int? _lastDay;

  // 悬浮 Toast 控制器（局部 ValueNotifier 隔离重绘）
  final NanoFloatingToastController _toastController =
      NanoFloatingToastController();
  bool _disableAnimations = false;
  bool _isDark = false;

  // 按钮交互缩放（通过局部 ValueNotifier 避免整页 setState）
  final ValueNotifier<bool> _isButtonPressedNotifier =
      ValueNotifier<bool>(false);

  @override
  void initState() {
    super.initState();

    _countdownNotifier = ValueNotifier<String>('00:00:00');

    // 呼吸动画（受 didChangeDependencies 中 disableAnimations 与签到状态控制）
    _breathController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
    );

    // 环形进度动画
    _progressController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    );

    // 已领取流量数字累加动画
    _totalCountController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    );

    // 签到成功后拇指图标弹跳动画（0.7s cubic-bezier(0.2, 1.4, 0.4, 1.0)）
    _popController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    );

    // 撒花粒子动画
    _confettiController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
    )..addStatusListener((status) {
        // 仅在动画自然播完后释放粒子列表。
        // 注意：不能同时监听 dismissed —— forward(from:0.0) 在已完成状态的控制器上
        // 调用时会先将 value 重置到 0（触发 dismissed），若此时清空列表，粒子将在
        // 动画开始前被提前销毁，导致烟花效果缺失。
        if (status == AnimationStatus.completed) {
          _particles = const [];
        }
      });

    _startCountdownTimer();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _initLocalData();
        _loadCheckStatus();
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final isDark = NanoPalette.of(context).isDark;
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    if (_isDark != isDark || _disableAnimations != disableAnimations) {
      _isDark = isDark;
      _disableAnimations = disableAnimations;
      _syncBreathAnimation();
    } else if (!isDark &&
        !disableAnimations &&
        !_isSigned &&
        !_breathController.isAnimating) {
      _breathController.repeat(reverse: true);
    }
  }

  void _syncBreathAnimation() {
    if (_isDark || _disableAnimations || _isSigned) {
      if (_breathController.isAnimating) {
        _breathController.stop();
      }
      if (_isDark || _disableAnimations) {
        _breathController.value = 0.0;
      }
    } else if (!_breathController.isAnimating) {
      _breathController.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _breathController.dispose();
    _progressController.dispose();
    _totalCountController.dispose();
    _popController.dispose();
    _confettiController.dispose();
    _countdownNotifier.dispose();
    _displayTotalMbNotifier.dispose();
    _toastController.dispose();
    _isButtonPressedNotifier.dispose();
    _countdownTimer?.cancel();
    super.dispose();
  }

  void _initLocalData() {
    try {
      final prefs = ref.read(preferencesProvider);
      _totalMb = prefs.read<int>(_prefTotalMbKey, 0);
      _totalTimes = prefs.read<int>(_prefTimesKey, 0);
      _displayTotalMbNotifier.value = _totalMb;
    } catch (_) {}
  }

  void _saveLocalData() {
    try {
      final prefs = ref.read(preferencesProvider);
      prefs.write<int>(_prefTotalMbKey, _totalMb);
      prefs.write<int>(_prefTimesKey, _totalTimes);
    } catch (_) {}
  }

  void _startCountdownTimer() {
    _lastDay = DateTime.now().day;
    _updateCountdown();
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) _updateCountdown();
    });
  }

  void _updateCountdown() {
    final now = DateTime.now();

    // 跨天自动触发状态刷新（对齐 HTML 中的 24:00 自动重绘）
    if (_lastDay != null && now.day != _lastDay) {
      _lastDay = now.day;
      _loadCheckStatus();
    }

    final midnight = DateTime(now.year, now.month, now.day + 1);
    final remaining = midnight.difference(now);
    final totalSeconds = max(0, remaining.inSeconds);

    final h = (totalSeconds ~/ 3600).toString().padLeft(2, '0');
    final m = ((totalSeconds % 3600) ~/ 60).toString().padLeft(2, '0');
    final s = (totalSeconds % 60).toString().padLeft(2, '0');

    final str = '$h:$m:$s';
    if (_countdownNotifier.value != str) {
      _countdownNotifier.value = str;
    }
  }

  Future<void> _loadCheckStatus() async {
    try {
      await _controller.refresh();
      if (mounted) {
        _syncStatusWithUi();
      }
    } catch (_) {}
  }

  bool get _isSigned => _checkStatus?.isCheckedInToday() ?? false;

  int get _streakDays {
    if (_checkStatus == null) return 0;

    // 如果今天已经签到，连续签到天数等于服务端返回的 checkinDays
    if (_isSigned) {
      return _checkStatus!.checkinDays;
    }

    // 如果今天尚未签到，判断上次签到是否是昨天
    if (_checkStatus!.lastCheckinAt > 0) {
      final now = DateTime.now();
      final lastDate = DateTime.fromMillisecondsSinceEpoch(
        _checkStatus!.lastCheckinAt * 1000,
      );
      final todayMidnight = DateTime(now.year, now.month, now.day);
      final lastMidnight =
          DateTime(lastDate.year, lastDate.month, lastDate.day);
      final diffDays = todayMidnight.difference(lastMidnight).inDays;

      // 如果上次签到正好是昨天 (diffDays == 1)，说明前序连续签到仍然有效，今天待签第 checkinDays + 1 天
      if (diffDays == 1) {
        return _checkStatus!.checkinDays;
      }

      // 如果 diffDays > 1（比如中断了 1 天以上没有签到），说明连续签到已中断，今天从第 1 天重新开始
      if (diffDays > 1) {
        return 0;
      }
    }

    // 从未签到过 (lastCheckinAt == 0) 或已断签
    return 0;
  }

  int get _doneInCycle {
    final s = _streakDays;
    final c = s % 7;
    if (s > 0 && c == 0) return _isSigned ? 7 : 0;
    return c;
  }

  String get _currentRewardText {
    final nextTraffic = _checkStatus?.nextRewardTraffic;
    if (nextTraffic != null && nextTraffic.isNotEmpty) {
      return nextTraffic;
    }
    final nextGb = _checkStatus?.nextRewardGb ?? 0;
    if (nextGb > 0) {
      return _formatTraffic((nextGb * 1024).round());
    }
    final c = _doneInCycle;
    final mb = _rewards[c < 7 ? c : 6];
    return _formatTraffic(mb);
  }

  void _syncStatusWithUi() {
    final c = _doneInCycle;
    _progressController.animateTo(
      c / 7.0,
      curve: const Cubic(0.2, 0.8, 0.2, 1.0),
    );

    _syncBreathAnimation();
    if (_isSigned) {
      if (!_popController.isAnimating && _popController.value == 0) {
        _popController.forward(from: 0.0);
      }
    } else {
      _popController.reset();
    }

    // 服务端返回的累计已领取流量字段（优先 checkin_traffic，兼容 total_traffic）
    final trafficStr =
        _checkStatus?.checkinTraffic ?? _checkStatus?.totalTraffic;
    if (trafficStr != null && trafficStr.isNotEmpty) {
      final backendTotal = _parseTrafficToMb(trafficStr, 0);
      _totalMb = backendTotal;
      if (!_totalCountController.isAnimating) {
        _displayTotalMbNotifier.value = backendTotal;
      }
      _saveLocalData();
    }

    if (_totalTimes < _streakDays) {
      _totalTimes = _streakDays;
    }
  }

  void _animateTotal({required int from, required int to}) {
    if (from == to) {
      _displayTotalMbNotifier.value = to;
      _totalMb = to;
      _saveLocalData();
      return;
    }

    _totalCountController.reset();
    final anim = IntTween(begin: from, end: to).animate(
      CurvedAnimation(
        parent: _totalCountController,
        curve: const Cubic(0.2, 0.8, 0.2, 1.0),
      ),
    );

    void listener() {
      if (mounted) _displayTotalMbNotifier.value = anim.value;
    }

    anim.addListener(listener);
    _totalCountController.forward().then((_) {
      anim.removeListener(listener);
      if (mounted) _displayTotalMbNotifier.value = to;
    });
    _totalMb = to;
    _saveLocalData();
  }

  void _showCustomToast(String msg) {
    _toastController.show(
      msg,
      duration: const Duration(milliseconds: 2300),
    );
  }

  void _triggerConfetti() {
    if (_isDark || _disableAnimations) return;

    // 动态获取中心按钮在局部 Stack 中的坐标
    final renderBox =
        _buttonKey.currentContext?.findRenderObject() as RenderBox?;
    final stackBox =
        _stackKey.currentContext?.findRenderObject() as RenderBox?;
    if (renderBox != null && renderBox.hasSize && stackBox != null && stackBox.hasSize) {
      _confettiOrigin = renderBox.localToGlobal(
        renderBox.size.center(Offset.zero),
        ancestor: stackBox,
      );
    } else if (renderBox != null && renderBox.hasSize) {
      _confettiOrigin = renderBox.localToGlobal(
        renderBox.size.center(Offset.zero),
      );
    } else {
      final size = MediaQuery.sizeOf(context);
      _confettiOrigin = Offset(size.width / 2, size.height * 0.4);
    }

    final random = Random();
    const int n = 60;
    // 在局部构建完整列表后一次性赋值，避免向 raster 线程暴露中间状态
    final newParticles = List<_ConfettiParticle>.generate(n, (i) {
      final double a = (i / n) * 2 * pi + random.nextDouble() * 0.25;
      final double d = 110.0 + random.nextDouble() * 130.0;
      final bool isSpark = i % 2 == 0;
      final bool isCircle = !isSpark && (i % 4 == 1);
      final Color color = _confettiColors[i % _confettiColors.length];
      final double rotDeg =
          isSpark ? (a * (180.0 / pi) + 90.0) : random.nextDouble() * 540.0;
      final double durationMs = 1100.0 + random.nextDouble() * 500.0;
      return _ConfettiParticle(
        dx: cos(a) * d,
        dy: sin(a) * d,
        color: color,
        isSpark: isSpark,
        isCircle: isCircle,
        initialRotationRad: rotDeg * (pi / 180.0),
        durationMs: durationMs,
      );
    });

    _particles = newParticles;
    _confettiController.forward(from: 0.0);
  }

  String _formatTraffic(int mb) {
    if (mb >= 1024) {
      final gb = mb / 1024.0;
      return '${_trimNumber(gb)} GB';
    }
    return '$mb MB';
  }

  /// 数值去掉多余的尾随 0（1.0 → 1，1.50 → 1.5，98.5 → 98.5）
  String _trimNumber(double value) {
    final fixed = value.toStringAsFixed(2);
    return fixed.replaceFirst(RegExp(r'\.?0+$'), '');
  }

  /// 动态解析字符串流量为 MB 数值（支持浮点、GB、MB、KB、B）
  int _parseTrafficToMb(String trafficStr, int fallbackMb) {
    if (trafficStr.isEmpty) return fallbackMb;
    final match = RegExp(r'([\d.]+)').firstMatch(trafficStr);
    if (match == null) return fallbackMb;
    final val = double.tryParse(match.group(1)!);
    if (val == null) return fallbackMb;
    final upper = trafficStr.toUpperCase();
    if (upper.contains('GB')) {
      return (val * 1024).round();
    } else if (upper.contains('MB')) {
      return val.round();
    } else if (upper.contains('KB')) {
      return (val / 1024).round();
    } else if (upper.contains('B')) {
      return (val / (1024 * 1024)).round();
    } else {
      return val.round();
    }
  }

  Future<void> _handleCheckinClick() async {
    if (_isSigned) {
      _showCustomToast(t.checkIn.alreadyCheckedInToast);
      return;
    }

    if (_isChecking) return;

    final rewardForToday = _rewards[_doneInCycle];

    try {
      HapticFeedback.mediumImpact();
      final prevMb = _displayTotalMbNotifier.value;
      final result = await _controller.checkIn();

      int rewardMb = rewardForToday;
      if (result.rewardTraffic.isNotEmpty) {
        rewardMb = _parseTrafficToMb(result.rewardTraffic, rewardForToday);
      }

      // 服务端返回累计已领取流量，优先采用；否则本地累加本次签到流量
      final totalStr = result.checkinTraffic ?? result.totalTraffic;
      final targetMb = totalStr.isNotEmpty
          ? _parseTrafficToMb(totalStr, prevMb + rewardMb)
          : prevMb + rewardMb;
      _totalMb = targetMb;

      _totalTimes += 1;
      _animateTotal(from: prevMb, to: targetMb);
      _syncStatusWithUi();
      _triggerConfetti();

      final toastMsg = result.message.isNotEmpty
          ? result.message
          : t.checkIn.checkInSuccess(traffic: _formatTraffic(rewardMb));
      _showCustomToast(toastMsg);
    } catch (error) {
      _showCustomToast(describeError(error));
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = NanoPalette.of(context);
    ref.watch(checkinControllerProvider);
    ref.listen<CheckinController>(checkinControllerProvider, (prev, next) {
      _syncStatusWithUi();
    });

    final showDesktopBg = NanoDesktopBackgroundScope.isActiveOf(context);

    return Scaffold(
      backgroundColor: showDesktopBg ? Colors.transparent : p.bgCanvas,
      body: Stack(
        key: _stackKey,
        children: [
          // 主体内容滚动区域
          _isLoading
              ? Center(
                  child: CircularProgressIndicator(
                    color: p.brandPrimary,
                  ),
                )
              : _errorMessage != null
                  ? _buildErrorView(p)
                  : RefreshIndicator(
                      color: p.brandPrimary,
                      onRefresh: _loadCheckStatus,
                      child: LayoutBuilder(
                        builder: (context, constraints) {
                          final isDesktopDevice = PlatformUtils.isDesktop;
                          // 对齐商城/局域网共享双栏阈值（kNanoStoreSplitBreakpoint = 640），
                          // 确保大屏手机横屏扣除 240px 侧栏后仍能进入双列布局。
                          final isWide = constraints.maxWidth >= 640;

                          return SingleChildScrollView(
                            physics: const BouncingScrollPhysics(),
                            child: (isDesktopDevice || constraints.maxWidth >= 540)
                                ? (isWide
                                    ? _buildDesktopLayout(
                                        context,
                                        p,
                                        constraints,
                                      )
                                    : _buildDesktopCompactLayout(
                                        context,
                                        p,
                                        constraints,
                                      ))
                                : _buildMobileLayout(context, p),
                          );
                        },
                      ),
                    ),

          // 撒花粒子全屏覆盖层（深色模式下取消）
          if (!_isDark)
            Positioned.fill(
              child: IgnorePointer(
                child: RepaintBoundary(
                  child: AnimatedBuilder(
                    animation: _confettiController,
                    builder: (context, _) {
                      final progress = _confettiController.value;
                      if (progress <= 0.0 || progress >= 1.0) {
                        return const SizedBox.shrink();
                      }
                      return CustomPaint(
                        painter: _ConfettiPainter(
                          progress: progress,
                          particles: _particles,
                          origin: _confettiOrigin,
                        ),
                      );
                    },
                  ),
                ),
              ),
            ),

          // 底部悬浮胶囊 Toast
          NanoFloatingToast(
            controller: _toastController,
            bottomPadding: 26.0,
            horizontalMargin: 20.0,
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            fontWeight: FontWeight.w600,
            animationDuration: const Duration(milliseconds: 350),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.22),
                blurRadius: 18,
                offset: const Offset(0, 6),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ─────────────────────────────────────────────────────────────
  // ── 移动端单列布局（与 HTML 原型 1:1 对齐） ──
  // ─────────────────────────────────────────────────────────────
  Widget _buildMobileLayout(BuildContext context, NanoPalette p) {
    const translateY = 84.0;
    final safeBottom = MediaQuery.paddingOf(context).bottom;

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // 顶部紫色渐变头图
            _buildMobileHeader(context, p),

            // 叠在头图上的各模块卡片（使用 NanoOverlapShift 消除 84px 幽灵占位）
            NanoOverlapShift(
              offsetY: -translateY,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildMainCheckinCard(p),
                  _buildRewardsSection(p),
                  _buildStatsSection(p),
                  _buildRulesSection(p),
                  SizedBox(height: safeBottom + 24.0),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ─────────────────────────────────────────────────────────────
  // ── 桌面端紧凑单列布局（窗口较窄或有侧边栏占用时保持优雅比例） ──
  // ─────────────────────────────────────────────────────────────
  Widget _buildDesktopCompactLayout(
    BuildContext context,
    NanoPalette p,
    BoxConstraints constraints,
  ) {
    final horizontalPadding =
        (constraints.maxWidth * 0.04).clamp(16.0, 28.0);

    return SafeArea(
      bottom: false,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 580),
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: horizontalPadding,
              vertical: 20,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildDesktopHeader(context, p),
                const SizedBox(height: 16),
                _buildMainCheckinCard(p, isDesktop: true),
                const SizedBox(height: 14),
                _buildRewardsSection(p, isDesktop: true),
                const SizedBox(height: 14),
                _buildStatsSection(p, isDesktop: true),
                const SizedBox(height: 14),
                _buildDesktopRulesCard(p),
                const SizedBox(height: 24),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ─────────────────────────────────────────────────────────────
  // ── 桌面端双列响应式布局（完美自适应宽屏 macOS / Windows） ──
  // ─────────────────────────────────────────────────────────────
  Widget _buildDesktopLayout(
    BuildContext context,
    NanoPalette p,
    BoxConstraints constraints,
  ) {
    final isCompact = constraints.maxWidth < 800;
    final horizontalPad = isCompact ? 18.0 : 28.0;
    final colGap = isCompact ? 14.0 : 20.0;

    return SafeArea(
      bottom: false,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1000),
          child: Padding(
            padding: EdgeInsets.fromLTRB(horizontalPad, 20, horizontalPad, 36),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // 桌面端顶栏通栏 Banner（全圆角卡片，不紧贴边缘）
                _buildDesktopHeader(context, p),
                SizedBox(height: isCompact ? 16 : 20),

                // 双列并排排版（弹性比例，自适应宽屏缩放）
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // 左列：签到大卡片 + 连续/累计天数小卡片（占 5 份）
                    Expanded(
                      flex: 5,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _buildMainCheckinCard(
                            p,
                            isDesktop: true,
                            isCompact: isCompact,
                          ),
                          SizedBox(height: isCompact ? 12 : 16),
                          _buildStatsSection(
                            p,
                            isDesktop: true,
                            isCompact: isCompact,
                          ),
                        ],
                      ),
                    ),
                    SizedBox(width: colGap),

                    // 右列：连续签到奖励网格 + 规则说明卡片（占 7 份）
                    Expanded(
                      flex: 7,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _buildRewardsSection(
                            p,
                            isDesktop: true,
                            isCompact: isCompact,
                          ),
                          SizedBox(height: isCompact ? 12 : 16),
                          _buildDesktopRulesCard(p, isCompact: isCompact),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// 错误提示视图
  Widget _buildErrorView(NanoPalette p) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(
              Icons.error_outline_rounded,
              size: 56,
              color: Colors.redAccent,
            ),
            const SizedBox(height: 16),
            Text(
              _errorMessage ?? t.general.serverErr,
              style: TextStyle(
                color: p.textMuted,
                fontSize: 15,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: _loadCheckStatus,
              style: FilledButton.styleFrom(
                backgroundColor: NanoColors.storePrimary,
                shape: const StadiumBorder(),
              ),
              child: Text(t.general.retry),
            ),
          ],
        ),
      ),
    );
  }

  String _formatHeaderDate(DateTime now) {
    final weekdays = t.checkIn.weekdays;
    final months = t.checkIn.months;
    final weekdayStr = weekdays[now.weekday % 7];
    final monthStr = months[now.month - 1];
    return t.checkIn.headerDate(
      weekday: weekdayStr,
      month: monthStr,
      day: now.day,
    );
  }

  static const LinearGradient _headerGradientLight = LinearGradient(
    begin: Alignment(-0.6, -0.9),
    end: Alignment(0.6, 0.9),
    colors: [
      Color(0xFFB09BFF),
      Color(0xFF9479FF),
      Color(0xFF7C5CF4),
    ],
    stops: [0.0, 0.55, 1.0],
  );

  static const LinearGradient _headerGradientDark = LinearGradient(
    begin: Alignment(-0.6, -0.9),
    end: Alignment(0.6, 0.9),
    colors: [
      Color(0xFF1E1348),
      Color(0xFF2B1C63),
      Color(0xFF372478),
    ],
    stops: [0.0, 0.55, 1.0],
  );

  Widget _buildHeaderBackButton(
    BuildContext context, {
    required bool isDark,
    required double size,
    required double iconSize,
  }) {
    return Padding(
      padding: const EdgeInsets.only(right: 10),
      child: NanoFocusable(
        focusShape: BoxShape.circle,
        focusRingColor: Colors.white,
        onTap: () => Navigator.of(context).pop(),
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: isDark ? const Color(0x520E0B1C) : const Color(0x33FFFFFF),
            border: isDark
                ? Border.all(color: const Color(0x33A78BFF), width: 1)
                : null,
          ),
          child: Icon(
            Icons.arrow_back_ios_new_rounded,
            color: isDark ? const Color(0xFFEAE3FF) : Colors.white,
            size: iconSize,
          ),
        ),
      ),
    );
  }

  Widget _buildHeaderDatePill(
    String dateStr, {
    required bool isDark,
    required EdgeInsets padding,
    required double fontSize,
    required FontWeight fontWeight,
    required Color lightBgColor,
  }) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: isDark ? const Color(0x520E0B1C) : lightBgColor,
        borderRadius: BorderRadius.circular(99),
        border: isDark
            ? Border.all(color: const Color(0x33A78BFF), width: 1)
            : null,
      ),
      child: Text(
        dateStr,
        style: TextStyle(
          fontSize: fontSize,
          color: isDark ? const Color(0xFFEAE3FF) : Colors.white,
          fontWeight: fontWeight,
        ),
      ),
    );
  }

  /// 移动端顶部紫色头图（.head）
  Widget _buildMobileHeader(BuildContext context, NanoPalette p) {
    final dateStr = _formatHeaderDate(DateTime.now());
    final topPadding = MediaQuery.paddingOf(context).top;
    final canPop = Navigator.of(context).canPop();
    final isDark = p.isDark;

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        gradient: isDark ? _headerGradientDark : _headerGradientLight,
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(36)),
      ),
      child: Stack(
        clipBehavior: Clip.hardEdge,
        children: [
          // 装饰背景圆 1 (右上: width 220, height 220, right -70, top -60)
          Positioned(
            right: -70,
            top: -60,
            child: Container(
              width: 220,
              height: 220,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: isDark
                    ? const Color(0x14A78BFF)
                    : const Color(0x1AFFFFFF),
              ),
            ),
          ),
          // 装饰背景圆 2 (左下: width 140, height 140, left -50, bottom -30)
          Positioned(
            left: -50,
            bottom: -30,
            child: Container(
              width: 140,
              height: 140,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: isDark
                    ? const Color(0x0DA78BFF)
                    : const Color(0x12FFFFFF),
              ),
            ),
          ),

          // 内容区
          Padding(
            padding: EdgeInsets.fromLTRB(24, topPadding + 22, 24, 120),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        if (canPop)
                          _buildHeaderBackButton(
                            context,
                            isDark: isDark,
                            size: 34,
                            iconSize: 16,
                          ),
                        Text(
                          t.menu.dailyCheckIn,
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                            color: isDark
                                ? const Color(0xFFF4F1FF)
                                : Colors.white,
                            letterSpacing: -0.3,
                          ),
                        ),
                      ],
                    ),
                    _buildHeaderDatePill(
                      dateStr,
                      isDark: isDark,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 5,
                      ),
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      lightBgColor: const Color(0x33FFFFFF),
                    ),
                  ],
                ),
                const SizedBox(height: 26),
                _buildTotalTrafficBlock(isDark: isDark),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// 桌面端通栏优雅 Banner（圆角卡片式）
  Widget _buildDesktopHeader(BuildContext context, NanoPalette p) {
    final dateStr = _formatHeaderDate(DateTime.now());
    final canPop = Navigator.of(context).canPop();
    final isDark = p.isDark;

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        gradient: isDark ? _headerGradientDark : _headerGradientLight,
        borderRadius: BorderRadius.circular(24),
        border: isDark
            ? Border.all(color: const Color(0x3DA78BFF), width: 1)
            : null,
        boxShadow: [
          BoxShadow(
            color: isDark
                ? const Color(0x52000000)
                : const Color(0xFF7C5CF4).withValues(alpha: 0.2),
            blurRadius: isDark ? 20 : 24,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Stack(
        clipBehavior: Clip.hardEdge,
        children: [
          Positioned(
            right: -50,
            top: -40,
            child: Container(
              width: 180,
              height: 180,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: isDark
                    ? const Color(0x14A78BFF)
                    : const Color(0x1AFFFFFF),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 22),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          if (canPop)
                            _buildHeaderBackButton(
                              context,
                              isDark: isDark,
                              size: 32,
                              iconSize: 15,
                            ),
                          Flexible(
                            child: Text(
                              t.menu.dailyCheckIn,
                              style: TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.w800,
                                color: isDark
                                    ? const Color(0xFFF4F1FF)
                                    : Colors.white,
                                letterSpacing: -0.3,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      _buildTotalTrafficBlock(isDark: isDark),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                _buildHeaderDatePill(
                  dateStr,
                  isDark: isDark,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 6,
                  ),
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  lightBgColor: const Color(0x38FFFFFF),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// 已领取流量统计数值块
  Widget _buildTotalTrafficBlock({required bool isDark}) {
    final labelColor = isDark
        ? const Color(0xFFD6CCF7)
        : const Color(0xCCFFFFFF);
    final valueColor = isDark ? const Color(0xFFF4F1FF) : Colors.white;
    final unitColor = isDark
        ? const Color(0xFFD6CCF7)
        : const Color(0xD9FFFFFF);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          t.checkIn.claimedTraffic,
          style: TextStyle(
            fontSize: 13,
            color: labelColor,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 2),
        ValueListenableBuilder<int>(
          valueListenable: _displayTotalMbNotifier,
          builder: (context, displayMb, _) {
            return FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Text(
                    displayMb >= 1024
                        ? _trimNumber(displayMb / 1024.0)
                        : '$displayMb',
                    style: TextStyle(
                      fontSize: 42,
                      fontWeight: FontWeight.w800,
                      color: valueColor,
                      letterSpacing: -1,
                      height: 1.1,
                    ),
                  ),
                  const SizedBox(width: 5),
                  Text(
                    displayMb >= 1024 ? 'GB' : 'MB',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: unitColor,
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ],
    );
  }

  /// 签到主卡片（.main）
  Widget _buildMainCheckinCard(
    NanoPalette p, {
    bool isDesktop = false,
    bool isCompact = false,
  }) {
    final signed = _isSigned;

    return Container(
      width: double.infinity,
      margin: isDesktop ? EdgeInsets.zero : const EdgeInsets.symmetric(horizontal: 16),
      padding: EdgeInsets.fromLTRB(
        isCompact ? 16 : 20,
        isDesktop ? (isCompact ? 20 : 24) : 28,
        isCompact ? 16 : 20,
        isCompact ? 18 : 22,
      ),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(28),
        border: p.isDark ? Border.all(color: p.borderSubtle) : null,
        boxShadow: [
          BoxShadow(
            color: p.isDark
                ? const Color(0x4005030D)
                : const Color(0xFF7C5CF4).withValues(alpha: 0.16),
            blurRadius: 36,
            offset: const Offset(0, 14),
          ),
        ],
      ),
      child: Column(
        children: [
          // 环形进度条与中心圆形大按钮（紧凑宽度下等比缩放，避免窄安全区溢出）
          FittedBox(
            fit: BoxFit.scaleDown,
            child: SizedBox(
              width: 196,
              height: 196,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  // 外圈进度环（隔离重绘）
                  RepaintBoundary(
                    child: AnimatedBuilder(
                      animation: _progressController,
                      builder: (context, _) {
                        return CustomPaint(
                          size: const Size(196, 196),
                          painter: _RingPainter(
                            progress: _progressController.value,
                            bgColor: p.isDark
                                ? const Color(0xFF2B2246)
                                : const Color(0xFFEEE9FF),
                            startColor: const Color(0xFFC6B8FF),
                            endColor: const Color(0xFF8A6EFF),
                            strokeWidth: 9.0,
                          ),
                        );
                      },
                    ),
                  ),

                  // 中心圆形交互按钮
                  _buildCenterButton(p, signed),
                ],
              ),
            ),
          ),

          // 细粒度倒计时提示（采用 ValueListenableBuilder 局部刷新）
          Padding(
            padding: const EdgeInsets.only(top: 18),
            child: ValueListenableBuilder<String>(
              valueListenable: _countdownNotifier,
              builder: (context, countdown, _) {
                return RichText(
                  text: TextSpan(
                    style: TextStyle(
                      fontSize: 13,
                      color: p.textMuted,
                      fontFamily: 'MiSans',
                    ),
                    children: [
                      TextSpan(
                        text: signed
                            ? t.checkIn.nextCheckInCountdown
                            : t.checkIn.checkInRemainingCountdown,
                      ),
                      TextSpan(
                        text: countdown,
                        style: TextStyle(
                          color: p.textPrimary,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.5,
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  /// 中心圆形大按钮
  Widget _buildCenterButton(NanoPalette p, bool signed) {
    if (signed) {
      return NanoFocusable(
        focusShape: BoxShape.circle,
        onTap: _handleCheckinClick,
        child: Container(
          key: _buttonKey,
          width: 160,
          height: 160,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: p.isDark ? const Color(0xFF12332B) : const Color(0xFFF1FBF7),
            border: Border.all(
              color:
                  p.isDark ? const Color(0xFF1E5C4B) : const Color(0xFFCFF3E5),
              width: 2.0,
            ),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              // 弹跳拇指动画 (对齐 CSS @keyframes pop: 0% scale 0.2 rotate -25deg -> 60% scale 1.18 rotate 8deg -> 100% scale 1.0 rotate 0deg)
              AnimatedBuilder(
                animation: _popController,
                builder: (context, child) {
                  final t = _popController.value;
                  final double scale;
                  final double rotDegrees;
                  if (t < 0.6) {
                    final p = t / 0.6;
                    scale = 0.2 + (1.18 - 0.2) * p;
                    rotDegrees = -25.0 + (8.0 - (-25.0)) * p;
                  } else {
                    final p = (t - 0.6) / 0.4;
                    scale = 1.18 + (1.0 - 1.18) * p;
                    rotDegrees = 8.0 + (0.0 - 8.0) * p;
                  }
                  return Transform.scale(
                    scale: scale,
                    child: Transform.rotate(
                      angle: rotDegrees * pi / 180.0,
                      child: child,
                    ),
                  );
                },
                child: Container(
                  width: 58,
                  height: 58,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: const LinearGradient(
                      begin: Alignment(-0.6, -0.8),
                      end: Alignment(0.8, 0.8),
                      colors: [Color(0xFF4FE0AE), Color(0xFF1FB383)],
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF1FB383).withValues(alpha: 0.5),
                        blurRadius: 18,
                        offset: const Offset(0, 8),
                      ),
                    ],
                  ),
                  child: const Icon(
                    Icons.thumb_up_alt_rounded,
                    color: Colors.white,
                    size: 26,
                  ),
                ),
              ),
              const SizedBox(height: 4),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  t.checkIn.signed,
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: p.isDark
                        ? const Color(0xFF34D399)
                        : const Color(0xFF1A9E76),
                    letterSpacing: 0.5,
                  ),
                ),
              ),
              const SizedBox(height: 2),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  t.checkIn.comeBackTomorrow,
                  style: TextStyle(
                    fontSize: 13,
                    color: (p.isDark
                            ? const Color(0xFF6EE7B7)
                            : const Color(0xFF1A9E76))
                        .withValues(alpha: 0.9),
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    // 未签到：呼吸脉冲效果与深紫径向渐变
    return RepaintBoundary(
      child: NanoFocusable(
        focusShape: BoxShape.circle,
        focusRingColor: Colors.white,
        onTap: _handleCheckinClick,
        onPressedChanged: (v) => _isButtonPressedNotifier.value = v,
        child: AnimatedBuilder(
          animation: Listenable.merge([_breathController, _isButtonPressedNotifier]),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                t.checkIn.checkIn,
                style: const TextStyle(
                  fontSize: 30,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                  letterSpacing: 2,
                ),
              ),
              const SizedBox(height: 5),
              Text(
                t.checkIn.claimReward(reward: _currentRewardText),
                style: TextStyle(
                  fontSize: 13,
                  color: Colors.white.withValues(alpha: 0.9),
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
          builder: (context, child) {
            final breathScale = (_isDark || _disableAnimations)
                ? 1.0
                : 1.0 + _breathController.value * 0.045;
            final currentScale =
                _isButtonPressedNotifier.value ? 0.95 : breathScale;

            return Transform.scale(
              scale: currentScale,
              child: Container(
                key: _buttonKey,
                width: 160,
                height: 160,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: const RadialGradient(
                    center: Alignment(-0.36, -0.5),
                    radius: 0.9,
                    colors: [
                      Color(0xFFB09BFF),
                      Color(0xFF9479FF),
                      Color(0xFF7C5CF4),
                    ],
                    stops: [0.0, 0.6, 1.0],
                  ),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.35),
                    width: 1.5,
                  ),
                  boxShadow: _isDark
                      ? null
                      : [
                          BoxShadow(
                            color: const Color(0xFF7C5CF4).withValues(
                              alpha: 0.55 + _breathController.value * 0.15,
                            ),
                            blurRadius: 26 + _breathController.value * 8,
                            offset: const Offset(0, 10),
                          ),
                        ],
                ),
                child: child,
              ),
            );
          },
        ),
      ),
    );
  }

  /// 连续签到奖励网格板块（.sec）
  Widget _buildRewardsSection(
    NanoPalette p, {
    bool isDesktop = false,
    bool isCompact = false,
  }) {
    final signed = _isSigned;
    final c = _doneInCycle;

    return Container(
      width: double.infinity,
      margin: isDesktop ? EdgeInsets.zero : const EdgeInsets.fromLTRB(16, 18, 16, 0),
      padding: isCompact
          ? const EdgeInsets.fromLTRB(12, 14, 12, 14)
          : const EdgeInsets.fromLTRB(14, 18, 14, 16),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(24),
        border: p.isDark ? Border.all(color: p.borderSubtle) : null,
        boxShadow: [
          BoxShadow(
            color: p.shadowColor,
            blurRadius: 20,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 标题行
          Padding(
            padding: EdgeInsets.fromLTRB(4, 0, 4, isCompact ? 10 : 14),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    t.checkIn.streakRewards,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: p.textPrimary,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: p.isDark ? p.surfaceSoft : const Color(0xFFEEE9FF),
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: Text(
                    t.checkIn.roundProgress(current: c),
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: p.brandPrimary,
                    ),
                  ),
                ),
              ],
            ),
          ),

          // 7天奖励网格（第1行 4 天，第2行 2 天 + 1个双倍大礼包，严格按 CSS Grid 4 列几何对齐）
          LayoutBuilder(
            builder: (context, constraints) {
              final double gap = isCompact ? 7.0 : 9.0;
              final double itemWidth = (constraints.maxWidth - gap * 3) / 4.0;
              final double cardHeight = max(itemWidth, isCompact ? 70.0 : 80.0);

              return Column(
                children: [
                  // 第一行：Day 1 ~ 4
                  Row(
                    children: [
                      for (int i = 0; i < 4; i++) ...[
                        if (i > 0) SizedBox(width: gap),
                        SizedBox(
                          width: itemWidth,
                          height: cardHeight,
                          child: _buildDayItem(
                            p: p,
                            dayIndex: i,
                            isDone: i < c,
                            isToday: !signed && i == c,
                            rewardMb: _rewards[i],
                          ),
                        ),
                      ],
                    ],
                  ),
                  SizedBox(height: gap),

                  // 第二行：Day 5, Day 6, Day 7 (大礼包严格跨 2 列 + 1 个 gap，与第一行垂直对齐)
                  Row(
                    children: [
                      // Day 5
                      SizedBox(
                        width: itemWidth,
                        height: cardHeight,
                        child: _buildDayItem(
                          p: p,
                          dayIndex: 4,
                          isDone: 4 < c,
                          isToday: !signed && 4 == c,
                          rewardMb: _rewards[4],
                        ),
                      ),
                      SizedBox(width: gap),

                      // Day 6
                      SizedBox(
                        width: itemWidth,
                        height: cardHeight,
                        child: _buildDayItem(
                          p: p,
                          dayIndex: 5,
                          isDone: 5 < c,
                          isToday: !signed && 5 == c,
                          rewardMb: _rewards[5],
                        ),
                      ),
                      SizedBox(width: gap),

                      // Day 7: 大礼包（使用 Expanded 自动吸附剩余宽度，彻底消除浮点舍入微差）
                      Expanded(
                        child: SizedBox(
                          height: cardHeight,
                          child: _buildBigDayItem(
                            p: p,
                            isDone: 6 < c,
                            isToday: !signed && 6 == c,
                            isCompact: isCompact,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  BoxDecoration _buildDoneDayDecoration({required bool isDark}) {
    return BoxDecoration(
      borderRadius: BorderRadius.circular(20),
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: isDark
            ? const [NanoColors.storeBtn1Dark, NanoColors.storeBtn2Dark]
            : const [Color(0xFFB09BFF), Color(0xFF9479FF)],
      ),
      border: isDark
          ? Border.all(color: const Color(0x47A78BFF), width: 1)
          : null,
    );
  }

  Widget _buildDoneCheckBadge({
    required bool isDark,
    required double size,
    required double fontSize,
  }) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: isDark ? const Color(0x3D0E0B1C) : const Color(0x38FFFFFF),
        border: isDark
            ? Border.all(color: const Color(0x33A78BFF), width: 1)
            : null,
      ),
      alignment: Alignment.center,
      child: Text(
        '✓',
        style: TextStyle(
          color: isDark ? const Color(0xFFF4F1FF) : Colors.white,
          fontSize: fontSize,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }

  /// 单个普通天数签到卡片（.d）
  Widget _buildDayItem({
    required NanoPalette p,
    required int dayIndex,
    required bool isDone,
    required bool isToday,
    required int rewardMb,
  }) {
    final BoxDecoration deco;
    final Color topTextColor;
    final Color bottomTextColor;
    final Widget iconWidget;

    // 动态优先读取服务端针对当天的配置流量
    final String rewardLabel;
    if (isToday &&
        _checkStatus?.nextRewardTraffic != null &&
        _checkStatus!.nextRewardTraffic.isNotEmpty) {
      rewardLabel = _checkStatus!.nextRewardTraffic
          .replaceAll(' ', '')
          .replaceAll('MB', 'M');
    } else {
      rewardLabel = rewardMb >= 1024
          ? '${_trimNumber(rewardMb / 1024.0)}GB'
          : '${rewardMb}M';
    }

    if (isDone) {
      deco = _buildDoneDayDecoration(isDark: p.isDark);
      topTextColor = p.isDark
          ? const Color(0xFFD6CCF7)
          : const Color(0xBFFFFFFF);
      bottomTextColor = p.isDark ? const Color(0xFFF4F1FF) : Colors.white;
      iconWidget = _buildDoneCheckBadge(
        isDark: p.isDark,
        size: 30,
        fontSize: 13,
      );
    } else {
      deco = BoxDecoration(
        color: isToday
            ? (p.isDark ? p.surfaceElevated : Colors.white)
            : (p.isDark ? p.surfaceSoft : const Color(0xFFF5F2FF)),
        borderRadius: BorderRadius.circular(20),
        border: isToday
            ? Border.all(color: p.brandPrimary, width: 1.5)
            : (p.isDark ? Border.all(color: p.borderSubtle) : null),
        boxShadow: isToday
            ? [
                BoxShadow(
                  color: p.brandPrimary.withValues(alpha: 0.32),
                  blurRadius: 14,
                  offset: const Offset(0, 4),
                ),
              ]
            : null,
      );
      topTextColor = p.textMuted;
      bottomTextColor = p.textPrimary;
      iconWidget = Container(
        width: 30,
        height: 30,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: p.isDark ? const Color(0xFF322857) : const Color(0xFFEEE9FF),
        ),
        alignment: Alignment.center,
        child: Text(
          '${dayIndex + 1}',
          style: TextStyle(
            color: p.brandPrimary,
            fontSize: 13,
            fontWeight: FontWeight.w800,
          ),
        ),
      );
    }

    return Stack(
      clipBehavior: Clip.none,
      alignment: Alignment.center,
      children: [
        Container(
          width: double.infinity,
          height: double.infinity,
          padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
          decoration: deco,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.center,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  t.checkIn.dayIndex(day: dayIndex + 1),
                  style: TextStyle(
                    fontSize: 11,
                    color: topTextColor,
                    fontWeight: FontWeight.w500,
                    height: 1.2,
                  ),
                ),
                const SizedBox(height: 3),
                iconWidget,
                const SizedBox(height: 3),
                Text(
                  rewardLabel,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: bottomTextColor,
                    height: 1.2,
                  ),
                ),
              ],
            ),
          ),
        ),
        if (isToday) _buildTodayBadge(),
      ],
    );
  }

  /// 第 7 天大礼包（.d.big，跨2列并排布局）
  Widget _buildBigDayItem({
    required NanoPalette p,
    required bool isDone,
    required bool isToday,
    bool isCompact = false,
  }) {
    final BoxDecoration deco;
    final Color topTextColor;
    final Color bottomTextColor;
    final Widget iconWidget;
    final double iconSize = isCompact ? 32.0 : 38.0;

    final String rewardLabel;
    if (isToday &&
        _checkStatus?.nextRewardTraffic != null &&
        _checkStatus!.nextRewardTraffic.isNotEmpty) {
      rewardLabel = _checkStatus!.nextRewardTraffic;
    } else {
      rewardLabel = _formatTraffic(_rewards[6]);
    }

    if (isDone) {
      deco = _buildDoneDayDecoration(isDark: p.isDark);
      topTextColor = p.isDark
          ? const Color(0xFFD6CCF7)
          : const Color(0xBFFFFFFF);
      bottomTextColor = p.isDark ? const Color(0xFFF4F1FF) : Colors.white;
      iconWidget = _buildDoneCheckBadge(
        isDark: p.isDark,
        size: iconSize,
        fontSize: isCompact ? 14 : 16,
      );
    } else {
      deco = BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: p.isDark
              ? const [Color(0xFF3D2C12), Color(0xFF2B1F0D)]
              : const [Color(0xFFFFF3D1), Color(0xFFFFE2A0)],
        ),
        border: isToday
            ? Border.all(color: p.brandPrimary, width: 1.5)
            : (p.isDark ? Border.all(color: const Color(0xFF66481F)) : null),
        boxShadow: isToday
            ? [
                BoxShadow(
                  color: p.brandPrimary.withValues(alpha: 0.32),
                  blurRadius: 14,
                  offset: const Offset(0, 4),
                ),
              ]
            : null,
      );
      topTextColor =
          p.isDark ? const Color(0xFFFBBF24) : const Color(0xFF9A6A10);
      bottomTextColor =
          p.isDark ? const Color(0xFFFDE68A) : const Color(0xFF6A4300);
      iconWidget = Container(
        width: iconSize,
        height: iconSize,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: p.isDark ? const Color(0xFF4D3816) : Colors.white,
        ),
        alignment: Alignment.center,
        child: Text(
          '🎁',
          style: TextStyle(fontSize: isCompact ? 15 : 18),
        ),
      );
    }

    return Stack(
      clipBehavior: Clip.none,
      alignment: Alignment.center,
      children: [
        Container(
          width: double.infinity,
          height: double.infinity,
          padding: EdgeInsets.symmetric(
            horizontal: isCompact ? 8 : 10,
            vertical: 6,
          ),
          decoration: deco,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              iconWidget,
              SizedBox(width: isCompact ? 8 : 10),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      t.checkIn.day7Gift,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                        color: topTextColor,
                      ),
                    ),
                    const SizedBox(height: 2),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        rewardLabel,
                        style: TextStyle(
                          fontSize: isCompact ? 16 : 18,
                          fontWeight: FontWeight.w700,
                          color: bottomTextColor,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        if (isToday) _buildTodayBadge(),
      ],
    );
  }

  /// “今天” 悬浮胶囊角标（.d.now::after）
  Widget _buildTodayBadge() {
    return Positioned(
      top: -8,
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: 8,
          vertical: 1.5,
        ),
        decoration: BoxDecoration(
          color: const Color(0xFF9479FF),
          borderRadius: BorderRadius.circular(99),
        ),
        child: Text(
          t.checkIn.today,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 10,
            fontWeight: FontWeight.w700,
            height: 1.2,
          ),
        ),
      ),
    );
  }

  /// 统计两列卡片（.stats）
  Widget _buildStatsSection(
    NanoPalette p, {
    bool isDesktop = false,
    bool isCompact = false,
  }) {
    final streak = _streakDays;
    final times = max(_totalTimes, streak);

    return Container(
      width: double.infinity,
      margin: isDesktop ? EdgeInsets.zero : const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: Row(
        children: [
          // 连续签到
          Expanded(
            child: _buildStatCard(
              p: p,
              title: t.checkIn.streakTitle,
              count: streak,
              icon: Icons.local_fire_department_rounded,
              gradientColors: const [Color(0xFFFFC470), Color(0xFFFF8A4C)],
              isCompact: isCompact,
            ),
          ),
          SizedBox(width: isCompact ? 10 : 12),

          // 累计签到
          Expanded(
            child: _buildStatCard(
              p: p,
              title: t.checkIn.totalTitle,
              count: times,
              icon: Icons.event_available_rounded,
              gradientColors: const [Color(0xFF4FE0AE), Color(0xFF1FB383)],
              isCompact: isCompact,
            ),
          ),
        ],
      ),
    );
  }

  /// 单个统计卡片（.st）
  Widget _buildStatCard({
    required NanoPalette p,
    required String title,
    required int count,
    required IconData icon,
    required List<Color> gradientColors,
    bool isCompact = false,
  }) {
    final iconBoxSize = isCompact ? 34.0 : 40.0;

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: isCompact ? 10 : 14,
        vertical: isCompact ? 10 : 12,
      ),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: p.border),
        boxShadow: [
          BoxShadow(
            color: p.shadowColor,
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: iconBoxSize,
            height: iconBoxSize,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(isCompact ? 11 : 13),
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: gradientColors,
              ),
            ),
            child: Icon(icon, color: Colors.white, size: isCompact ? 19 : 22),
          ),
          SizedBox(width: isCompact ? 8 : 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Text(
                        '$count',
                        style: TextStyle(
                          fontSize: isCompact ? 19 : 22,
                          fontWeight: FontWeight.w800,
                          color: p.textPrimary,
                          letterSpacing: -0.5,
                          height: 1.1,
                        ),
                      ),
                      const SizedBox(width: 3),
                      Text(
                        t.my.days,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: p.textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 1),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    title,
                    style: TextStyle(
                      fontSize: 12,
                      color: p.textMuted,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// 桌面端专属规则说明卡片
  Widget _buildDesktopRulesCard(NanoPalette p, {bool isCompact = false}) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: isCompact ? 14 : 18,
        vertical: isCompact ? 12 : 14,
      ),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: p.border),
        boxShadow: [
          BoxShadow(
            color: p.shadowColor,
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          Icon(
            Icons.info_outline_rounded,
            size: 20,
            color: p.textMuted,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              t.checkIn.rules,
              style: TextStyle(
                fontSize: 12,
                height: 1.6,
                color: p.textMuted,
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// 移动端规则说明文字（.rule）
  Widget _buildRulesSection(NanoPalette p) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 18, 24, 36),
      child: Text(
        t.checkIn.rules,
        style: TextStyle(
          fontSize: 12,
          height: 1.8,
          color: p.textMuted,
        ),
        textAlign: TextAlign.center,
      ),
    );
  }



}

/// 环形渐变进度条绘制器（严格对齐 SVG cx="98" cy="98" r="90"）
class _RingPainter extends CustomPainter {
  final double progress;
  final Color bgColor;
  final Color startColor;
  final Color endColor;
  final double strokeWidth;

  const _RingPainter({
    required this.progress,
    required this.bgColor,
    required this.startColor,
    required this.endColor,
    required this.strokeWidth,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    // 严格对齐 HTML 原型中的 SVG cx="98" cy="98" r="90"
    final radius = size.width == 196.0 && size.height == 196.0
        ? 90.0
        : (min(size.width, size.height) - strokeWidth) / 2;

    // 底色浅紫圆环 (.ring .bg)
    final bgPaint = Paint()
      ..color = bgColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;
    canvas.drawCircle(center, radius, bgPaint);

    // 渐变进度圆弧 (.ring .fg)
    if (progress > 0) {
      final rect = Rect.fromCircle(center: center, radius: radius);
      final fgPaint = Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [startColor, endColor],
        ).createShader(rect)
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.round;

      canvas.drawArc(
        rect,
        -pi / 2,
        2 * pi * progress.clamp(0.0, 1.0),
        false,
        fgPaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _RingPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.bgColor != bgColor ||
        oldDelegate.startColor != startColor ||
        oldDelegate.endColor != endColor ||
        oldDelegate.strokeWidth != strokeWidth;
  }
}

/// 撒花彩屑与冲击波数据
class _ConfettiParticle {
  final double dx;
  final double dy;
  final Color color;
  final bool isSpark;
  final bool isCircle;
  final double initialRotationRad;
  final double durationMs;

  _ConfettiParticle({
    required this.dx,
    required this.dy,
    required this.color,
    required this.isSpark,
    required this.isCircle,
    required this.initialRotationRad,
    required this.durationMs,
  });
}

/// 撒花彩屑与冲击波全屏绘制器
class _ConfettiPainter extends CustomPainter {
  final double progress;
  final List<_ConfettiParticle> particles;
  final Offset origin;

  _ConfettiPainter({
    required this.progress,
    required this.particles,
    required this.origin,
  });

  static const Cubic _cubicCurve = Cubic(0.12, 0.7, 0.3, 1.0);
  static const double _tumbleAngleRad = 240.0 * pi / 180.0;

  static final RRect _sparkRRect = RRect.fromRectAndRadius(
    const Rect.fromLTWH(-1.5, -7, 3, 14),
    const Radius.circular(2),
  );
  static final RRect _squareRRect = RRect.fromRectAndRadius(
    const Rect.fromLTWH(-4, -4, 8, 8),
    const Radius.circular(2),
  );

  static final Paint _particlePaint = Paint()..style = PaintingStyle.fill;
  static final Paint _ringPaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 3.0;

  @override
  void paint(Canvas canvas, Size size) {
    if (progress <= 0 || progress >= 1) return;

    final center = origin == Offset.zero
        ? Offset(size.width / 2, size.height * 0.38)
        : origin;

    final elapsedMs = progress * 1600.0;

    // 冲击波光环 (700ms ease-out 缩放淡出，对齐 HTML ring.animate)
    final ringProgress = (elapsedMs / 700.0).clamp(0.0, 1.0);
    if (ringProgress < 1.0) {
      final easedRing = Curves.easeOut.transform(ringProgress);
      final ringScale = 0.5 + easedRing * 6.5;
      final ringOpacity = (1.0 - easedRing) * 0.9;

      canvas.save();
      canvas.translate(center.dx, center.dy);
      canvas.scale(ringScale);
      _ringPaint.color = const Color(0xFFB7A5FF).withValues(alpha: ringOpacity);
      canvas.drawCircle(Offset.zero, 20.0, _ringPaint);
      canvas.restore();
    }

    // 彩色粒子 (60 颗带物理爆破、重力漂落与翻滚，对齐 HTML cubic-bezier(.12, .7, .3, 1))
    for (final p in particles) {
      final pProgress = (elapsedMs / p.durationMs).clamp(0.0, 1.0);
      if (pProgress >= 1.0) continue;

      final u = _cubicCurve.transform(pProgress);
      final double curX;
      final double curY;
      final double curRotRad;
      final double curScale;
      final double curOpacity;

      if (u <= 0.45) {
        final k = u / 0.45;
        curX = p.dx * 0.75 * k;
        curY = p.dy * 0.75 * k;
        curRotRad = p.initialRotationRad;
        curScale = 1.0;
        curOpacity = 1.0;
      } else {
        final k = (u - 0.45) / 0.55;
        curX = p.dx * 0.75 + (p.dx * 0.25) * k;
        curY = p.dy * 0.75 + (p.dy * 0.25 + 90.0) * k;
        curRotRad = p.isSpark
            ? p.initialRotationRad
            : (p.initialRotationRad + _tumbleAngleRad * k);
        curScale = 1.0 - 0.5 * k;
        curOpacity = 1.0 - k;
      }

      _particlePaint.color = p.color.withValues(alpha: curOpacity);

      canvas.save();
      canvas.translate(center.dx + curX, center.dy + curY);
      canvas.rotate(curRotRad);
      canvas.scale(curScale);

      if (p.isSpark) {
        canvas.drawRRect(_sparkRRect, _particlePaint);
      } else if (p.isCircle) {
        canvas.drawCircle(Offset.zero, 4.0, _particlePaint);
      } else {
        canvas.drawRRect(_squareRRect, _particlePaint);
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _ConfettiPainter oldDelegate) {
    return oldDelegate.progress != progress || oldDelegate.origin != origin;
  }
}
