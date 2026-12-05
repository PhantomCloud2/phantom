import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:phantom/state/providers.dart';
import 'package:phantom/services/singbox/model/singbox_status.dart';

class ConnectButton extends ConsumerStatefulWidget {
  final double iconSize;
  final VoidCallback? onStateChanged;

  const ConnectButton({super.key, this.iconSize = 86.0, this.onStateChanged});

  @override
  ConsumerState<ConnectButton> createState() => _ConnectButtonState();
}

class _ConnectButtonState extends ConsumerState<ConnectButton>
    with TickerProviderStateMixin {
  // 动画控制器
  late AnimationController _pulseController;
  late AnimationController _rotationController;
  late AnimationController _scaleController;

  late Animation<double> _pulseAnimation;
  late Animation<double> _rotationAnimation;
  late Animation<double> _scaleAnimation;

  // 防止 onTap 异步逻辑被并发重入

  @override
  void initState() {
    super.initState();

    // 初始化动画控制器
    _pulseController = AnimationController(
      duration: const Duration(seconds: 2),
      vsync: this,
    );

    _rotationController = AnimationController(
      duration: const Duration(milliseconds: 800),
      vsync: this,
    );

    _scaleController = AnimationController(
      duration: const Duration(milliseconds: 200),
      vsync: this,
    );

    // 初始化动画
    _pulseAnimation = Tween<double>(begin: 1.0, end: 1.1).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );

    _rotationAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _rotationController, curve: Curves.elasticOut),
    );

    _scaleAnimation = Tween<double>(begin: 1.0, end: 0.95).animate(
      CurvedAnimation(parent: _scaleController, curve: Curves.easeInOut),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncPulseAnimation();
  }

  /// 根据 VPN 连接状态控制脉冲动画：
  ///   - 非 loading 状态 → 停止，空闲时不消耗 CPU
  ///   - starting / stopping / cd → 运行（loading 分支的圆点依赖它）
  void _syncPulseAnimation() {
    final sb = ref.read(singboxStateProvider);
    final isLoading =
        sb.status == const SingboxStatus.starting() ||
        sb.status == const SingboxStatus.stopping() ||
        sb.cd;
    if (!isLoading) {
      if (_pulseController.isAnimating) {
        _pulseController.stop();
        _pulseController.value = 0.0;
      }
    } else {
      if (!_pulseController.isAnimating) {
        _pulseController.repeat(reverse: true);
      }
    }
  }

  @override
  void dispose() {
    _pulseController.dispose();
    _rotationController.dispose();
    _scaleController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final sb = ref.watch(singboxStateProvider);

    // 每次 build 同步脉冲动画，确保 cd/status 变化时动画立即响应
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _syncPulseAnimation();
    });
    final ThemeData theme = Theme.of(context);
    final ColorScheme color = theme.colorScheme;
    final bool isDark = theme.brightness == Brightness.dark;

    final bool isStarting = sb.status == const SingboxStatus.starting();
    final bool isStopping = sb.status == const SingboxStatus.stopping();
    final bool isLoading = isStarting || isStopping || sb.cd;
    final bool isStared = sb.status == const SingboxStatus.started();
    final bool shouldDisableButton = isStopping || sb.isRestarting;

    // 外层只监听 _scaleAnimation（点击按压），主体内容作为静态 child 传入，
    // 避免脉冲/扩散动画每帧都重建整棵按钮树。
    return AnimatedBuilder(
      animation: _scaleAnimation,
      builder: (context, child) =>
          Transform.scale(scale: _scaleAnimation.value, child: child),
      child: Stack(
        alignment: Alignment.center,
        children: [
          // 主要按钮容器 —— 仅在 Provider 状态变化时重建，不受动画帧影响
          Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(50),
              boxShadow: isDark
                  ? null
                  : [
                      BoxShadow(
                        color: isStared
                            ? color.primary.withValues(alpha: 0.4)
                            : color.secondary.withValues(alpha: 0.4),
                        spreadRadius: 8,
                        blurRadius: 25,
                        offset: const Offset(0, 3),
                      ),
                      // 内阴影效果
                      if (isStared)
                        BoxShadow(
                          color: Colors.white.withValues(alpha: 0.1),
                          spreadRadius: -2,
                          blurRadius: 10,
                          offset: const Offset(0, -2),
                        ),
                    ],
            ),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 300),
              curve: Curves.easeInOut,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: isStared
                    ? RadialGradient(
                        colors: [
                          color.primary.withValues(alpha: 0.9),
                          color.primary,
                          color.primary.withBlue(
                            (color.primary.b * 255.0 * 0.8).round(),
                          ),
                        ],
                      )
                    : LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          color.secondary.withValues(alpha: 0.8),
                          color.secondary,
                        ],
                      ),
              ),
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  borderRadius: BorderRadius.circular(50),
                  onTapDown: (_) {
                    _scaleController.forward();
                    HapticFeedback.lightImpact();
                  },
                  onTapUp: (_) {
                    _scaleController.reverse();
                  },
                  onTapCancel: () {
                    _scaleController.reverse();
                  },
                  onTap: shouldDisableButton
                      ? null
                      : () async {
                          try {
                            // 触发旋转动画
                            _rotationController.forward().then((_) {
                              if (mounted) _rotationController.reset();
                            });

                            // 强烈触觉反馈
                            HapticFeedback.mediumImpact();

                            await sb.toggleService();
                            if (mounted) widget.onStateChanged?.call();
                          } catch (_) {
                            // The connection state exposes failures to the shell.
                          }
                        },
                  child: SizedBox(
                    width: widget.iconSize + 40,
                    height: widget.iconSize + 40,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        // 背景渐变圆圈（深色模式下取消）
                        if (!isDark)
                          Container(
                            width: widget.iconSize + 30,
                            height: widget.iconSize + 30,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: RadialGradient(
                                colors: [
                                  Colors.white.withValues(alpha: 0.1),
                                  Colors.transparent,
                                ],
                              ),
                            ),
                          ),
                        // 主图标
                        if (isLoading)
                          // 加载中：旋转环 + 脉冲圆点，独立 AnimatedBuilder
                          // 避免按钮外层在加载过渡时也重建
                          AnimatedBuilder(
                            animation: Listenable.merge([
                              _rotationAnimation,
                              _pulseAnimation,
                            ]),
                            builder: (context, _) => Stack(
                              alignment: Alignment.center,
                              children: [
                                // 旋转的外环
                                Transform.rotate(
                                  angle: _rotationAnimation.value * 8 * 3.14159,
                                  child: SizedBox(
                                    width: widget.iconSize + 10,
                                    height: widget.iconSize + 10,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 3.0,
                                      valueColor: AlwaysStoppedAnimation<Color>(
                                        Colors.white.withValues(alpha: 0.8),
                                      ),
                                    ),
                                  ),
                                ),
                                // 内部脉冲圆点
                                // clamp 防止 Cubic 曲线浮点误差导致 opacity 越界
                                AnimatedContainer(
                                  duration: const Duration(milliseconds: 500),
                                  width: 20,
                                  height: 20,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: Colors.white.withValues(
                                      alpha:
                                          (0.5 +
                                                  (_pulseAnimation.value -
                                                          1.0) *
                                                      5)
                                              .clamp(0.0, 1.0),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          )
                        else
                          AnimatedSwitcher(
                            duration: const Duration(milliseconds: 300),
                            transitionBuilder: (child, animation) {
                              return ScaleTransition(
                                scale: animation,
                                child: RotationTransition(
                                  turns: animation,
                                  child: child,
                                ),
                              );
                            },
                            child: Icon(
                              isStared
                                  ? Icons.power_settings_new
                                  : Icons.rocket_launch,
                              key: ValueKey(isStared),
                              size: widget.iconSize * 0.8,
                              color: Colors.white,
                              shadows: [
                                Shadow(
                                  color: Colors.black.withValues(alpha: 0.3),
                                  offset: const Offset(2, 2),
                                  blurRadius: 4,
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
