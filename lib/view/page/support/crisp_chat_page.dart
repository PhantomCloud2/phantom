import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';

Future<void> openCrispSupport(
  BuildContext context, {
  String email = '',
  String plan = '',
  String balance = '',
  String expireTime = '',
  String usedTraffic = '',
  String allTraffic = '',
}) async {
  await Navigator.of(context).push(
    MaterialPageRoute(
      builder: (_) => CrispChatPage(
        email: email,
        plan: plan,
        balance: balance,
        expireTime: expireTime,
        usedTraffic: usedTraffic,
        allTraffic: allTraffic,
      ),
    ),
  );
}

class CrispChatPage extends StatefulWidget {
  final String email;
  final String plan;
  final String balance;
  final String expireTime;
  final String usedTraffic;
  final String allTraffic;

  const CrispChatPage({
    super.key,
    this.email = '',
    this.plan = '',
    this.balance = '',
    this.expireTime = '',
    this.usedTraffic = '',
    this.allTraffic = '',
  });

  @override
  State<CrispChatPage> createState() => _CrispChatPageState();
}

class _CrispChatPageState extends State<CrispChatPage> {
  String? _html;

  @override
  void initState() {
    super.initState();
    _loadHtml();
  }

  Future<void> _loadHtml() async {
    var html = await rootBundle.loadString('assets/html/crisp_chat.html');
    html = html
        .replaceAll('__EMAIL__', jsonEncode(widget.email))
        .replaceAll('__PLAN__', jsonEncode(widget.plan))
        .replaceAll('__BALANCE__', jsonEncode(widget.balance))
        .replaceAll('__EXPIRE_TIME__', jsonEncode(widget.expireTime))
        .replaceAll('__USED_TRAFFIC__', jsonEncode(widget.usedTraffic))
        .replaceAll('__ALL_TRAFFIC__', jsonEncode(widget.allTraffic));
    if (mounted) {
      setState(() => _html = html);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('联系客服')),
      body: _html == null
          ? const Center(child: CircularProgressIndicator())
          : InAppWebView(
              initialData: InAppWebViewInitialData(
                data: _html!,
                baseUrl: WebUri('https://client.crisp.chat'),
              ),
              initialSettings: InAppWebViewSettings(
                javaScriptEnabled: true,
                mediaPlaybackRequiresUserGesture: false,
                allowsInlineMediaPlayback: true,
                useShouldOverrideUrlLoading: false,
              ),
            ),
    );
  }
}

