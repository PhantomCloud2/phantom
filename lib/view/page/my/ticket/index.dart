import 'package:flutter/material.dart';
import 'package:phantom/gen/translations.g.dart';
import 'package:phantom/services/apis/ticket.dart';
import 'package:phantom/types/ticket.dart';
import 'package:phantom/view/page/my/ticket/detail.dart';

class TicketListPage extends StatefulWidget {
  const TicketListPage({super.key});

  @override
  State<TicketListPage> createState() => _TicketListPageState();
}

class _TicketListPageState extends State<TicketListPage> {
  final _ticketService = TicketService();
  bool _isLoading = false;
  List<Ticket> _tickets = [];
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _fetchTickets();
  }

  Future<void> _fetchTickets() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final response = await _ticketService.getTicketList();
      setState(() {
        _tickets = response.data;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _errorMessage = e.toString();
        _isLoading = false;
      });
    }
  }

  String _getLevelText(int level) {
    switch (level) {
      case 0:
        return t.ticket.level.low;
      case 1:
        return t.ticket.level.medium;
      case 2:
        return t.ticket.level.high;
      default:
        return t.ticket.level.unknown;
    }
  }

  Color _getLevelColor(int level) {
    switch (level) {
      case 0:
        return Colors.blue;
      case 1:
        return Colors.orange;
      case 2:
        return Colors.red;
      default:
        return Colors.grey;
    }
  }

  String _getReplyStatusText(int replyStatus) {
    return replyStatus == 0
        ? t.ticket.status.replied
        : t.ticket.status.notReplied;
  }

  String _formatDate(int timestamp) {
    final date = DateTime.fromMillisecondsSinceEpoch(timestamp * 1000);
    return date.toString().split('.')[0];
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(t.ticket.pageTitle),
      ),
      body: RefreshIndicator(
        onRefresh: _fetchTickets,
        child: _buildBody(),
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
            Text(t.general.loadFailed(error: _errorMessage!),
                style: const TextStyle(color: Colors.red)),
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
            Text(t.ticket.noTickets,
                style: const TextStyle(color: Colors.grey)),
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
            color: ticket.status == 1
                ? null
                : _getLevelColor(ticket.level).withOpacity(0.05),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ClipRRect(
                  borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(8)), // 设置圆角半径
                  child: Container(
                    color: ticket.status == 1
                        ? theme.colorScheme.surfaceContainer
                        : _getLevelColor(ticket.level).withOpacity(0.3),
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
                                horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                              color:
                                  _getLevelColor(ticket.level).withOpacity(0.2),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              _getLevelText(ticket.level),
                              style: TextStyle(
                                color: _getLevelColor(ticket.level),
                                fontSize: 12,
                              ),
                            ),
                          )),
                      const SizedBox(
                        height: 6.0,
                      ),
                      _buildRowItem(
                        '${t.ticket.status.label}: ',
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                            color: ticket.status == 0
                                ? ((ticket.replyStatus == 0
                                        ? Colors.green
                                        : Colors.orange)
                                    .withOpacity(0.2))
                                : Colors.grey.withOpacity(0.2),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            ticket.status == 0
                                ? _getReplyStatusText(ticket.replyStatus)
                                : t.ticket.status.closed,
                            style: TextStyle(
                              color: ticket.status == 0
                                  ? (ticket.replyStatus == 0
                                      ? Colors.green
                                      : Colors.orange)
                                  : Colors.grey,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(
                        height: 6.0,
                      ),
                      _buildRowItem(
                          '${t.ticket.createdAt}: ',
                          Text(
                            _formatDate(ticket.createdAt),
                            style: TextStyle(color: theme.colorScheme.outline),
                          )),
                      const SizedBox(
                        height: 6.0,
                      ),
                      _buildRowItem(
                          '${t.ticket.updatedAt}: ',
                          Text(
                            _formatDate(ticket.updatedAt),
                            style: TextStyle(color: theme.colorScheme.outline),
                          )),
                      const SizedBox(height: 16.0),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          if (ticket.status == 0)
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
                                      builder: (_) => TicketDetailPage(
                                            ticketId: ticket.id,
                                          ))).then((_) => _fetchTickets());
                            },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: ticket.status == 1
                                  ? theme.colorScheme.secondary
                                  : _getLevelColor(ticket.level)
                                      .withOpacity(0.9),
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
        Text(
          label,
          style: const TextStyle(fontWeight: FontWeight.w500),
        ),
        // const Spacer(),
        value
      ],
    );
  }

  Future<void> _closeTicket(int id) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(t.general.warn),
        content: Text(t.ticket.detail.closeConfirmContent),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(t.general.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(t.general.confirm),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    setState(() => _isLoading = true);
    try {
      await _ticketService.closeTicket(id);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(t.ticket.detail.ticketClosed)),
      );
      _fetchTickets();
    } catch (e) {
      setState(() {
        _errorMessage = e.toString();
        _isLoading = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text(t.ticket.detail.closeFailed(error: e.toString()))),
      );
    }
  }
}
