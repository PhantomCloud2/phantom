import 'package:phantom/view/shared/presentation/formatters.dart';
import 'package:phantom/view/shared/presentation/errors.dart';
import 'package:material_ui/material_ui.dart';
import 'package:phantom/gen/translations.g.dart';
import 'package:phantom/state/tickets.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:phantom/models/ticket.dart';
import 'package:phantom/view/phantom/pages/my/ticket/detail.dart';
import 'package:phantom/view/phantom/pages/my/ticket/ticket_ui.dart';

class TicketListPage extends ConsumerStatefulWidget {
  const TicketListPage({super.key});

  @override
  ConsumerState<TicketListPage> createState() => _TicketListPageState();
}

class _TicketListPageState extends ConsumerState<TicketListPage> {
  TicketListController get _controller =>
      ref.read(ticketListControllerProvider);
  bool get _isLoading => _controller.state.loading;
  List<Ticket> get _tickets => _controller.state.data ?? [];
  String? get _errorMessage => _controller.state.error == null
      ? null
      : formatActionError(t.general.loadFailed, _controller.state.error);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _fetchTickets();
      }
    });
  }

  Future<void> _fetchTickets() async {
    try {
      await _controller.refresh();
    } catch (_) {
      /* Rendered from state. */
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(ticketListControllerProvider);
    return Scaffold(
      appBar: AppBar(title: Text(t.ticket.pageTitle)),
      body: RefreshIndicator(onRefresh: _fetchTickets, child: _buildBody()),
      // floatingActionButton: FloatingActionButton(
      //   onPressed: () {
      //     // TODO: 创建工单
      //     ScaffoldMessenger.of(context).showSnackBar(
      //       const SnackBar(content: Text('略略略')),
      //     );
      //   },
      //   child: const Icon(Icons.add),
      // ),
    );
  }

  Widget _buildBody() {
    final ThemeData theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_errorMessage != null) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              _errorMessage!,
              style: const TextStyle(color: Colors.red),
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: _fetchTickets,
              child: Text(t.general.retry),
            ),
          ],
        ),
      );
    }

    if (_tickets.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.inbox_outlined, size: 64, color: Colors.grey),
            const SizedBox(height: 16),
            Text(
              t.ticket.noTickets,
              style: const TextStyle(color: Colors.grey),
            ),
            // floatingActionButton: FloatingActionButton(
            //   onPressed: () {
            //     // TODO: 创建工单
            //     ScaffoldMessenger.of(context).showSnackBar(
            //       const SnackBar(content: Text('略略略')),
            //     );
            //   },
            //   child: const Icon(Icons.add),
            // ),
          ],
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(16.0, 0, 16.0, 0),
      child: ListView.builder(
        itemCount: _tickets.length,
        itemBuilder: (context, index) {
          final ticket = _tickets[index];
          return Card(
            margin: const EdgeInsets.symmetric(vertical: 8),
            elevation: 0.0,
            color: ticket.isClosed
                ? null
                : ticket.ticketLevel.color.withValues(alpha: 0.05),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ClipRRect(
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(8),
                  ), // 设置圆角半径
                  child: Container(
                    color: ticket.isClosed
                        ? theme.colorScheme.surfaceContainer
                        : ticket.ticketLevel.color.withValues(alpha: 0.3),
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          ticket.subject,
                          style: TextStyle(
                            fontSize: theme.textTheme.titleMedium?.fontSize,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    children: [
                      _buildRowItem(
                        '${t.ticket.level.label}: ',
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: ticket.ticketLevel.color.withValues(alpha: 0.2),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            ticket.ticketLevel.label,
                            style: TextStyle(
                              color: ticket.ticketLevel.color,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 6.0),
                      _buildRowItem(
                        '${t.ticket.status.label}: ',
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: ticket.isOpen
                                ? ((ticket.isReplied
                                          ? Colors.green
                                          : Colors.orange)
                                      .withValues(alpha: 0.2))
                                : Colors.grey.withValues(alpha: 0.2),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            ticket.isOpen
                                ? (ticket.isReplied
                                      ? t.ticket.status.replied
                                      : t.ticket.status.waitingReply)
                                : t.ticket.status.closed,
                            style: TextStyle(
                              color: ticket.isOpen
                                  ? (ticket.isReplied
                                        ? Colors.green
                                        : Colors.orange)
                                  : Colors.grey,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 6.0),
                      _buildRowItem(
                        '${t.ticket.createdAt}: ',
                        Text(
                          ticket.formattedCreatedAt,
                          style: TextStyle(color: theme.colorScheme.outline),
                        ),
                      ),
                      const SizedBox(height: 6.0),
                      _buildRowItem(
                        '${t.ticket.updatedAt}: ',
                        Text(
                          ticket.formattedUpdatedAt,
                          style: TextStyle(color: theme.colorScheme.outline),
                        ),
                      ),
                      const SizedBox(height: 16.0),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          if (ticket.isOpen)
                            TextButton(
                              onPressed: () => _closeTicket(ticket.id),
                              style: ElevatedButton.styleFrom(
                                foregroundColor: colorScheme.error,
                              ),
                              child: Text(t.ticket.closeTicket),
                            )
                          else
                            const SizedBox(),
                          FilledButton(
                            onPressed: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) =>
                                      TicketDetailPage(ticketId: ticket.id),
                                ),
                              ).then((_) => _fetchTickets());
                            },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: ticket.isClosed
                                  ? theme.colorScheme.secondary
                                  : ticket.ticketLevel.color.withValues(alpha: 0.9),
                            ),
                            child: Text(t.ticket.viewDetails),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildRowItem(String label, Widget value) {
    return Row(
      children: [
        Text(label, style: const TextStyle(fontWeight: FontWeight.w500)),
        // const Spacer(),
        value,
      ],
    );
  }

  Future<void> _closeTicket(int id) async {
    final confirmed = await showCloseTicketConfirmDialog(context);
    if (confirmed != true || !mounted) return;
    try {
      await _controller.close(id);
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(t.ticket.detail.ticketClosed)));
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(describeError(error))));
      }
    }
  }
}
