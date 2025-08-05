import 'package:flutter/material.dart';
import 'package:phantom/gen/translations.g.dart';
import 'package:phantom/services/apis/ticket.dart';
import 'package:phantom/types/ticket.dart';
import 'dart:async';

class TicketDetailPage extends StatefulWidget {
  final int ticketId;

  const TicketDetailPage({super.key, required this.ticketId});

  @override
  State<TicketDetailPage> createState() => _TicketDetailPageState();
}

class _TicketDetailPageState extends State<TicketDetailPage> {
  final _ticketService = TicketService();
  final _replyController = TextEditingController();
  final _scrollController = ScrollController();
  bool _isLoading = false;
  bool _isSending = false;
  Ticket? _ticket;
  String? _errorMessage;
  Timer? _refreshTimer;
  int? _lastMessageCount;

  @override
  void initState() {
    super.initState();
    _fetchTicketDetail();
    // 设置自动刷新计时器
    _refreshTimer = Timer.periodic(const Duration(seconds: 3), (_) {
      if (_ticket?.status == 0) {
        _fetchTicketDetailSilently();
      }
    });
  }

  @override
  void dispose() {
    _replyController.dispose();
    _scrollController.dispose();
    _refreshTimer?.cancel();
    super.dispose();
  }

  Future<void> _fetchTicketDetail() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final response = await _ticketService.getTicket(widget.ticketId);
      setState(() {
        _ticket = response.data;
        _isLoading = false;
        _lastMessageCount = _ticket?.message?.length;
      });
      _scrollToBottom();
    } catch (e) {
      setState(() {
        _errorMessage = e.toString();
        _isLoading = false;
      });
    }
  }

  Future<void> _fetchTicketDetailSilently() async {
    try {
      final response = await _ticketService.getTicket(widget.ticketId);
      final newTicket = response.data;
      final newMessageCount = newTicket.message?.length ?? 0;
      final oldMessageCount = _lastMessageCount ?? 0;

      setState(() {
        _ticket = newTicket;
        _lastMessageCount = newMessageCount;
      });

      // 如果消息数量增加，滚动到底部
      if (newMessageCount > oldMessageCount) {
        _scrollToBottom();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content:
                  Text(t.ticket.detail.refreshFailed(error: e.toString()))),
        );
      }
    }
  }

  void _scrollToBottom() {
    // 使用微延迟确保布局已完成
    Future.delayed(const Duration(milliseconds: 100), () {
      if (_scrollController.hasClients) {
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
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(t.ticket.detail.replyEmpty)),
      );
      return;
    }

    try {
      setState(() => _isSending = true);
      await _ticketService.replyTicket(widget.ticketId, message);
      _replyController.clear();
      await _fetchTicketDetailSilently();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text(t.ticket.detail.sendFailed(error: e.toString()))),
        );
      }
    } finally {
      setState(() => _isSending = false);
    }
  }

  Future<void> _closeTicket() async {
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

    try {
      await _ticketService.closeTicket(widget.ticketId);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(t.ticket.detail.ticketClosed)),
        );
      }
      await _fetchTicketDetailSilently();
    } catch (e) {
      setState(() {
        _errorMessage = e.toString();
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text(t.ticket.detail.closeFailed(error: e.toString()))),
        );
      }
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

  String _formatDate(int timestamp) {
    final date = DateTime.fromMillisecondsSinceEpoch(timestamp * 1000);
    return date.toString().split('.')[0];
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(t.ticket.detail.pageTitle),
      ),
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
            Text(t.general.loadFailed(error: _errorMessage!),
                style: const TextStyle(color: Colors.red)),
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
            onRefresh: _fetchTicketDetailSilently,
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
        if (_ticket!.status == 0) _buildReplyInput(),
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
                          horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: _getLevelColor(_ticket!.level).withOpacity(0.2),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        t.ticket.level
                            .priority(level: _getLevelText(_ticket!.level)),
                        style: TextStyle(
                          color: _getLevelColor(_ticket!.level),
                          fontSize: 12,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: _ticket!.status == 0
                            ? Colors.green.withOpacity(0.2)
                            : Colors.grey.withOpacity(0.2),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        _ticket!.status == 0
                            ? t.ticket.status.processing
                            : t.ticket.status.closed,
                        style: TextStyle(
                          color:
                              _ticket!.status == 0 ? Colors.green : Colors.grey,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  '${t.ticket.createdAt}: ${_formatDate(_ticket!.createdAt)}',
                  style: TextStyle(color: theme.colorScheme.outline),
                ),
                Text(
                  '${t.ticket.updatedAt}: ${_formatDate(_ticket!.updatedAt)}',
                  style: TextStyle(color: theme.colorScheme.outline),
                ),
              ],
            ),
          ),
          if (_ticket != null && _ticket!.status == 0)
            Positioned(
              top: 8,
              right: 8,
              child: IconButton(
                icon: const Icon(Icons.block),
                tooltip: t.ticket.detail.closeTooltip,
                onPressed: _closeTicket,
                style: IconButton.styleFrom(
                  backgroundColor:
                      theme.colorScheme.surfaceContainer.withOpacity(0.8),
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
                                _formatDate(reply.createdAt),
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
            color: Colors.black.withOpacity(0.05),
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
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                    ),
                  )
                : Text(t.ticket.detail.send),
          ),
        ],
      ),
    );
  }
}
