import 'package:material_ui/material_ui.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:phantom/config/brand_config.dart';
import 'package:phantom/gen/translations.g.dart';
import 'package:phantom/view/nano/theme/nano_theme.dart';
import 'package:phantom/view/nano/widgets/nano_desktop_background.dart';

/// Nano 专属常见问题 (FAQ) 页面（紫白手风琴卡片设计，与连接页面FAQ弹窗对齐）
class NanoQuestionsPage extends ConsumerStatefulWidget {
  const NanoQuestionsPage({super.key});

  @override
  ConsumerState<NanoQuestionsPage> createState() =>
      _NanoQuestionsPageState();
}

class _NanoQuestionsPageState extends ConsumerState<NanoQuestionsPage> {
  final Set<int> _openIndexes = {};

  void _toggleIndex(int index) {
    setState(() {
      if (_openIndexes.contains(index)) {
        _openIndexes.remove(index);
      } else {
        _openIndexes.add(index);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final faqList = t.questions.faqList;
    final p = NanoPalette.of(context);
    final isDark = p.isDark;
    final showDesktopBg = NanoDesktopBackgroundScope.isActiveOf(context);
    final pageGradient = LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: isDark
          ? const [Color(0xFF221748), Color(0xFF141026), Color(0xFF0E0B1C)]
          : const [Color(0xFFF2EDFF), Color(0xFFF9F6FF), Colors.white],
      stops: const [0.0, 0.25, 0.6],
    );

    return Container(
      decoration: BoxDecoration(
        color: showDesktopBg ? Colors.transparent : p.bgCanvas,
        gradient: showDesktopBg
            ? nanoTranslucentGradient(pageGradient)
            : pageGradient,
      ),
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          scrolledUnderElevation: 0,
          leading: IconButton(
            icon: Icon(
              Icons.arrow_back_ios_new_rounded,
              size: 18,
              color: p.brandPrimary,
            ),
            onPressed: () => Navigator.of(context).pop(),
          ),
          centerTitle: true,
          title: Text(
            t.connection.faqTitle,
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w600,
              color: p.textPrimary,
              letterSpacing: -0.3,
            ),
          ),
        ),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 540),
            child: ListView.builder(
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 30),
              itemCount: faqList.length + 2,
              itemBuilder: (context, index) {
                // Tip Box at the top
                if (index == 0) {
                  return Container(
                    margin: const EdgeInsets.only(bottom: 16),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 13,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: isDark
                            ? const [Color(0xFF29214A), Color(0xFF221B3D)]
                            : const [Color(0xFFF1EDFF), Color(0xFFFAF8FF)],
                      ),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: isDark
                            ? const Color(0xFF3D3268)
                            : const Color(0xFFE9E2FB),
                        width: 1,
                      ),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 20,
                          height: 20,
                          decoration: BoxDecoration(
                            color: isDark
                                ? const Color(0xFF392E66)
                                : const Color(0xFFE7DFFF),
                            borderRadius: BorderRadius.circular(7),
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            '✦',
                            style: TextStyle(
                              color: p.brandPrimary,
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            t.connection.faqTip,
                            style: TextStyle(
                              fontSize: 11,
                              color: p.textSecondary,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                }

                // Footer at the bottom
                if (index == faqList.length + 1) {
                  return Padding(
                    padding: const EdgeInsets.only(top: 14, bottom: 8),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          width: 5,
                          height: 5,
                          decoration: const BoxDecoration(
                            shape: BoxShape.circle,
                            color: Color(0xFF9B82EB),
                            boxShadow: [
                              BoxShadow(
                                color: Color(0x1F9B82EB),
                                spreadRadius: 3,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 7),
                        Text(
                          '${BrandConfig.appName} · ${t.connection.faqFooter}',
                          style: TextStyle(
                            fontSize: 10,
                            color: p.textMuted,
                          ),
                        ),
                      ],
                    ),
                  );
                }

                final faq = faqList[index - 1];
                final isOpen = _openIndexes.contains(index - 1);

                return Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  decoration: BoxDecoration(
                    color: isDark
                        ? (isOpen
                              ? const Color(0xFF261F45)
                              : const Color(0xFF1C1732))
                        : (isOpen ? const Color(0xFFFAF7FF) : Colors.white),
                    borderRadius: BorderRadius.circular(15),
                    border: Border.all(
                      color: isDark
                          ? (isOpen
                                ? const Color(0xFF6B54BA)
                                : const Color(0xFF332B54))
                          : (isOpen
                                ? const Color(0xFFD4C7F4)
                                : const Color(0xFFEBE6F3)),
                      width: 1,
                    ),
                    boxShadow: isDark
                        ? null
                        : [
                            BoxShadow(
                              color: isOpen
                                  ? const Color(0x136542FF)
                                  : const Color(0x0944317D),
                              blurRadius: isOpen ? 15 : 10,
                              offset: const Offset(0, 3),
                            ),
                          ],
                  ),
                  child: Column(
                    children: [
                      InkWell(
                        borderRadius: BorderRadius.circular(15),
                        onTap: () => _toggleIndex(index - 1),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 14,
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              // Q Badge
                              Container(
                                width: 21,
                                height: 21,
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    colors: isDark
                                        ? const [
                                            Color(0xFF33285C),
                                            Color(0xFF2A214C),
                                          ]
                                        : const [
                                            Color(0xFFF1ECFF),
                                            Color(0xFFE8E0FF),
                                          ],
                                  ),
                                  borderRadius: BorderRadius.circular(7),
                                  border: Border.all(
                                    color: isDark
                                        ? const Color(0xFF4A3D7D)
                                        : const Color(0xFFE4DAFB),
                                    width: 1,
                                  ),
                                ),
                                alignment: Alignment.center,
                                child: Text(
                                  'Q',
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w800,
                                    color: p.brandPrimary,
                                    height: 1.1,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              // Question Text
                              Expanded(
                                child: Text(
                                  faq.q,
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    color: isOpen
                                        ? p.brandPrimary
                                        : p.textPrimary,
                                    height: 1.4,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              // + / - toggle button
                              Container(
                                width: 24,
                                height: 24,
                                decoration: BoxDecoration(
                                  gradient: isOpen
                                      ? const LinearGradient(
                                          colors: [
                                            Color(0xFFA38AFF),
                                            Color(0xFF7656DF),
                                          ],
                                        )
                                      : LinearGradient(
                                          colors: isDark
                                              ? const [
                                                  Color(0xFF2E2552),
                                                  Color(0xFF261F45),
                                                ]
                                              : const [
                                                  Color(0xFFF2EDFF),
                                                  Color(0xFFEAE3FF),
                                                ],
                                        ),
                                  borderRadius: BorderRadius.circular(8),
                                  border: isOpen
                                      ? null
                                      : Border.all(
                                          color: isDark
                                              ? const Color(0xFF453975)
                                              : const Color(0xCCD8CFFA),
                                          width: 1,
                                        ),
                                ),
                                alignment: Alignment.center,
                                child: Text(
                                  isOpen ? '−' : '+',
                                  style: TextStyle(
                                    fontSize: isOpen ? 16 : 15,
                                    fontWeight: FontWeight.w600,
                                    color: isOpen
                                        ? Colors.white
                                        : (isDark
                                              ? const Color(0xFFB59FFF)
                                              : const Color(0xFF8065D9)),
                                    height: 1.0,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      // Answer collapsible
                      AnimatedCrossFade(
                        firstChild: const SizedBox(width: double.infinity),
                        secondChild: Padding(
                          padding: const EdgeInsets.fromLTRB(14, 0, 15, 14),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // A Badge
                              Container(
                                width: 19,
                                height: 19,
                                margin: const EdgeInsets.only(top: 2),
                                decoration: BoxDecoration(
                                  color: p.surfaceSoft,
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                alignment: Alignment.center,
                                child: Text(
                                  'A',
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w800,
                                    color: p.brandPrimary,
                                    height: 1.1,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  faq.a,
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: p.textSecondary,
                                    height: 1.7,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        crossFadeState: isOpen
                            ? CrossFadeState.showSecond
                            : CrossFadeState.showFirst,
                        duration: const Duration(milliseconds: 250),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}
