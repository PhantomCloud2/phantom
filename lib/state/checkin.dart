import 'package:hooks_riverpod/legacy.dart' show ChangeNotifierProvider;
import 'package:phantom/state/providers.dart';
import 'package:phantom/state/resource.dart';
import 'package:phantom/core/errors/app_exception.dart';
import 'package:phantom/services/apis/user.dart';
import 'package:phantom/models/user.dart';

class CheckinController extends ResourceController<CheckStatus> {
  final UserService api;
  CheckinController(this.api)
    : super(() async => (await api.checkInStatus()).data);
  Future<CheckIn> checkIn() => perform(() async {
    if (state.data == null) await refresh();
    if (isDisposed) throw const OperationException(FailureKind.cancelled);
    if (state.data?.canCheckin != true) {
      throw const OperationException(FailureKind.invalidInput);
    }
    final result = (await api.checkIn()).data;
    final prev = state.data;
    if (!isDisposed && prev != null) {
      state = ResourceState(
        data: CheckStatus(
          canCheckin: false,
          checkinDays: result.checkinDays,
          lastCheckinAt: DateTime.now().millisecondsSinceEpoch ~/ 1000,
          nextRewardGb: prev.nextRewardGb,
          nextRewardTraffic: prev.nextRewardTraffic,
          totalTraffic: result.totalTraffic,
          checkinTraffic: result.checkinTraffic ?? prev.checkinTraffic,
        ),
        loading: state.loading,
        busy: state.busy,
      );
    }
    await refreshAfterAction();
    return result;
  });
}

final checkinControllerProvider =
    ChangeNotifierProvider.autoDispose<CheckinController>((ref) {
      ref.watch(sessionEpochProvider);
      return CheckinController(ref.read(userServiceProvider));
    });
