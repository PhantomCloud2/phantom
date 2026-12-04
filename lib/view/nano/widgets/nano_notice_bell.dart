import 'package:material_ui/material_ui.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:phantom/gen/translations.g.dart';
import 'package:phantom/state/providers.dart';
import 'package:phantom/view/nano/theme/nano_theme.dart';
import 'package:phantom/view/nano/widgets/nano_scale_tap.dart';

/// Nano 首页左上角通知铃铛按钮
///
/// 具备自感知状态管理（仅当登录且有待处理通知时显示，否则维持 36x36 占位以保持顶栏平衡）。
/// 具备白紫微渐变圆钮底座、紫色质感铃铛、红粉数字角标与一次性阻尼摇铃动画。
class NanoNoticeBell extends ConsumerStatefulWidget {
  final VoidCallback onTap;

  /// 可选的测试用覆盖数值（若为空则自动通过 globalStoreProvider 读取）
  final int? countOverride;

  const NanoNoticeBell({super.key, required this.onTap, this.countOverride});

  @override
  ConsumerState<NanoNoticeBell> createState() => _NanoNoticeBellState();
}

class _NanoNoticeBellState extends ConsumerState<NanoNoticeBell>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _swingAnimation;
  int _lastCount = 0;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    );

    // 衰减阻尼摆动曲线
    _swingAnimation = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween<double>(
          begin: 0.0,
          end: 0.22,
        ).chain(CurveTween(curve: Curves.easeOut)),
        weight: 15,
      ),
      TweenSequenceItem(
        tween: Tween<double>(
          begin: 0.22,
          end: -0.18,
        ).chain(CurveTween(curve: Curves.easeInOut)),
        weight: 20,
      ),
      TweenSequenceItem(
        tween: Tween<double>(
          begin: -0.18,
          end: 0.12,
        ).chain(CurveTween(curve: Curves.easeInOut)),
        weight: 20,
      ),
      TweenSequenceItem(
        tween: Tween<double>(
          begin: 0.12,
          end: -0.06,
        ).chain(CurveTween(curve: Curves.easeInOut)),
        weight: 20,
      ),
      TweenSequenceItem(
        tween: Tween<double>(
          begin: -0.06,
          end: 0.0,
        ).chain(CurveTween(curve: Curves.easeOut)),
        weight: 25,
      ),
    ]).animate(_controller);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _checkAndTriggerAnimation(int currentCount) {
    if (currentCount > 0 && currentCount != _lastCount) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _controller.forward(from: 0.0);
        }
      });
    }
    _lastCount = currentCount;
  }

  @override
  Widget build(BuildContext context) {
    final int count;
    if (widget.countOverride != null) {
      count = widget.countOverride!;
    } else {
      final isLogin = ref.watch(globalStoreProvider.select((s) => s.isLogin));
      if (!isLogin) {
        return const SizedBox(width: 36, height: 36);
      }
      final unpaid = ref.watch(
        globalStoreProvider.select((s) => s.unpaidOrdersCount),
      );
      final replied = ref.watch(
        globalStoreProvider.select((s) => s.repliedTicketsCount),
      );
      count = unpaid + replied;
    }

    if (count <= 0) {
      _lastCount = 0;
      return const SizedBox(width: 36, height: 36);
    }

    // 检查并触发动画
    _checkAndTriggerAnimation(count);

    final disableAnimations =
        MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    final p = NanoPalette.of(context);
    final isDark = p.isDark;
    final bellColor = isDark
        ? const Color(0xFFD0C2FF)
        : const Color(0xFF7958E8);

    return Tooltip(
      message: t.home.notify,
      child: NanoFocusable(
        focusShape: BoxShape.circle,
        onTap: widget.onTap,
        child: SizedBox(
            width: 36,
            height: 36,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                // 底座圆钮 (与 _buildFaqButton 严格保持一致的无开销装饰)
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: isDark
                          ? const [Color(0xFF282046), Color(0xFF1E1736)]
                          : const [Colors.white, Color(0xFFF6F2FF)],
                    ),
                    border: Border.all(
                      color: isDark
                          ? const Color(0xFF3E3368)
                          : const Color(0xD9DAD2F5),
                      width: 1,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: isDark
                            ? const Color(0x40000000)
                            : const Color(0x125239A0),
                        blurRadius: 10,
                        offset: const Offset(0, 3),
                      ),
                    ],
                  ),
                  alignment: Alignment.center,
                  child: disableAnimations
                      ? Icon(
                          Icons.notifications_rounded,
                          size: 19,
                          color: bellColor,
                        )
                      : AnimatedBuilder(
                          animation: _swingAnimation,
                          builder: (context, child) {
                            return Transform.rotate(
                              angle: _swingAnimation.value,
                              alignment: Alignment.topCenter,
                              child: child,
                            );
                          },
                          child: Icon(
                            Icons.notifications_rounded,
                            size: 19,
                            color: bellColor,
                          ),
                        ),
                ),

                // 右上角数字角标 Badge
                Positioned(
                  top: -3,
                  right: -3,
                  child: _buildBadge(count, isDark: isDark),
                ),
              ],
            ),
          ),
        ),
      );
  }

  Widget _buildBadge(int count, {required bool isDark}) {
    final text = count > 9 ? '9+' : '$count';
    return Container(
      constraints: const BoxConstraints(minWidth: 16, minHeight: 16),
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFFF5E62), Color(0xFFFF334B)],
        ),
        borderRadius: BorderRadius.circular(9),
        border: Border.all(
          color: isDark ? const Color(0xFF1C1633) : Colors.white,
          width: 1.5,
          strokeAlign: BorderSide.strokeAlignOutside,
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x33FF334B),
            blurRadius: 4,
            offset: Offset(0, 1.5),
          ),
        ],
      ),
      alignment: Alignment.center,
      child: Text(
        text,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 9.5,
          fontWeight: FontWeight.w700,
          height: 1.0,
          letterSpacing: -0.2,
        ),
      ),
    );
  }
}
