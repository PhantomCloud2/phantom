import 'package:material_ui/material_ui.dart';
import 'package:phantom/config/brand_config.dart';
import 'package:phantom/gen/translations.g.dart';
import 'package:phantom/view/nano/pages/legal/legal_doc_scaffold.dart';

/// Nano 专属服务条款页面（紫白卡片排版风格）
class NanoTermsPage extends StatelessWidget {
  const NanoTermsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final appName = BrandConfig.nano.appName;

    return NanoLegalDocScaffold(
      pageTitle: t.terms.pageTitle,
      docTitle: t.terms.pageTitle,
      headerSummary: t.terms.headerSummary,
      icon: Icons.description_rounded,
      sections: [
        LegalDocSection(
          title: '',
          paragraphs: [
            t.terms.intro1(appName: appName),
            t.terms.intro2(appName: appName),
          ],
        ),
        LegalDocSection(
          title: t.terms.service.title,
          paragraphs: [
            t.terms.service.desc1(appName: appName),
            t.terms.service.desc2(appName: appName),
            t.terms.service.desc3(appName: appName),
            t.terms.service.desc4(appName: appName),
          ],
        ),
        LegalDocSection(
          title: t.terms.intellectualProperty.title,
          paragraphs: [
            t.terms.intellectualProperty.desc1,
            t.terms.intellectualProperty.desc2(appName: appName),
          ],
          checklistItems: [
            t.terms.intellectualProperty.item1(appName: appName),
            t.terms.intellectualProperty.item2(appName: appName),
          ],
        ),
        LegalDocSection(
          title: t.terms.prohibitions.title,
          paragraphs: [
            t.terms.prohibitions.intro1(appName: appName),
            t.terms.prohibitions.intro2(appName: appName),
            t.terms.prohibitions.additional1(appName: appName),
            t.terms.prohibitions.additional2,
          ],
        ),
        LegalDocSection(
          title: t.terms.disclaimer.title,
          paragraphs: [
            t.terms.disclaimer.desc1,
            t.terms.disclaimer.desc2(appName: appName),
          ],
        ),
        LegalDocSection(
          title: t.terms.applicableLaw.title,
          paragraphs: [
            t.terms.applicableLaw.desc,
          ],
        ),
        LegalDocSection(
          title: t.terms.changes.title,
          paragraphs: [
            t.terms.changes.desc,
          ],
        ),
      ],
    );
  }
}
