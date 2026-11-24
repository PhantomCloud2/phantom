import 'package:phantom/view/shared/presentation/errors.dart';
import 'package:phantom/view/shared/presentation/formatters.dart';
import 'package:material_ui/material_ui.dart';
import 'package:phantom/gen/translations.g.dart';
import 'package:phantom/state/tickets.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:phantom/models/ticket.dart';
import 'package:phantom/view/phantom/pages/my/ticket/ticket_ui.dart';
import 'dart:async';

class TicketDetailPage extends ConsumerStatefulWidget {
  final int ticketId;

  const TicketDetailPage({super.key, required this.ticketId});

  @override
  ConsumerState<TicketDetailPage> createState() => _TicketDetailPageState();
}

class _TicketDetailPageState extends ConsumerState<TicketDetailPage> {
  TicketDetailController get _controller =>
      ref.read(ticketDetailControllerProvider(widget.ticketId));
  final _replyController = TextEditingController();
  final _scrollController = ScrollController();
  bool get _isLoading =>
      _controller.state.loading && _controller.state.data == null;
  bool get _isSending => _controller.state.busy;
  Ticket? get _ticket => _controller.state.data;
  String? get _errorMessage =>
      _controller.state.data == null && _controller.state.error != null
      ? formatActionError(t.general.loadFailed, _controller.state.error)
      : null;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _controller.startPolling();
      }
    });
  }

  @override
  void dispose() {
    _replyController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _fetchTicketDetail() async {
    try {
      await _controller.refresh();
    } catch (_) {
      /* Rendered from state. */
    }
  }

  void _scrollToBottom() {
    // 使用微延迟确保布局已完成
    Future.delayed(const Duration(milliseconds: 100), () {
      if (mounted && _scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _replyTicket() async {
    final message = _replyController.text.trim();
    if (message.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(t.ticket.detail.replyEmpty)));
      return;
    }

    try {
      await _controller.reply(message);
      if (!mounted) return;
      _replyController.clear();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(formatActionError(t.ticket.detail.sendFailed, e)),
          ),
        );
      }
    }
  }

  Future<void> _closeTicket() async {
    final confirmed = await showCloseTicketConfirmDialog(context);

    if (confirmed != true) return;

    try {
      await _controller.close();
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(t.ticket.detail.ticketClosed)));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(formatActionError(t.ticket.detail.closeFailed, e)),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(ticketDetailControllerProvider(widget.ticketId));
    ref.listen(
      ticketDetailControllerProvider(
        widget.ticketId,
      ).select((controller) => controller.state.data?.message?.length),
      (previous, next) {
        if (next != null && next > (previous ?? 0)) _scrollToBottom();
      },
    );
    return Scaffold(
      appBar: AppBar(title: Text(t.ticket.detail.pageTitle)),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    final ThemeData theme = Theme.of(context);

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
            FilledButton.icon(
              onPressed: _fetchTicketDetail,
              icon: const Icon(Icons.refresh_outlined),
              style: ElevatedButton.styleFrom(
                backgroundColor: theme.colorScheme.primary,
              ),
              label: Text(t.general.retry),
            ),
          ],
        ),
      );
    }

    if (_ticket == null) {
      return Center(child: Text(t.ticket.detail.notFound));
    }

    return Column(
      children: [
        Expanded(
          child: RefreshIndicator(
            onRefresh: _fetchTicketDetail,
            child: SingleChildScrollView(
              controller: _scrollController,
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildTicketHeader(),
                  const Divider(height: 32),
                  if (_ticket?.message != null &&
                      _ticket!.message!.isNotEmpty) ...[
                    Text(
                      t.ticket.detail.replyHistory,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    ..._buildReplies(),
                  ],
                ],
              ),
            ),
          ),
        ),
        if (_ticket!.isOpen) _buildReplyInput(),
      ],
    );
  }

  Widget _buildTicketHeader() {
    final ThemeData theme = Theme.of(context);
    return Card(
      margin: EdgeInsets.zero,
      elevation: 0,
      color: theme.colorScheme.surfaceContainer,
      child: Stack(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _ticket!.subject,
                  style: TextStyle(
                    fontSize: theme.textTheme.titleMedium?.fontSize,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: _ticket!.ticketLevel.color.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        t.ticket.level.priority(
                          level: _ticket!.ticketLevel.label,
                        ),
                        style: TextStyle(
                          color: _ticket!.ticketLevel.color,
                          fontSize: 12,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: _ticket!.isOpen
                            ? Colors.green.withValues(alpha: 0.2)
                            : Colors.grey.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        _ticket!.isOpen
                            ? t.ticket.status.processing
                            : t.ticket.status.closed,
                        style: TextStyle(
                          color: _ticket!.isOpen ? Colors.green : Colors.grey,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  '${t.ticket.createdAt}: ${_ticket!.formattedCreatedAt}',
                  style: TextStyle(color: theme.colorScheme.outline),
                ),
                Text(
                  '${t.ticket.updatedAt}: ${_ticket!.formattedUpdatedAt}',
                  style: TextStyle(color: theme.colorScheme.outline),
                ),
              ],
            ),
          ),
          if (_ticket != null && _ticket!.isOpen)
            Positioned(
              top: 8,
              right: 8,
              child: IconButton(
                icon: const Icon(Icons.block),
                tooltip: t.ticket.detail.closeTooltip,
                onPressed: _closeTicket,
                style: IconButton.styleFrom(
                  backgroundColor: theme.colorScheme.surfaceContainer
                      .withValues(alpha: 0.8),
                ),
              ),
            ),
        ],
      ),
    );
  }

  List<Widget> _buildReplies() {
    final ThemeData theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    return _ticket!.message!.map((reply) {
      final isAdmin = !reply.isMe;
      return Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: Card(
          margin: EdgeInsets.zero,
          elevation: 0,
          color: isAdmin ? Colors.blue.shade50 : null,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    CircleAvatar(
                      backgroundColor: colorScheme.primary.withAlpha(20),
                      child: Icon(
                        isAdmin ? Icons.support_agent : Icons.person_outline,
                        color: Colors.blue,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                isAdmin
                                    ? t.ticket.detail.customerService
                                    : t.ticket.detail.you,
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: Colors.blue.shade700,
                                ),
                              ),
                              Text(
                                reply.formattedCreatedAt,
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: Colors.grey,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(reply.message),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
    }).toList();
  }

  Widget _buildReplyInput() {
    final ThemeData theme = Theme.of(context);
    final ColorScheme colorScheme = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colorScheme.surface,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 5,
            offset: const Offset(0, -1),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: _replyController,
              decoration: InputDecoration(
                hintText: t.ticket.detail.replyPlaceholder,
                border: const OutlineInputBorder(),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
              ),
              maxLines: 3,
              minLines: 1,
              textInputAction: TextInputAction.newline,
            ),
          ),
          const SizedBox(width: 8),
          TextButton.icon(
            onPressed: _isSending ? null : _replyTicket,
            style: ElevatedButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 16),
              // backgroundColor: colorScheme.primary,
            ),
            icon: _isSending ? null : const Icon(Icons.send_outlined),
            iconAlignment: IconAlignment.end,
            label: _isSending
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Text(t.ticket.detail.send),
          ),
        ],
      ),
    );
  }
}
