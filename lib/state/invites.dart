import 'package:hooks_riverpod/legacy.dart' show ChangeNotifierProvider;
import 'package:phantom/state/account.dart';
import 'package:phantom/state/providers.dart';
import 'package:phantom/state/resource.dart';
import 'package:phantom/state/updates.dart';
import 'package:phantom/core/errors/app_exception.dart';
import 'package:phantom/services/apis/invite.dart';
import 'package:phantom/services/apis/ticket.dart';
import 'package:phantom/models/invite.dart';
import 'package:phantom/models/user.dart';

class AgentPolicy {
  static const requiredReferrals = 50;
  static const commissionPercent = 40;
  static const requiredMonths = 3;
}

class InviteController extends ResourceController<InviteCodeRes> {
  final InviteService api;
  final TicketService tickets;
  final AccountController account;
  final String Function() officialUrl;
  final Future<UpdateInfo> Function() updateInfo;
  Future<String?>? _codeRequest;
  InviteController(
    this.api,
    this.tickets,
    this.account,
    this.officialUrl,
    this.updateInfo,
  ) : super(() async => (await api.getInviteCodeList()).data);
  int get validInviteCount => state.data?.stat.validReferralCount ?? 0;
  bool get eligibleForAgent =>
      validInviteCount >= AgentPolicy.requiredReferrals;
  Future<String?> inviteCode() =>
      _codeRequest ??= _inviteCode().whenComplete(() => _codeRequest = null);
  Future<String?> _inviteCode() async {
    if (state.data == null) await refresh();
    if (isDisposed) throw const OperationException(FailureKind.cancelled);
    if (state.data!.codes.isEmpty) {
      await api.createInviteCode();
      await refreshAfterAction();
      if (isDisposed) throw const OperationException(FailureKind.cancelled);
      if (state.error != null) throw state.error!;
    }
    final codes = state.data!.codes;
    return codes.isEmpty ? null : codes.first.code;
  }

  Future<String?> inviteLink() async {
    final code = await inviteCode();
    if (code == null || officialUrl().isEmpty) return null;
    final base = Uri.parse(officialUrl());
    return base
        .replace(
          path: '${base.path.replaceFirst(RegExp(r'/$'), '')}/auth/register',
          queryParameters: {'code': code},
        )
        .toString();
  }

  Future<String?> downloadLink() async => (await updateInfo()).downloadUrl;
  Future<void> refreshEligibility() async {
    await Future.wait([
      refresh(),
      account.fetchUserInfo(),
      account.fetchSubscription().catchError((_) {}),
    ]);
  }

  Future<void> applyForAgent() => perform(() async {
    await Future.wait([
      if (state.data == null) refresh(),
      if (account.state.user == null) account.fetchUserInfo(),
    ]);
    if (isDisposed) throw const OperationException(FailureKind.cancelled);
    final user = account.state.user;
    if (user == null) {
      throw const OperationException(FailureKind.loginRequired);
    }
    if (user.isAgent) {
      throw const OperationException(FailureKind.alreadyAgent);
    }
    if (!user.canApplyCommissionType) {
      throw const OperationException(FailureKind.commissionTypeNotEligible);
    }
    if (!eligibleForAgent) {
      throw OperationException(
        FailureKind.agentRequirements,
        parameters: {
          'count': validInviteCount,
          'remaining': AgentPolicy.requiredReferrals - validInviteCount,
        },
      );
    }
    // These strings are the existing backend ticket protocol, not UI copy.
    await tickets.createTicket(
      '[代理申请] 本工单由系统发出',
      2,
      '代理申请，当前有效邀请用户数：$validInviteCount',
    );
  });

  /// 代理商续费（发送工单申请）
  Future<void> renewAgent() => perform(() async {
    await Future.wait([
      if (state.data == null) refresh(),
      if (account.state.user == null) account.fetchUserInfo(),
    ]);
    if (isDisposed) throw const OperationException(FailureKind.cancelled);
    final user = account.state.user;
    if (user == null) {
      throw const OperationException(FailureKind.loginRequired);
    }
    if (!user.isAgent) {
      throw const OperationException(FailureKind.invalidInput);
    }
    if (!user.isExpiredAt()) {
      throw const OperationException(FailureKind.agentNotExpired);
    }
    if (!eligibleForAgent) {
      throw OperationException(
        FailureKind.agentRequirements,
        parameters: {
          'count': validInviteCount,
          'remaining': AgentPolicy.requiredReferrals - validInviteCount,
        },
      );
    }
    await tickets.createTicket(
      '[代理续费] 本工单由系统发出',
      2,
      '代理商续费申请，当前有效邀请用户数：$validInviteCount',
    );
  });

  /// 代理商流量重置（调用后端真实重置接口）
  Future<int?> resetTraffic() => perform(() async {
    final res = await api.resetTraffic();
    final usedTimes = (res.data['reset_traffic_times'] as num?)?.toInt();
    final remaining = (res.data['remaining'] as num?)?.toInt();
    if (isDisposed) return remaining;
    if (usedTimes != null) {
      account.recordTrafficReset(resetTrafficTimes: usedTimes);
    }
    try {
      await Future.wait([
        account.fetchUserInfo(),
        account.fetchSubscription(),
      ]);
    } catch (_) {}
    return remaining;
  });
  int _amount(String input) {
    final value = double.tryParse(input.trim());
    if (value == null || !value.isFinite || value <= 0) {
      throw const OperationException(FailureKind.invalidInput);
    }
    final cents = (value * 100).round();
    if (cents <= 0 || cents > (account.state.user?.commissionBalance ?? 0)) {
      throw const OperationException(FailureKind.invalidInput);
    }
    return cents;
  }

  Future<void> transfer(String amount) => perform(() async {
    if (account.state.user == null) await account.fetchUserInfo();
    if (isDisposed) throw const OperationException(FailureKind.cancelled);
    final cents = _amount(amount);
    await api.transferCommission(cents.toString());
    if (isDisposed) return;
    try {
      await account.fetchUserInfo();
    } catch (error) {
      // The transfer succeeded; retrying the balance read must not repeat it.
      state = ResourceState(
        data: state.data,
        loading: state.loading,
        busy: state.busy,
        error: error,
      );
    }
  });
  Future<void> withdraw({
    required String method,
    required String destination,
    required String surname,
  }) => perform(() async {
    await Future.wait([
      if (account.state.user == null) account.fetchUserInfo(),
      if (account.state.config == null) account.fetchUserCommonConfig(),
    ]);
    if (isDisposed) throw const OperationException(FailureKind.cancelled);
    if ((account.state.user?.commissionBalance ?? 0) <= 0 ||
        destination.trim().isEmpty ||
        method.isEmpty ||
        method == '支付宝' && surname.trim().isEmpty ||
        account.state.config?.withdrawClose == 1 ||
        account.state.config != null &&
            !account.state.config!.withdrawMethods.contains(method)) {
      throw const OperationException(FailureKind.invalidInput);
    }
    final details = method == '支付宝'
        ? '$destination，收款人姓：$surname'
        : destination;
    await api.withdrawCommission(method, details);
    if (isDisposed) return;
    try {
      await Future.wait([
        refresh(),
        account.fetchUserInfo(),
      ]);
    } catch (_) {}
  });
}

final inviteControllerProvider =
    ChangeNotifierProvider.autoDispose<InviteController>((ref) {
      ref.watch(sessionEpochProvider);
      final configuration = ref.read(configurationControllerProvider);
      final updates = ref.read(updateControllerProvider);
      return InviteController(
        ref.read(inviteServiceProvider),
        ref.read(ticketServiceProvider),
        ref.read(accountControllerProvider),
        () => configuration.state.owUrl,
        () async => updates.state.data ?? await updates.refresh(),
      );
    });
