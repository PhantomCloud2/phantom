import 'package:country_flags/country_flags.dart';
import 'package:material_ui/material_ui.dart';
import 'package:phantom/core/constants.dart';
import 'package:phantom/utils/index.dart';

/// 国旗图标组件
/// 根据节点名称显示对应国家的国旗，如果找不到对应的国家代码则显示默认的全球图标
class CountryFlagIcon extends StatelessWidget {
  final String nodeTag;
  final double height;
  final double width;
  final Shape shape;

  const CountryFlagIcon({
    super.key,
    required this.nodeTag,
    this.height = 0,
    this.width = 0,
    this.shape = const Circle(),
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final countryName = removeFlagEmojis(nodeTag).split('-').first.trim();
    final countryCode = countryCodes[countryName] ?? '';

    if (countryCode.isNotEmpty) {
      return CountryFlag.fromCountryCode(
        countryCode,
        theme: ImageTheme(height: height, width: width, shape: shape),
      );
    } else {
      // 如果找不到国家代码，显示一个默认的全球图标
      return CircleAvatar(
        backgroundColor: theme.colorScheme.secondaryContainer,
        radius: 14,
        child: Icon(
          Icons.public,
          size: 16,
          color: theme.colorScheme.onSecondaryContainer,
        ),
      );
    }
  }
}
