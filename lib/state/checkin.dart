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
    await refreshAfterAction();
    return result;
  });
}

final checkinControllerProvider =
    ChangeNotifierProvider.autoDispose<CheckinController>((ref) {
      ref.watch(sessionEpochProvider);
      return CheckinController(ref.read(userServiceProvider));
    });
