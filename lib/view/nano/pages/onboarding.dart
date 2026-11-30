import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:phantom/gen/translations.g.dart';
import 'package:phantom/state/providers.dart';
import 'package:phantom/utils/platform_utils.dart';
import 'package:phantom/view/nano/pages/auth/nano_auth_widgets.dart';
import 'package:phantom/view/nano/theme/nano_theme.dart';

/// Nano 专属新手引导页（立体柔光球体图标与紫蓝渐变操作按钮）
class NanoOnboardingPage extends ConsumerStatefulWidget {
  const NanoOnboardingPage({super.key});

  @override
  ConsumerState<NanoOnboardingPage> createState() => _NanoOnboardingPageState();
}

class _NanoOnboardingPageState extends ConsumerState<NanoOnboardingPage> {
  final PageController _pageController = PageController();
  int _currentPage = 0;
  final int _totalPages = 3;

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _completeOnboarding() async {
    context.go('/home');
    await ref.read(bootstrapControllerProvider).finishOnboarding();
  }

  Future<void> _nextPage() async {
    if (_currentPage < _totalPages - 1) {
      _pageController.nextPage(
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOut,
      );
    } else {
      await _completeOnboarding();
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDesktop =
        PlatformUtils.isDesktop || MediaQuery.sizeOf(context).width >= 540;
    final List<Map<String, dynamic>> pages = [
      {
        'title': t.onboarding.step.one.title,
        'description': t.onboarding.step.one.description,
        'icon': Icons.rocket_launch_rounded,
      },
      {
        'title': t.onboarding.step.two.title,
        'description': t.onboarding.step.two.description,
        'icon': Icons.speed_rounded,
      },
      {
        'title': t.onboarding.step.three.title,
        'description': t.onboarding.step.three.description,
        'icon': Icons.shield_rounded,
      },
    ];

    return Scaffold(
      backgroundColor: const Color(0xFFFAF9FE),
      body: Stack(
        children: [
          // ── 背景微紫柔和漫反射环境光晕 ──
          Positioned(
            top: -60,
            right: -60,
            child: Container(
              width: 260,
              height: 260,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const Color(0xFF6F32E8).withValues(alpha: 0.05),
              ),
            ),
          ),
          Positioned(
            bottom: -80,
            left: -80,
            child: Container(
              width: 280,
              height: 280,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const Color(0xFF6F32E8).withValues(alpha: 0.04),
              ),
            ),
          ),

          SafeArea(
            child: Column(
              children: [
                // ── 顶部跳过按钮 ──
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      if (_currentPage < _totalPages - 1)
                        TextButton(
                          onPressed: _completeOnboarding,
                          style: TextButton.styleFrom(
                            foregroundColor: NanoColors.textSecondary,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                          ),
                          child: Text(
                            t.onboarding.skip,
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        )
                      else
                        const SizedBox(height: 48),
                    ],
                  ),
                ),

                // ── PageView 页面内容 ──
                Expanded(
                  child: PageView.builder(
                    controller: _pageController,
                    itemCount: _totalPages,
                    onPageChanged: (int page) {
                      setState(() {
                        _currentPage = page;
                      });
                    },
                    itemBuilder: (context, index) {
                      return _buildPage(
                        pages[index]['title'] as String,
                        pages[index]['description'] as String,
                        pages[index]['icon'] as IconData,
                      );
                    },
                  ),
                ),

                // ── 底部指示器与操作按钮 ──
                Padding(
                  padding: const EdgeInsets.fromLTRB(28, 16, 28, 28),
                  child: Column(
                    children: [
                      // 页面动态胶囊指示器
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: List.generate(
                          _totalPages,
                          (index) {
                            final isActive = _currentPage == index;
                            return AnimatedContainer(
                              duration: const Duration(milliseconds: 250),
                              curve: Curves.easeOut,
                              margin: const EdgeInsets.symmetric(horizontal: 4),
                              width: isActive ? 24 : 8,
                              height: 8,
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(4),
                                color: isActive
                                    ? NanoColors.primaryPurple
                                    : const Color(0xFFE2E2F0),
                              ),
                            );
                          },
                        ),
                      ),
                      const SizedBox(height: 28),

                      // 下一步 / 立即开始按钮
                      Center(
                        child: ConstrainedBox(
                          constraints: BoxConstraints(
                            maxWidth: isDesktop ? 360.0 : double.infinity,
                          ),
                          child: NanoGradientArrowButton(
                            text: _currentPage == _totalPages - 1
                                ? t.onboarding.start
                                : t.onboarding.next,
                            onPressed: _nextPage,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPage(String title, String description, IconData icon) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // ── 立体紫白柔光球形徽章 ──
              Container(
                width: 140,
                height: 140,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: const RadialGradient(
                    center: Alignment(-0.25, -0.25),
                    radius: 0.9,
                    colors: [
                      Color(0xFFFFFFFF),
                      Color(0xFFF3EFFF),
                      Color(0xFFE7DFFE),
                    ],
                    stops: [0.0, 0.65, 1.0],
                  ),
                  border: Border.all(
                    color: Colors.white,
                    width: 3.0,
                  ),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x246F32E8),
                      blurRadius: 28,
                      offset: Offset(0, 10),
                    ),
                    BoxShadow(
                      color: Colors.white,
                      blurRadius: 10,
                      offset: Offset(0, -3),
                    ),
                  ],
                ),
                child: Center(
                  child: Icon(
                    icon,
                    size: 60,
                    color: NanoColors.primaryPurple,
                  ),
                ),
              ),
              const SizedBox(height: 48),

              // ── 标题 ──
              Text(
                title,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                  color: NanoColors.textPrimary,
                  letterSpacing: -0.3,
                ),
              ),
              const SizedBox(height: 16),

              // ── 描述说明 ──
              Text(
                description,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 15,
                  color: NanoColors.textSecondary,
                  height: 1.5,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
