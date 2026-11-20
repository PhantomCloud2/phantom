import 'package:hooks_riverpod/legacy.dart' show ChangeNotifierProvider;
import 'package:phantom/models/index.dart';
import 'package:phantom/models/ticket_quota.dart';
import 'package:phantom/state/providers.dart';
import 'package:phantom/state/resource.dart';
import 'package:phantom/core/errors/app_exception.dart';
import 'package:phantom/services/apis/ticket.dart';
import 'package:phantom/models/ticket.dart';

class TicketListController extends ResourceController<List<Ticket>> {
  final TicketService api;
  TicketQuota? _quota;
  TicketQuota? get quota => _quota;

  TicketListController(this.api)
      : super(() async => List.unmodifiable((await api.getTicketList()).data));

  @override
  Future<List<Ticket>> refresh() async {
    try {
      final results = await Future.wait([
        super.refresh(),
        api.getTicketQuota().catchError(
              (_) => NyaResponse(
                status: 'success',
                message: '',
                data: TicketQuota.defaultUnlimited(),
              ),
            ),
      ]);
      final quotaResp = results[1] as NyaResponse<TicketQuota>;
      _quota = quotaResp.data;
      notifyListeners();
      return results[0] as List<Ticket>;
    } catch (_) {
      return super.refresh();
    }
  }

  Future<void> refreshQuota() async {
    try {
      final res = await api.getTicketQuota();
      _quota = res.data;
      notifyListeners();
    } catch (_) {}
  }

  Future<void> close(int id) => perform(() async {
    await api.closeTicket(id);
    await refreshAfterAction();
  });

  Future<void> create(String subject, int level, String message) =>
      perform(() async {
        if (subject.trim().isEmpty) {
          throw const OperationException(FailureKind.invalidInput);
        }
        await api.createTicket(subject.trim(), level, message.trim());
        await refreshAfterAction();
      });
}

class TicketDetailController extends PollingResource<Ticket> {
  final TicketService api;
  final int id;
  TicketDetailController(this.api, this.id, {super.interval})
    : super(
        () async => (await api.getTicket(id)).data,
        shouldPoll: (ticket) => ticket.isOpen,
      );
  Future<void> reply(String message) => perform(() async {
    if (message.trim().isEmpty || state.data?.isOpen != true) {
      throw const OperationException(FailureKind.invalidInput);
    }
    await api.replyTicket(id, message.trim());
    await refreshAfterAction();
  });
  Future<void> close() => perform(() async {
    await api.closeTicket(id);
    await refreshAfterAction();
  });
}

final ticketListControllerProvider =
    ChangeNotifierProvider.autoDispose<TicketListController>((ref) {
      ref.watch(sessionEpochProvider);
      return TicketListController(ref.read(ticketServiceProvider));
    });
final ticketDetailControllerProvider = ChangeNotifierProvider.autoDispose
    .family<TicketDetailController, int>((ref, id) {
      ref.watch(sessionEpochProvider);
      return TicketDetailController(ref.read(ticketServiceProvider), id);
    });
