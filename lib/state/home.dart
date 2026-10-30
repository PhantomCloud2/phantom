import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:phantom/state/providers.dart';
import 'package:phantom/state/updates.dart';

class HomeState {
  final bool hasFetchedStat;
  const HomeState({this.hasFetchedStat = false});
}

class HomeController extends Notifier<HomeState> {
  int _generation = 0;
  @override
  HomeState build() {
    _generation++;
    ref.watch(sessionEpochProvider);
    return const HomeState();
  }

  Future<void> initHomeData() async {
    if (state.hasFetchedStat ||
        ref.read(configurationControllerProvider).state.backendUrl.isEmpty) {
      return;
    }
    state = const HomeState(hasFetchedStat: true);
    final generation = _generation;
    final updates = ref.read(updateControllerProvider);
    if (updates.state.data == null) {
      try {
        await updates.refresh();
      } catch (_) {
        /* Optional background update check. Manual checks expose errors. */
      }
    }
    if (!ref.mounted ||
        generation != _generation ||
        !ref.read(sessionControllerProvider).state.isLogin) {
      return;
    }
    try {
      await Future.wait([
        ref.read(accountControllerProvider).fetchStat(),
        ref.read(accountControllerProvider).fetchSubscription(),
      ]);
    } catch (_) {
      /* Account refresh is retried on the next home visit. */
      if (ref.mounted && generation == _generation) {
        state = const HomeState();
      }
    }
  }

  Future<void> refreshSubscription() =>
      ref.read(accountControllerProvider).fetchSubscription();
  void exitOfflineMode() =>
      ref.read(sessionControllerProvider).exitOfflineMode();
}

final homeControllerProvider =
    NotifierProvider.autoDispose<HomeController, HomeState>(HomeController.new);
