import 'package:material_ui/material_ui.dart';
import 'package:phantom/config/brand_config.dart';
import 'package:phantom/utils/platform_utils.dart';
import 'package:phantom/view/nano/pages/my/settings/nano_settings_art.dart';
import 'package:phantom/view/nano/pages/my/settings/nano_settings_tiles.dart';

class LegalDocSection {
  final String title;
  final List<String> paragraphs;
  final List<String>? checklistItems;

  const LegalDocSection({
    required this.title,
    this.paragraphs = const [],
    this.checklistItems,
  });
}

/// Nano 专属法律文档阅读脚手架（对齐 应用设置.html `.page` / `.hero.glass` / `.sc.glass` 明暗双色规范）
class NanoLegalDocScaffold extends StatelessWidget {
  final String pageTitle;
  final String docTitle;
  final String? lastUpdatedDate;
  final String? headerSummary;
  final IconData icon;
  final List<LegalDocSection> sections;

  const NanoLegalDocScaffold({
    super.key,
    required this.pageTitle,
    required this.docTitle,
    this.lastUpdatedDate,
    this.headerSummary,
    this.icon = Icons.description_rounded,
    required this.sections,
  });

  @override
  Widget build(BuildContext context) {
    final appName = BrandConfig.nano.appName;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final titleColor =
        isDark ? const Color(0xFFF4F1FF) : const Color(0xFF241C4A);
    final bodyColor =
        isDark ? const Color(0xFFB5AFD3) : const Color(0xFF5D577A);
    final mutedColor =
        isDark ? const Color(0xFF9D98BC) : const Color(0xFF8F8AB0);
    final checkColor =
        isDark ? const Color(0xFFA48FF6) : const Color(0xFF7C5CF2);

    final sectionNumbers = <int?>[];
    var counter = 0;
    for (final s in sections) {
      if (s.title.isNotEmpty) {
        counter++;
        sectionNumbers.add(counter);
      } else {
        sectionNumbers.add(null);
      }
    }

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: NanoSettingsBackground(
        child: SafeArea(
          bottom: false,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final isWide = constraints.maxWidth >= 640;
              final isDesktop = PlatformUtils.isDesktop || isWide;
              final maxContentWidth = isWide ? 680.0 : 520.0;
              final horizontalPadding = isWide ? 24.0 : 16.0;
              final safeBottom = MediaQuery.paddingOf(context).bottom;
              final bottomPadding = isDesktop ? 36.0 : (safeBottom + 28.0);

              return Align(
                alignment: Alignment.topCenter,
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: maxContentWidth),
                  child: ListView(
                    padding: EdgeInsets.fromLTRB(
                      horizontalPadding,
                      isDesktop ? 4 : 6,
                      horizontalPadding,
                      bottomPadding,
                    ),
                    physics: const BouncingScrollPhysics(),
                    children: [
                      NanoSubPageHeader(
                        title: pageTitle,
                        height: isDesktop ? 48 : 56,
                      ),
                      const SizedBox(height: 6),

                      // 顶部毛玻璃 Hero 卡片（对齐 HTML .hero.glass + .tile.solid）
                      NanoGlassCard(
                        borderRadius: 24,
                        padding: const EdgeInsets.fromLTRB(18, 20, 18, 16),
                        child: Column(
                          children: [
                            Container(
                              width: 50,
                              height: 50,
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(16),
                                gradient: const LinearGradient(
                                  colors: [
                                    Color(0xFFA47FF8),
                                    Color(0xFF7A6CF4),
                                  ],
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                ),
                                boxShadow: const [
                                  BoxShadow(
                                    color: Color(0x597C60F2),
                                    blurRadius: 18,
                                    offset: Offset(0, 8),
                                  ),
                                ],
                              ),
                              child: Center(
                                child: Icon(
                                  icon,
                                  size: 25,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                            const SizedBox(height: 12),
                            Text(
                              docTitle,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 19,
                                fontWeight: FontWeight.w800,
                                color: titleColor,
                              ),
                            ),
                            if (headerSummary != null &&
                                headerSummary!.isNotEmpty) ...[
                              const SizedBox(height: 5),
                              Text(
                                headerSummary!,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 13,
                                  color: mutedColor,
                                  height: 1.5,
                                ),
                              ),
                            ],
                            if (lastUpdatedDate != null &&
                                lastUpdatedDate!.isNotEmpty) ...[
                              const SizedBox(height: 4),
                              Text(
                                lastUpdatedDate!,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 12,
                                  color: mutedColor,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),

                      // 章节内容卡片（对齐 HTML .sc.glass 与数字渐变角标）
                      for (var i = 0; i < sections.length; i++)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: NanoGlassCard(
                            borderRadius: 20,
                            padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                if (sections[i].title.isNotEmpty) ...[
                                  Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.center,
                                    children: [
                                      if (sectionNumbers[i] != null) ...[
                                        Container(
                                          width: 22,
                                          height: 22,
                                          decoration: BoxDecoration(
                                            borderRadius:
                                                BorderRadius.circular(7),
                                            gradient: const LinearGradient(
                                              colors: [
                                                Color(0xFFA47FF8),
                                                Color(0xFF7A6CF4),
                                              ],
                                              begin: Alignment.topLeft,
                                              end: Alignment.bottomRight,
                                            ),
                                          ),
                                          child: Center(
                                            child: Text(
                                              '${sectionNumbers[i]}',
                                              style: const TextStyle(
                                                fontSize: 11.5,
                                                fontWeight: FontWeight.w700,
                                                color: Colors.white,
                                                height: 1.0,
                                              ),
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 9),
                                      ],
                                      Expanded(
                                        child: Text(
                                          sections[i].title,
                                          style: TextStyle(
                                            fontSize: 15.5,
                                            fontWeight: FontWeight.w700,
                                            color: titleColor,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 8),
                                ],
                                for (final p in sections[i].paragraphs)
                                  Padding(
                                    padding: const EdgeInsets.only(bottom: 6),
                                    child: Text(
                                      p.replaceAll('{appName}', appName),
                                      style: TextStyle(
                                        fontSize: 13.5,
                                        color: bodyColor,
                                        height: 1.65,
                                      ),
                                    ),
                                  ),
                                if (sections[i].checklistItems != null)
                                  for (final item
                                      in sections[i].checklistItems!)
                                    Padding(
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 3.5,
                                      ),
                                      child: Row(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Padding(
                                            padding:
                                                const EdgeInsets.only(top: 3),
                                            child: Icon(
                                              Icons.check_circle_rounded,
                                              size: 15.5,
                                              color: checkColor,
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          Expanded(
                                            child: Text(
                                              item.replaceAll(
                                                '{appName}',
                                                appName,
                                              ),
                                              style: TextStyle(
                                                fontSize: 13.5,
                                                color: bodyColor,
                                                height: 1.55,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                              ],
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
}
