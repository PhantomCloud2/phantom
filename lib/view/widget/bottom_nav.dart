import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:phantom/data/route.dart';
import 'package:phantom/store/index.dart';
import 'package:provider/provider.dart';

List<NavigationDestination> getAppBarDestinations(GlobalStore store) {
  return [
    NavigationDestination(
      tooltip: '',
      icon: const Icon(Icons.shopping_basket_outlined),
      label: '商城',
      selectedIcon: const Icon(Icons.shopping_basket),
      enabled: store.isLogin,
    ),
    const NavigationDestination(
      tooltip: '',
      icon: Icon(Icons.hub_outlined),
      label: '连接',
      selectedIcon: Icon(Icons.hub),
    ),
    const NavigationDestination(
      tooltip: '',
      icon: Icon(Icons.person_outline),
      label: '我的',
      selectedIcon: Icon(Icons.person),
    )
  ];
}

class BottomNav extends StatefulWidget {
  const BottomNav({
    super.key,
    this.onSelectItem,
    required this.selectedIndex,
  });

  final void Function(int)? onSelectItem;
  final int selectedIndex;

  @override
  State<BottomNav> createState() => _BottomNav();
}

class _BottomNav extends State<BottomNav> {
  late int selectedIndex;

  @override
  void initState() {
    super.initState();
    selectedIndex = widget.selectedIndex;
  }

  @override
  void didUpdateWidget(covariant BottomNav oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.selectedIndex != oldWidget.selectedIndex) {
      selectedIndex = widget.selectedIndex;
    }
  }

  @override
  Widget build(BuildContext context) {
    final goRouter = GoRouter.of(context);
    final globalStore = Provider.of<GlobalStore>(context);

    return NavigationBar(
      selectedIndex: selectedIndex,
      onDestinationSelected: (index) {
        setState(() {
          selectedIndex = index;
        });
        goRouter.go(paths[index] ?? '/');
      },
      destinations: getAppBarDestinations(globalStore),
    );
  }
}
