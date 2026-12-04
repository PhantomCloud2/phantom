import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:phantom/gen/translations.g.dart';
import 'package:phantom/state/providers.dart';
import 'package:phantom/view/nano/routes.dart';
import 'package:phantom/view/nano/theme/nano_theme.dart';
import 'package:phantom/view/nano/widgets/nano_scale_tap.dart';

/// 移动端悬浮底栏底部安全留白（包含胶囊底栏占用高度及底部安全区）
/// 确保可滚动内容完全拉至底端时，内容不被悬浮底栏遮挡
/// [extra] 额外安全间距，默认 16.0
double getFloatingBottomNavPadding(BuildContext context, {double extra = 16.0}) {
  final bottomPadding = MediaQuery.paddingOf(context).bottom;
  // 当处于 Scaffold(extendBody: true) 且带有 NanoBottomNav 时，
  // Flutter Scaffold 会自动将底栏实际占用高度（含 SafeArea 与外边距，通常为 108.0 或 78.0）注入 padding.bottom
  if (bottomPadding >= 60.0) {
    return bottomPadding + extra;
  }
  // 降级兜底：未挂载在 extendBody 脚手架下或独立单测环境中
  final bottomSafeArea = bottomPadding > 0
      ? bottomPadding
      : MediaQuery.viewPaddingOf(context).bottom;
  final bottomMargin = bottomSafeArea > 0 ? 4.0 : 8.0;
  return 60.0 + 10.0 + bottomMargin + bottomSafeArea + extra;
}

/// Nano 专属悬浮白色圆角胶囊底栏
class NanoBottomNav extends ConsumerWidget {
  final int selectedIndex;

  const NanoBottomNav({
    super.key,
    required this.selectedIndex,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final (isOfflineMode, isLogin) = ref.watch(
      globalStoreProvider.select((s) => (s.isOfflineMode, s.isLogin)),
    );
    final bottomPadding = MediaQuery.paddingOf(context).bottom;
    final bottomMargin = bottomPadding > 0 ? 4.0 : 8.0;

    // 根据用户登录态与离线模式决定底部 Tab
    final List<NanoNavItem> items;
    if (isOfflineMode) {
      items = [
        NanoNavItem(
          index: 1,
          icon: Icons.shield_outlined,
          activeIcon: Icons.shield,
          label: t.menu.connect,
        ),
      ];
    } else if (isLogin) {
      items = [
        NanoNavItem(
          index: 0,
          icon: Icons.shopping_basket_outlined,
          activeIcon: Icons.shopping_basket,
          label: t.menu.store,
        ),
        NanoNavItem(
          index: 1,
          icon: Icons.shield_outlined,
          activeIcon: Icons.shield,
          label: t.menu.connect,
        ),
        NanoNavItem(
          index: 2,
          icon: Icons.person_outline,
          activeIcon: Icons.person,
          label: t.menu.my,
        ),
      ];
    } else {
      items = [
        NanoNavItem(
          index: 1,
          icon: Icons.shield_outlined,
          activeIcon: Icons.shield,
          label: t.menu.connect,
        ),
        NanoNavItem(
          index: 3,
          icon: Icons.login_outlined,
          activeIcon: Icons.login,
          label: t.auth.login.pageTitle,
        ),
        NanoNavItem(
          index: 4,
          icon: Icons.person_add_outlined,
          activeIcon: Icons.person_add,
          label: t.auth.register.pageTitle,
        ),
      ];
    }

    final p = NanoPalette.of(context);
    final isDark = p.isDark;

    return RepaintBoundary(
      child: SafeArea(
        top: false,
        child: Container(
          height: 60,
          margin: EdgeInsets.fromLTRB(20, 10, 20, bottomMargin),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(30),
            border: Border.all(
              color: isDark
                  ? const Color(0xFF342C56)
                  : const Color(0xFFEBE9F6),
              width: 1.0,
            ),
            boxShadow: [
              BoxShadow(
                color: isDark
                    ? const Color(0x66000000)
                    : const Color(0xFF000000).withValues(alpha: 0.06),
                blurRadius: 16,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(30),
            child: DecoratedBox(
              // 使用高不透明渐变替代 BackdropFilter(blur:16)，
              // 避免底层动画页面（首页/我的页）每帧触发全宽高斯模糊回读。
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: isDark
                      ? const [Color(0xF51D1732), Color(0xF2151027)]
                      : const [Color(0xFAFFFFFF), Color(0xF5F8F6FF)],
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: items.map((item) {
                  final isSelected = selectedIndex == item.index;
                  final icon = isSelected ? item.activeIcon : item.icon;
                  final label = item.label;
                  final activeColor = p.brandPrimary;
                  final inactiveColor = isDark
                      ? const Color(0xFF8A83A6)
                      : const Color(0xFF8E8E93);

                  return Expanded(
                    child: NanoFocusable(
                      focusBorderRadius: BorderRadius.circular(28),
                      onTap: () {
                        HapticFeedback.selectionClick();
                        final targetPath = nanoPaths[item.index];
                        if (targetPath != null) {
                          context.go(targetPath);
                        }
                      },
                      child: Center(
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: isSelected
                                ? (isDark
                                      ? const Color(0xFF2E2454)
                                      : const Color(0xFFF1EEFF))
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                icon,
                                color: isSelected ? activeColor : inactiveColor,
                                size: 22,
                              ),
                              const SizedBox(height: 2),
                              Text(
                                label,
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: isSelected
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                  color:
                                      isSelected ? activeColor : inactiveColor,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
