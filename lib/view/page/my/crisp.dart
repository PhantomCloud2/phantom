import 'package:crisp_chat/crisp_chat.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

class CrispPage extends StatefulWidget {
  final Map<String, dynamic>? queryParameters;

  const CrispPage({super.key, this.queryParameters});

  @override
  State<CrispPage> createState() => _CrispPageState();
}

class _CrispPageState extends State<CrispPage> {
  final String websiteID = "f04e9965-b9f6-4df2-938d-0c576bce536a";
  late CrispConfig config;

  @override
  void initState() {
    super.initState();

    final email = widget.queryParameters?['email'] ?? '';
    final plan = widget.queryParameters?['plan'] ?? '';
    final balance = widget.queryParameters?['balance'] ?? '';
    final expiredAt = widget.queryParameters?['expired_at'] ?? '';
    final usedTraffic = widget.queryParameters?['used_traffic'] ?? '';
    final allTraffic = widget.queryParameters?['all_traffic'] ?? '';

    config = CrispConfig(
      websiteID: websiteID,
      // tokenId: "Token Id",
      // sessionSegment: 'test_segment',
      user: User(
        // avatar: "https://avatars.githubusercontent.com/u/56608168?v=4",
        email: email,

        // nickName: "Md. Al-Amin",
        // company: Company(
        //   companyDescription: "Unlock superior software solutions"
        //       " with Vivasoft, a leading offshore development firm"
        //       " delivering creativity and expertise.",
        //   name: "Vivasoft Limited",
        //   url: "https://vivasoftltd.com/",
        //   employment: Employment(
        //     role: "Mobile Application Developer",
        //     title: "Software Engineer L-II",
        //   ),
        //   geoLocation: GeoLocation(
        //     city: "Dhaka",
        //     country: "Bangladesh",
        //   ),
        // ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Crisp Chat'),
      ),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            ElevatedButton(
              onPressed: () async {
                FlutterCrispChat.openCrispChat(config: config);

                /// Setting session data
                FlutterCrispChat.setSessionString(
                  key: "a_string",
                  value: "Crisp Chat",
                );

                /// Setting session data
                FlutterCrispChat.setSessionInt(
                  key: "a_number",
                  value: 12345,
                );

                /// Checking session ID After 5 sec
                await Future.delayed(const Duration(seconds: 5), () async {
                  String? sessionId =
                      await FlutterCrispChat.getSessionIdentifier();
                  if (sessionId != null) {
                    if (kDebugMode) {
                      print('Session ID: $sessionId');
                    }
                  } else {
                    if (kDebugMode) {
                      print('No active session found!');
                    }
                  }
                });

                /// Reset crisp Chat Session
                /// This will remove all the session data after 5 minutes
                /// and close the chat window
                await Future.delayed(const Duration(minutes: 5), () async {
                  await FlutterCrispChat.resetCrispChatSession();
                });
              },
              child: const Text('Open Crisp Chat'),
            ),
          ],
        ),
      ),
    );
  }
}
