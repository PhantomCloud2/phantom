import 'package:flutter/material.dart';
import 'package:phantom/view/widget/appbar.dart';

class SubPage extends StatelessWidget {
  const SubPage({super.key});

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      appBar: MyAppBar(
        title: '我的订阅',
      ),
      body: Center(
        child: Text('Subscribe Page'),
      ),
    );
  }
}
