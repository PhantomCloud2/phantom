import 'dart:async';
import 'package:hooks_riverpod/legacy.dart' show ChangeNotifierProvider;
import 'package:phantom/state/lifecycle.dart';
import 'package:phantom/state/providers.dart';
import 'package:phantom/services/apis/auth.dart';
import 'package:phantom/core/errors/app_exception.dart';

class EmailVerificationState {
  final bool sending;
  final int secondsRemaining;
  const EmailVerificationState({
    this.sending = false,
    this.secondsRemaining = 0,
  });
}

class EmailVerificationController
    extends StateController<EmailVerificationState> {
  final AuthService api;
  final String scene;
  final DateTime Function() now;
  Timer? _timer;
  EmailVerificationController(this.api, this.scene, {DateTime Function()? now})
    : now = now ?? DateTime.now,
      super(const EmailVerificationState());
  Future<void> send(String email) async {
    if (isDisposed) throw const OperationException(FailureKind.cancelled);
    if (state.sending || state.secondsRemaining > 0) {
      throw const OperationException(FailureKind.busy);
    }
    state = const EmailVerificationState(sending: true);
    try {
      await api.sendEmailCode(email.trim(), '', scene: scene);
      if (isDisposed) return;
      final until = now().add(const Duration(seconds: 60));
      state = const EmailVerificationState(secondsRemaining: 60);
      _timer = Timer.periodic(const Duration(seconds: 1), (_) {
        final seconds = (until.difference(now()).inMilliseconds / 1000)
            .ceil()
            .clamp(0, 60);
        state = EmailVerificationState(secondsRemaining: seconds);
        if (seconds == 0) _timer?.cancel();
      });
    } catch (_) {
      state = const EmailVerificationState();
      rethrow;
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
}

final emailVerificationProvider = ChangeNotifierProvider.autoDispose
    .family<EmailVerificationController, String>(
      (ref, scene) =>
          EmailVerificationController(ref.read(authServiceProvider), scene),
    );
