import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:phantom/gen/translations.g.dart';
import 'package:phantom/store/i18n.dart';
import 'package:provider/provider.dart';

class OnboardingPage extends StatefulWidget {
  const OnboardingPage({super.key});

  @override
  State<OnboardingPage> createState() => _OnboardingPageState();
}

class _OnboardingPageState extends State<OnboardingPage> {
  final PageController _pageController = PageController();
  int _currentPage = 0;
  final int _totalPages = 4;

  final List<Map<String, dynamic>> _pages = [
    {
      'type': 'language_selection',
    },
    {
      'title': t.onboarding.step.one.title,
      'description': t.onboarding.step.one.description,
      'icon': Icons.rocket_launch,
    },
    {
      'title': t.onboarding.step.two.title,
      'description': t.onboarding.step.two.description,
      'icon': Icons.speed,
    },
    {
      'title': t.onboarding.step.three.title,
      'description': t.onboarding.step.three.description,
      'icon': Icons.security,
    },
  ];

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _nextPage() {
    if (_currentPage < _totalPages - 1) {
      _pageController.nextPage(
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOut,
      );
    } else {
      // 完成引导，进入登录页面
      context.go('/home');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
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
                  if (_pages[index]['type'] == 'language_selection') {
                    return _buildLanguageSelectionPage();
                  }
                  return _buildPage(
                    _pages[index]['title'],
                    _pages[index]['description'],
                    _pages[index]['icon'],
                  );
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(24.0),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  // 页面指示器
                  Row(
                    children: List.generate(
                      _totalPages,
                      (index) => Container(
                        margin: const EdgeInsets.symmetric(horizontal: 4),
                        width: 10,
                        height: 10,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: _currentPage == index
                              ? Theme.of(context).colorScheme.primary
                              : Colors.grey.shade300,
                        ),
                      ),
                    ),
                  ),
                  // 下一步按钮
                  ElevatedButton.icon(
                    onPressed: _nextPage,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Theme.of(context).colorScheme.primary,
                      foregroundColor: Theme.of(context).colorScheme.onPrimary,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 24,
                        vertical: 12,
                      ),
                    ),
                    icon: const Icon(Icons.navigate_next),
                    iconAlignment: IconAlignment.end,
                    label: Text(_currentPage == _totalPages - 1
                        ? t.onboarding.start
                        : t.onboarding.next),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPage(String title, String description, IconData icon) {
    return Padding(
      padding: const EdgeInsets.all(32.0),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            icon,
            size: 120,
            color: Theme.of(context).colorScheme.primary,
            shadows: [
              Shadow(
                color: Theme.of(context).colorScheme.primary.withOpacity(0.3),
                offset: const Offset(-2.0, 2.0),
                blurRadius: 15.0,
              ),
            ],
          ),
          const SizedBox(height: 40),
          Text(
            title,
            style: const TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            description,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 16,
              color: Colors.grey.shade600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLanguageSelectionPage() {
    final i18n = Provider.of<I18nManager>(context, listen: false);

    return Padding(
      padding: const EdgeInsets.all(32.0),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.language,
            size: 120,
            color: Theme.of(context).colorScheme.primary,
            shadows: [
              Shadow(
                color: Theme.of(context).colorScheme.primary.withOpacity(0.3),
                offset: const Offset(-2.0, 2.0),
                blurRadius: 15.0,
              ),
            ],
          ),
          const SizedBox(height: 40),
          const Text(
            '选择语言 / Choose Language',
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            '请选择您的首选语言\nPlease select your preferred language',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 16,
              color: Colors.grey.shade600,
            ),
          ),
          const SizedBox(height: 40),
          ...i18n.supportedLocales
              .map((locale) => Container(
                    margin: const EdgeInsets.symmetric(vertical: 8),
                    constraints: const BoxConstraints(maxWidth: 300),
                    child: OutlinedButton(
                      onPressed: () async {
                        await i18n.changeLanguage(locale);
                        setState(() {});
                      },
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                            vertical: 16, horizontal: 24),
                        side: BorderSide(
                          color: i18n.currentLocale == locale
                              ? Theme.of(context).colorScheme.primary
                              : Colors.grey.shade300,
                          width: 2,
                        ),
                        backgroundColor: i18n.currentLocale == locale
                            ? Theme.of(context)
                                .colorScheme
                                .primary
                                .withOpacity(0.1)
                            : Colors.transparent,
                      ),
                      child: Row(
                        children: [
                          Icon(
                            i18n.currentLocale == locale
                                ? Icons.radio_button_checked
                                : Icons.radio_button_unchecked,
                            color: i18n.currentLocale == locale
                                ? Theme.of(context).colorScheme.primary
                                : Colors.grey.shade400,
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Text(
                              i18n.languageName(locale.languageCode),
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: i18n.currentLocale == locale
                                    ? FontWeight.w600
                                    : FontWeight.normal,
                                color: i18n.currentLocale == locale
                                    ? Theme.of(context).colorScheme.primary
                                    : Colors.black87,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ))
              .toList(),
        ],
      ),
    );
  }
}
