import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:phantom/gen/translations.g.dart';
import 'package:phantom/store/index.dart';
import 'package:phantom/store/sb.dart';
import 'package:phantom/singbox/model/singbox_status.dart';
import 'package:provider/provider.dart';

class ConnectButton extends StatefulWidget {
  final double iconSize;
  final VoidCallback? onStateChanged;

  const ConnectButton({
    super.key,
    this.iconSize = 86.0,
    this.onStateChanged,
  });

  @override
  State<ConnectButton> createState() => _ConnectButtonState();
}

class _ConnectButtonState extends State<ConnectButton>
    with TickerProviderStateMixin {
  bool isStared = false;
  bool isLoading = false;

  // 动画控制器
  late AnimationController _pulseController;
  late AnimationController _rotationController;
  late AnimationController _scaleController;
  late AnimationController _rippleController;

  late Animation<double> _pulseAnimation;
  late Animation<double> _rotationAnimation;
  late Animation<double> _scaleAnimation;
  late Animation<double> _rippleAnimation;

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

    _rippleController = AnimationController(
      duration: const Duration(milliseconds: 1500),
      vsync: this,
    );

    // 初始化动画
    _pulseAnimation = Tween<double>(
      begin: 1.0,
      end: 1.1,
    ).animate(CurvedAnimation(
      parent: _pulseController,
      curve: Curves.easeInOut,
    ));

    _rotationAnimation = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(CurvedAnimation(
      parent: _rotationController,
      curve: Curves.elasticOut,
    ));

    _scaleAnimation = Tween<double>(
      begin: 1.0,
      end: 0.95,
    ).animate(CurvedAnimation(
      parent: _scaleController,
      curve: Curves.easeInOut,
    ));

    _rippleAnimation = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(CurvedAnimation(
      parent: _rippleController,
      curve: Curves.easeOut,
    ));

    // 启动脉冲动画
    _pulseController.repeat(reverse: true);
  }

  @override
  void dispose() {
    _pulseController.dispose();
    _rotationController.dispose();
    _scaleController.dispose();
    _rippleController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    SingboxState sb = Provider.of<SingboxState>(context);
    final GlobalStore store = Provider.of<GlobalStore>(context);
    final ThemeData theme = Theme.of(context);
    final ColorScheme color = theme.colorScheme;

    final now = DateTime.now().millisecondsSinceEpoch;
    final expiredAtRaw = store.sub?.expiredAt;
    final isPermanent = expiredAtRaw == null;
    final expAt = DateTime.fromMillisecondsSinceEpoch((expiredAtRaw ?? 0) * 1000);
    final exp =
      ((expAt.millisecondsSinceEpoch - now) / (1000 * 60 * 60 * 24)).floor();

    final isStarting = sb.status == const SingboxStatus.starting();
    final isStopping = sb.status == const SingboxStatus.stopping();
    final shouldDisableButton = isStopping || (sb.cd && !isStarting);

    // 更新状态
    setState(() {
      isLoading = (sb.status == const SingboxStatus.starting() ||
              sb.status == const SingboxStatus.stopping()) ||
          sb.cd;
      sb.cd = false;
      isStared = sb.status == const SingboxStatus.started();
    });

    return AnimatedBuilder(
        animation: Listenable.merge([
          _pulseAnimation,
          _rotationAnimation,
          _scaleAnimation,
          _rippleAnimation,
        ]),
        builder: (context, child) {
          return Transform.scale(
              scale: _scaleAnimation.value,
              child: Stack(alignment: Alignment.center, children: [
                // 外层脉冲光环
                if (isStared && !isLoading)
                  Transform.scale(
                    scale: _pulseAnimation.value,
                    child: Container(
                      width: widget.iconSize + 50,
                      height: widget.iconSize + 50,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: color.primary.withOpacity(0.3),
                          width: 2,
                        ),
                      ),
                    ),
                  ),

                // 点击连接时的扩散圆环
                if (_rippleAnimation.value > 0)
                  Transform.scale(
                    scale: _rippleAnimation.value * 2,
                    child: Container(
                      width: widget.iconSize + 40,
                      height: widget.iconSize + 40,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: color.primary
                              .withOpacity(1 - _rippleAnimation.value),
                          width: 3,
                        ),
                      ),
                    ),
                  ),

                // 主要按钮容器
                Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(50),
                      boxShadow: [
                        BoxShadow(
                          color: isStared
                              ? color.primary.withOpacity(0.4)
                              : color.secondary.withOpacity(0.4),
                          spreadRadius: 8,
                          blurRadius: 25,
                          offset: const Offset(0, 3),
                        ),
                        // 内阴影效果
                        if (isStared)
                          BoxShadow(
                            color: Colors.white.withOpacity(0.1),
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
                                    color.primary.withOpacity(0.9),
                                    color.primary,
                                    color.primary.withBlue(
                                      (color.primary.blue * 0.8).round(),
                                    ),
                                  ],
                                )
                              : LinearGradient(
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                  colors: [
                                    color.secondary.withOpacity(0.8),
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
                                        // 触发旋转动画
                                        _rotationController.forward().then((_) {
                                          _rotationController.reset();
                                        });

                                        // 强烈触觉反馈
                                        HapticFeedback.mediumImpact();

                                        final isFlowUsedUp =
                                            (store.flowData['remainFlow'] ??
                                                    0) <=
                                                0;

                                        // 检查是否有有效的订阅（永久有效或未过期）
                                        final hasValidSubscription =
                                          store.sub?.plan?.name.isNotEmpty == true &&
                                          (isPermanent || exp >= 0);

                                        if (!hasValidSubscription ||
                                            isFlowUsedUp) {
                                          // 错误状态的动画
                                          _scaleController.forward().then((_) {
                                            _scaleController.reverse();
                                          });

                                          showDialog(
                                            context: context,
                                            builder: (context) {
                                              return AlertDialog(
                                                title: Text(t.general.error),
                                                content: Text(isFlowUsedUp
                                                    ? t.connection.flowUsedUp
                                                    : t.connection
                                                        .noPlanOrExpired),
                                                actions: [
                                                  TextButton(
                                                    onPressed: () =>
                                                        Navigator.of(context)
                                                            .pop(),
                                                    child:
                                                        Text(t.general.cancel),
                                                  ),
                                                  TextButton(
                                                    onPressed: () {
                                                      Navigator.of(context)
                                                          .pop();
                                                      context.go('/store');
                                                    },
                                                    child: Text(
                                                        t.connection.toStore),
                                                  ),
                                                ],
                                              );
                                            },
                                          );
                                        } else {
                                          // 成功连接时触发扩散动画
                                          if (!isStared && !isStarting) {
                                            _rippleController
                                                .forward()
                                                .then((_) {
                                              _rippleController.reset();
                                            });

                                            setState(() {
                                              sb.cd = true;
                                            });
                                            debugPrint('isLoading: $isLoading');
                                            await Future.delayed(
                                                const Duration(seconds: 1));
                                          }
                                          sb.toggleService();

                                          // 通知父组件状态变化
                                          if (widget.onStateChanged != null) {
                                            widget.onStateChanged!();
                                          }
                                        }
                                      },
                                child: SizedBox(
                                    width: widget.iconSize + 40,
                                    height: widget.iconSize + 40,
                                    child: Stack(
                                        alignment: Alignment.center,
                                        children: [
                                          // 背景渐变圆圈
                                          Container(
                                            width: widget.iconSize + 30,
                                            height: widget.iconSize + 30,
                                            decoration: BoxDecoration(
                                              shape: BoxShape.circle,
                                              gradient: RadialGradient(
                                                colors: [
                                                  Colors.white.withOpacity(0.1),
                                                  Colors.transparent,
                                                ],
                                              ),
                                            ),
                                          ),
                                          // 主图标
                                          if (isLoading)
                                            Stack(
                                              alignment: Alignment.center,
                                              children: [
                                                // 旋转的外环
                                                Transform.rotate(
                                                  angle:
                                                      _rotationAnimation.value *
                                                          8 *
                                                          3.14159,
                                                  child: SizedBox(
                                                    width: widget.iconSize + 10,
                                                    height:
                                                        widget.iconSize + 10,
                                                    child:
                                                        CircularProgressIndicator(
                                                      strokeWidth: 3.0,
                                                      valueColor:
                                                          AlwaysStoppedAnimation<
                                                              Color>(
                                                        Colors.white
                                                            .withOpacity(0.8),
                                                      ),
                                                    ),
                                                  ),
                                                ),
                                                // 内部脉冲圆点
                                                AnimatedContainer(
                                                  duration: const Duration(
                                                      milliseconds: 500),
                                                  width: 20,
                                                  height: 20,
                                                  decoration: BoxDecoration(
                                                    shape: BoxShape.circle,
                                                    color: Colors.white
                                                        .withOpacity(
                                                      0.5 +
                                                          (_pulseAnimation
                                                                      .value -
                                                                  1.0) *
                                                              5,
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            )
                                          else
                                            AnimatedSwitcher(
                                              duration: const Duration(
                                                  milliseconds: 300),
                                              transitionBuilder:
                                                  (child, animation) {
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
                                                    color: Colors.black
                                                        .withOpacity(0.3),
                                                    offset: const Offset(2, 2),
                                                    blurRadius: 4,
                                                  ),
                                                ],
                                              ),
                                            ),
                                        ]))))))
              ]));
        });
  }
}
