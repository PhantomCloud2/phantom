import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:phantom/config/brand_config.dart';
import 'package:phantom/gen/translations.g.dart';

class TermsPage extends StatefulWidget {
  const TermsPage({super.key});

  @override
  State<TermsPage> createState() => _TermsPageState();
}

class _TermsPageState extends State<TermsPage> {
  PackageInfo? p;
  String appName = BrandConfig.appName;

  @override
  void initState() {
    super.initState();
    _initPackageInfo();
  }

  Future<void> _initPackageInfo() async {
    p = await PackageInfo.fromPlatform();
    appName = BrandConfig.appName.isNotEmpty
        ? BrandConfig.appName
        : (p?.appName ?? BrandConfig.defaultAppName);

    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(t.terms.pageTitle),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              t.terms.pageTitle,
              style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            Text(t.terms.intro1(appName: appName)),
            const SizedBox(height: 16),
            Text(t.terms.intro2(appName: appName)),
            const SizedBox(height: 16),
            Text(
              t.terms.service.title,
              style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            Text(
              t.terms.service.desc1(appName: appName),
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: 16),
            Text(t.terms.service.desc2(appName: appName)),
            const SizedBox(height: 16),
            Text(t.terms.service.desc3(appName: appName)),
            const SizedBox(height: 16),
            Text(t.terms.service.desc4(appName: appName)),
            const SizedBox(height: 16),
            Text(t.terms.intellectualProperty.title,
                style:
                    const TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
            const SizedBox(height: 16),
            Text(
              t.terms.intellectualProperty.desc1,
            ),
            const SizedBox(height: 16),
            Text(
                '  ●  ${t.terms.intellectualProperty.item1(appName: appName)}'),
            const SizedBox(height: 16),
            Text(
                '  ●  ${t.terms.intellectualProperty.item2(appName: appName)}'),
            const SizedBox(height: 16),
            Text(t.terms.intellectualProperty.desc2(appName: appName)),
            const SizedBox(height: 16),
            Text(t.terms.prohibitions.title,
                style:
                    const TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
            const SizedBox(height: 16),
            Text(
              t.terms.prohibitions.intro1(appName: appName),
            ),
            const SizedBox(height: 16),
            Text(t.terms.prohibitions.intro2(appName: appName)),
            const SizedBox(height: 16),
            ...t.terms.prohibitions.items.map((e) =>
                e.runtimeType == String ? Text(e) : Text(e(appName: appName))),
            const SizedBox(height: 16),
            Text(t.terms.prohibitions.additional1(appName: appName)),
            const SizedBox(height: 16),
            Text(
              t.terms.prohibitions.additional2,
            ),
            const SizedBox(height: 16),
            Text(t.terms.prohibitions.enforcement1(appName: appName)),
            const SizedBox(height: 16),
            Text(t.terms.prohibitions.enforcement2(appName: appName)),
            const SizedBox(height: 16),
            Text(t.terms.disclaimer.title,
                style:
                    const TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
            const SizedBox(height: 16),
            Text(
              t.terms.disclaimer.desc1,
            ),
            const SizedBox(height: 16),
            Text(
              t.terms.disclaimer.desc2(appName: appName),
            ),
            const SizedBox(height: 16),
            Text(t.terms.applicableLaw.title,
                style:
                    const TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
            const SizedBox(height: 16),
            Text(
              t.terms.applicableLaw.desc,
            ),
            const SizedBox(height: 16),
            Text(t.terms.changes.title,
                style:
                    const TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
            const SizedBox(height: 16),
            Text(
              t.terms.changes.desc,
            ),
          ],
        ),
      ),
    );
  }
}
