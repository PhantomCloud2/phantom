import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:phantom/config/brand_config.dart';
import 'package:phantom/gen/translations.g.dart';

class PrivacyPolicyPage extends StatefulWidget {
  const PrivacyPolicyPage({super.key});

  @override
  State<PrivacyPolicyPage> createState() => _PrivacyPolicyPageState();
}

class _PrivacyPolicyPageState extends State<PrivacyPolicyPage> {
  PackageInfo? p;
  String appName = BrandConfig.appName;

  @override
  void initState() {
    super.initState();
    init();
  }

  Future<void> init() async {
    final cur = await PackageInfo.fromPlatform();

    setState(() {
      p = cur;
      appName = BrandConfig.appName.isNotEmpty
          ? BrandConfig.appName
          : (p?.appName ?? BrandConfig.defaultAppName);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(t.privacy.pageTitle),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              t.privacy.pageTitle,
              style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            Text(
              t.privacy.intro(appName: appName),
            ),
            const SizedBox(height: 16),
            Text(
              t.privacy.consent.title,
              style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            Text(
              t.privacy.consent.desc1,
            ),
            const SizedBox(height: 16),
            Text(t.privacy.consent.desc2),
            const SizedBox(height: 16),
            Text(
              t.privacy.informationCollection.title,
              style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            Text(t.privacy.informationCollection.desc1),
            const SizedBox(height: 16),
            Text(t.privacy.informationCollection.desc2),
            const SizedBox(height: 16),
            Text(t.privacy.informationCollection.emailUsage(appName: appName)),
            const SizedBox(height: 16),
            Text('  ●  ${t.privacy.informationCollection.emailReason1}'),
            Text('  ●  ${t.privacy.informationCollection.emailReason2}'),
            const SizedBox(height: 16),
            Text(t.privacy.informationCollection
                .personalInfoUsage(appName: appName)),
            const SizedBox(height: 16),
            Text(
              t.privacy.informationTransmission.title,
              style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            Text(t.privacy.informationTransmission.desc1),
            const SizedBox(height: 16),
            Text(t.privacy.informationTransmission.desc2),
            const SizedBox(height: 16),
            Text(
              t.privacy.informationSecurity.title,
              style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            Text(t.privacy.informationSecurity.desc1),
            const SizedBox(height: 16),
            Text(t.privacy.informationSecurity.desc2(appName: appName)),
            const SizedBox(height: 16),
            Text(
              t.privacy.thirdPartyWebsites.title,
              style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            Text(t.privacy.thirdPartyWebsites.desc(appName: appName)),
            const SizedBox(height: 16),
            Text(
              t.privacy.consentAndAgeRestriction.title,
              style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            Text(t.privacy.consentAndAgeRestriction.desc1),
            const SizedBox(height: 16),
            Text(t.privacy.consentAndAgeRestriction.desc2),
            const SizedBox(height: 16),
            Text(
              t.privacy.applicableLaw.title,
              style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            Text(t.privacy.applicableLaw.desc1(appName: appName)),
            const SizedBox(height: 16),
            Text(t.privacy.applicableLaw.desc2(appName: appName)),
            const SizedBox(height: 16),
            Text(
              t.privacy.euUsers.title,
              style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            Text(t.privacy.euUsers.desc1(appName: appName)),
            const SizedBox(height: 16),
            Text(t.privacy.euUsers.desc2),
            const SizedBox(height: 16),
            Text('  ●  ${t.privacy.euUsers.contractualObligations}'),
            Text('      ○  ${t.privacy.euUsers.contractualItem1}'),
            Text('      ○  ${t.privacy.euUsers.contractualItem2}'),
            Text('      ○  ${t.privacy.euUsers.contractualItem3}'),
            Text('  ●  ${t.privacy.euUsers.legitimateInterests}'),
            Text('      ○  ${t.privacy.euUsers.legitimateItem1}'),
            Text('      ○  ${t.privacy.euUsers.legitimateItem2}'),
            Text('  ●  ${t.privacy.euUsers.userConsent}'),
            Text(t.privacy.euUsers.gdprRights),
            const SizedBox(height: 16),
            Text(
              t.privacy.policyChanges.title,
              style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            Text(t.privacy.policyChanges.desc),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }
}
