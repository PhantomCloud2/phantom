import 'package:flutter/material.dart';
import 'package:phantom/data/settings.dart';
import 'package:phantom/store/i18n.dart';
import 'package:phantom/gen/translations.g.dart';
import 'package:provider/provider.dart';

class I18nDemoPage extends StatelessWidget {
  const I18nDemoPage({super.key});

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final i18n = Provider.of<I18nManager>(context, listen: false);

    return Scaffold(
      appBar: AppBar(
        title: Text(t.general.appTitle),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '当前语言: ${i18n.currentLanguageName}',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 20),
            Text(
              '支持的语言:',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8.0,
              children: i18n.supportedLocales.map((locale) {
                final isSelected = locale == i18n.currentLocale;
                return FilterChip(
                  label: Text(locale.name),
                  selected: isSelected,
                  onSelected: (selected) {
                    if (selected && !isSelected) {
                      i18n.changeLanguage(locale);
                    }
                  },
                );
              }).toList(),
            ),
            const SizedBox(height: 30),
            Text(
              '翻译示例:',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 10),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('aa: ${t.general.reset}'),
                  ],
                ),
              ),
            ),
            const SizedBox(
              height: 10,
            ),
            Text(
              AppSettings.language.value,
              style: Theme.of(context).textTheme.bodyLarge,
            ),
          ],
        ),
      ),
    );
  }
}
