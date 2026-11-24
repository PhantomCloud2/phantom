import 'package:material_ui/material_ui.dart';
import 'package:phantom/config/brand_config.dart';
import 'package:phantom/gen/translations.g.dart';
import 'package:phantom/view/nano/pages/legal/legal_doc_scaffold.dart';

/// Nano 专属隐私政策页面（紫白卡片排版风格）
class NanoPrivacyPolicyPage extends StatelessWidget {
  const NanoPrivacyPolicyPage({super.key});

  @override
  Widget build(BuildContext context) {
    final appName = BrandConfig.nano.appName;

    return NanoLegalDocScaffold(
      pageTitle: t.privacy.pageTitle,
      docTitle: t.privacy.pageTitle,
      headerSummary: t.privacy.headerSummary,
      icon: Icons.verified_user_rounded,
      sections: [
        LegalDocSection(
          title: '',
          paragraphs: [
            t.privacy.intro(appName: appName),
          ],
        ),
        LegalDocSection(
          title: t.privacy.consent.title,
          paragraphs: [
            t.privacy.consent.desc1,
            t.privacy.consent.desc2,
          ],
        ),
        LegalDocSection(
          title: t.privacy.informationCollection.title,
          paragraphs: [
            t.privacy.informationCollection.desc1,
            t.privacy.informationCollection.desc2,
            t.privacy.informationCollection.emailUsage(appName: appName),
            t.privacy.informationCollection.personalInfoUsage(appName: appName),
          ],
          checklistItems: [
            t.privacy.informationCollection.emailReason1,
            t.privacy.informationCollection.emailReason2,
          ],
        ),
        LegalDocSection(
          title: t.privacy.informationTransmission.title,
          paragraphs: [
            t.privacy.informationTransmission.desc1,
            t.privacy.informationTransmission.desc2,
          ],
        ),
        LegalDocSection(
          title: t.privacy.informationSecurity.title,
          paragraphs: [
            t.privacy.informationSecurity.desc1,
            t.privacy.informationSecurity.desc2(appName: appName),
          ],
        ),
        LegalDocSection(
          title: t.privacy.thirdPartyWebsites.title,
          paragraphs: [
            t.privacy.thirdPartyWebsites.desc(appName: appName),
          ],
        ),
        LegalDocSection(
          title: t.privacy.consentAndAgeRestriction.title,
          paragraphs: [
            t.privacy.consentAndAgeRestriction.desc1,
            t.privacy.consentAndAgeRestriction.desc2,
          ],
        ),
        LegalDocSection(
          title: t.privacy.applicableLaw.title,
          paragraphs: [
            t.privacy.applicableLaw.desc1(appName: appName),
            t.privacy.applicableLaw.desc2(appName: appName),
          ],
        ),
        LegalDocSection(
          title: t.privacy.euUsers.title,
          paragraphs: [
            t.privacy.euUsers.desc1(appName: appName),
            t.privacy.euUsers.desc2,
            t.privacy.euUsers.gdprRights,
          ],
          checklistItems: [
            '${t.privacy.euUsers.contractualObligations}: ${t.privacy.euUsers.contractualItem1}, ${t.privacy.euUsers.contractualItem2}, ${t.privacy.euUsers.contractualItem3}',
            '${t.privacy.euUsers.legitimateInterests}: ${t.privacy.euUsers.legitimateItem1}, ${t.privacy.euUsers.legitimateItem2}',
            t.privacy.euUsers.userConsent,
          ],
        ),
        LegalDocSection(
          title: t.privacy.policyChanges.title,
          paragraphs: [
            t.privacy.policyChanges.desc,
          ],
        ),
      ],
    );
  }
}
