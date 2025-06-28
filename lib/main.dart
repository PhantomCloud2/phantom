import "package:flutter/material.dart";
import "package:phantom/singbox/service/singbox_service.dart";
import "package:phantom/store/localStorage.dart";
// import 'package:phantom/utils/index.dart';
// import 'package:flutter_riverpod/flutter_riverpod.dart';
import "package:provider/provider.dart";

import 'package:phantom/store/sb.dart';
import 'package:phantom/store/index.dart';
import "app.dart";

Future<void> main() async {
  runApp(MultiProvider(
    providers: [
      Provider(create: (_) => SingboxService()),
      ChangeNotifierProvider(create: (_) => LocalStorage()),
      ChangeNotifierProvider(create: (_) => GlobalStore()),
      ChangeNotifierProvider(
        create: (context) {
          final singboxService =
              Provider.of<SingboxService>(context, listen: false);
          final store = Provider.of<GlobalStore>(context, listen: false);
          final ls = Provider.of<LocalStorage>(context, listen: false);
          final singboxState = SingboxState(singboxService, store, ls);
          singboxState.initService();

          return singboxState;
        },
      ),
    ],
    child: const UwU(),
  ));
}
