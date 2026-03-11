import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:phantom/data/route.dart';
import 'package:phantom/gen/translations.g.dart';
import 'package:phantom/store/index.dart';
import 'package:phantom/store/providers.dart';

List<NavigationDestination> getAppBarDestinations(GlobalStore store) {
  return [
    NavigationDestination(
      tooltip: '',
      icon: const Icon(Icons.shopping_basket_outlined),
      label: t.menu.store,
      selectedIcon: const Icon(Icons.shopping_basket),
      enabled: store.isLogin,
    ),
    NavigationDestination(
      tooltip: '',
      icon: const Icon(Icons.hub_outlined),
      label: t.menu.connect,
      selectedIcon: const Icon(Icons.hub),
    ),
    NavigationDestination(
      tooltip: '',
      icon: const Icon(Icons.person_outline),
      label: t.menu.my,
      selectedIcon: const Icon(Icons.person),
    )
  ];
}

class BottomNav extends ConsumerStatefulWidget {
  const BottomNav({
    super.key,
    this.onSelectItem,
    required this.selectedIndex,
  });

  final void Function(int)? onSelectItem;
  final int selectedIndex;

  @override
  ConsumerState<BottomNav> createState() => _BottomNav();
}

class _BottomNav extends ConsumerState<BottomNav> {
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
    final globalStore = ref.watch(globalStoreProvider);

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
