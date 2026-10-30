import 'package:url_launcher/url_launcher.dart';

Future<void> openExternalLink(Uri? uri) async {
  if (uri != null) await launchUrl(uri, mode: LaunchMode.platformDefault);
}
