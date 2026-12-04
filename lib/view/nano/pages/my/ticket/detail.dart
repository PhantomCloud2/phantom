import 'package:material_ui/material_ui.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:phantom/gen/translations.g.dart';
import 'package:phantom/models/ticket.dart';
import 'package:phantom/state/tickets.dart';
import 'package:phantom/view/nano/pages/my/ticket/nano_ticket_ui.dart';
import 'package:phantom/view/nano/theme/nano_theme.dart';
import 'package:phantom/view/nano/widgets/nano_snackbar.dart';
import 'package:phantom/view/shared/presentation/errors.dart';
import 'package:phantom/view/shared/presentation/formatters.dart';
import 'package:phantom/utils/platform_utils.dart';

/// 对齐 HTML 原型的 Nano 工单详情页
class NanoTicketDetailPage extends ConsumerStatefulWidget {
  final int ticketId;

  const NanoTicketDetailPage({super.key, required this.ticketId});

  @override
  ConsumerState<NanoTicketDetailPage> createState() =>
      _NanoTicketDetailPageState();
}

class _NanoTicketDetailPageState extends ConsumerState<NanoTicketDetailPage> {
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
      if (mounted) _controller.startPolling();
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
    } catch (_) {}
  }

  void _scrollToBottom() {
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
    if (message.isEmpty || _isSending) return;

    try {
      await _controller.reply(message);
      if (!mounted) return;
      _replyController.clear();
      showNanoSnackBar(context, t.ticket.detail.sent);
      _scrollToBottom();
    } catch (e) {
      if (mounted) {
        showNanoSnackBar(
          context,
          formatActionError(t.ticket.detail.sendFailed, e),
          isError: true,
        );
      }
    }
  }

  Future<void> _closeTicket() async {
    final confirmed = await showNanoCloseTicketConfirmDialog(context);
    if (confirmed != true) return;

    try {
      await _controller.close();
      if (!mounted) return;
      showNanoSnackBar(context, t.ticket.detail.ticketClosed);
    } catch (e) {
      if (!mounted) return;
      showNanoSnackBar(
        context,
        formatActionError(t.ticket.detail.closeFailed, e),
        isError: true,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final tc = NanoTicketPalette.of(context);
    ref.watch(ticketDetailControllerProvider(widget.ticketId));
    ref.listen(
      ticketDetailControllerProvider(
        widget.ticketId,
      ).select((ctrl) => ctrl.state.data?.message?.length),
      (previous, next) {
        if (next != null && next > (previous ?? 0)) _scrollToBottom();
      },
    );

    return NanoTicketScaffold(
      child: SafeArea(
        bottom: false,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final isDesktop =
                PlatformUtils.isDesktop || constraints.maxWidth >= 600;
            final maxContentWidth = isDesktop ? 780.0 : 480.0;

            return Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: maxContentWidth),
                child: _buildBody(tc, isDesktop),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildBody(NanoTicketColors tc, bool isDesktop) {
    if (_isLoading) {
      return Center(
        child: CircularProgressIndicator(color: tc.primary),
      );
    }

    if (_errorMessage != null) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(
              Icons.error_outline_rounded,
              size: 56,
              color: Colors.redAccent,
            ),
            const SizedBox(height: 16),
            Text(
              _errorMessage!,
              style: const TextStyle(color: Colors.redAccent),
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: _fetchTicketDetail,
              style: FilledButton.styleFrom(
                backgroundColor: NanoColors.storePrimary,
                shape: const StadiumBorder(),
              ),
              child: Text(t.general.retry),
            ),
          ],
        ),
      );
    }

    final ticket = _ticket;
    if (ticket == null) {
      return Center(
        child: Text(
          t.ticket.detail.notFound,
          style: TextStyle(color: tc.sub),
        ),
      );
    }

    return Column(
      children: [
        // 1. 顶部 Header 栏（返回 + 标题 + 关闭工单按钮）
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              NanoGlassCircleButton(
                onTap: () => Navigator.of(context).pop(),
                child: Icon(
                  Icons.arrow_back_ios_new_rounded,
                  size: 19,
                  color: tc.ink,
                ),
              ),
              Text(
                t.ticket.detail.pageTitle,
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w600,
                  color: tc.ink,
                ),
              ),
              if (!ticket.isClosed)
                NanoGlassCircleButton(
                  onTap: _closeTicket,
                  tooltip: t.ticket.detail.closeTooltip,
                  child: const Icon(
                    Icons.check_circle_outline_rounded,
                    size: 20,
                    color: Color(0xFFE5484D),
                  ),
                )
              else
                const SizedBox(width: 44, height: 44),
            ],
          ),
        ),

        // 2. 消息历史流（可下拉刷新）
        Expanded(
          child: RefreshIndicator(
            color: tc.primary,
            onRefresh: _fetchTicketDetail,
            child: ListView(
              controller: _scrollController,
              physics: const AlwaysScrollableScrollPhysics(
                parent: BouncingScrollPhysics(),
              ),
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
              children: [
                // 工单头信息卡片
                _buildInfoHeader(tc, ticket),
                const SizedBox(height: 16),

                // 聊天气泡列表
                _buildChatThread(tc, ticket, isDesktop: isDesktop),
              ],
            ),
          ),
        ),

        // 3. 底部吸底操作栏（回复栏或锁定提示）
        _buildBottomDock(tc, ticket),
      ],
    );
  }

  Widget _buildInfoHeader(NanoTicketColors tc, Ticket ticket) {
    final level = ticket.ticketLevel;
    final statusStyle = NanoTicketStatusStyle.fromTicket(
      ticket,
      isDark: tc.isDark,
    );

    return Container(
      decoration: nanoGlassDecoration(isDark: tc.isDark, radius: 26),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              // 44x44 Flag tile
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  gradient: level.tileGradient,
                  boxShadow: [
                    BoxShadow(
                      color: level.tileShadow,
                      blurRadius: 14,
                      offset: const Offset(0, 6),
                      spreadRadius: -4,
                    ),
                  ],
                ),
                alignment: Alignment.center,
                child: const NanoFlagIcon(size: 22),
              ),
              const SizedBox(width: 12),

              // 标题与创建时间
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      ticket.subject,
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.3,
                        color: tc.ink,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Icon(
                          Icons.access_time_rounded,
                          size: 13,
                          color: tc.sub,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          '${t.ticket.detail.createdAtPrefix} ${ticket.formattedCreatedMinute}',
                          style: TextStyle(
                            fontSize: 13,
                            color: tc.sub,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),

          // 分割线
          Container(
            margin: const EdgeInsets.symmetric(vertical: 12),
            height: 1,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: tc.isDark
                    ? const [
                        Color(0x00A78BFF),
                        Color(0x38A78BFF),
                        Color(0x00A78BFF),
                      ]
                    : const [
                        Color(0x006D3AE0),
                        Color(0x296D3AE0),
                        Color(0x006D3AE0),
                      ],
              ),
            ),
          ),

          // 底部胶囊组
          Row(
            children: [
              _buildPill(
                bg: level.pillBgFor(tc.isDark),
                fg: level.pillFgFor(tc.isDark),
                dot: level.dotColor,
                label: '${t.ticket.levelPrefix} ${level.label}',
              ),
              const SizedBox(width: 8),
              _buildPill(
                bg: statusStyle.bg,
                fg: statusStyle.fg,
                dot: statusStyle.dot,
                label: statusStyle.label,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildChatThread(
    NanoTicketColors tc,
    Ticket ticket, {
    bool isDesktop = false,
  }) {
    final messages = ticket.message ?? [];
    if (messages.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 40),
        child: Center(
          child: Column(
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: tc.track,
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: Icon(
                  Icons.confirmation_number_outlined,
                  size: 26,
                  color: tc.primary,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                t.ticket.detail.noMessages,
                style: TextStyle(
                  fontSize: 14,
                  color: tc.sub,
                ),
              ),
            ],
          ),
        ),
      );
    }

    final List<Widget> widgets = [];
    for (int i = 0; i < messages.length; i++) {
      final msg = messages[i];
      final prevMsg = i > 0 ? messages[i - 1] : null;
      final nextMsg = i < messages.length - 1 ? messages[i + 1] : null;

      final isNewDay = prevMsg == null || prevMsg.dateKey != msg.dateKey;
      final prevIsSame = !isNewDay && prevMsg.isMe == msg.isMe;
      final nextIsSame = nextMsg != null &&
          nextMsg.dateKey == msg.dateKey &&
          nextMsg.isMe == msg.isMe;

      // 日期分隔胶囊
      if (isNewDay) {
        widgets.add(
          Padding(
            padding: EdgeInsets.only(top: i == 0 ? 0 : 20, bottom: 8),
            child: Center(
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                decoration: BoxDecoration(
                  color: tc.dateChipBg,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  msg.dateLabel,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: tc.dateChipText,
                  ),
                ),
              ),
            ),
          ),
        );
      }

      // 消息气泡行
      final marginTop = isNewDay ? 14.0 : (prevIsSame ? 3.0 : 14.0);
      widgets.add(
        Padding(
          padding: EdgeInsets.only(top: marginTop),
          child: _buildMessageRow(
            tc: tc,
            msg: msg,
            prevIsSame: prevIsSame,
            nextIsSame: nextIsSame,
            isDesktop: isDesktop,
          ),
        ),
      );
    }

    // 若工单待回复，在最下方展示蓝色提示胶囊
    if (!ticket.isClosed && !ticket.isReplied) {
      widgets.add(
        Padding(
          padding: const EdgeInsets.only(top: 20, bottom: 8),
          child: Center(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              decoration: BoxDecoration(
                color: tc.waitingBg,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: const BoxDecoration(
                      color: Color(0xFF4F7BFF),
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: Color(0x334F7BFF),
                          spreadRadius: 3,
                        ),
                        BoxShadow(
                          color: Color(0x994F7BFF),
                          blurRadius: 8,
                          spreadRadius: 1,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    t.ticket.detail.waitingCsPrompt,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: tc.waitingText,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: widgets,
    );
  }

  Widget _buildMessageRow({
    required NanoTicketColors tc,
    required TicketMessage msg,
    required bool prevIsSame,
    required bool nextIsSame,
    bool isDesktop = false,
  }) {
    final isMe = msg.isMe;

    // 自适应圆角算法（同侧连续消息内侧角内缩）
    final BorderRadius rad;
    if (isMe) {
      rad = BorderRadius.only(
        topLeft: const Radius.circular(22),
        topRight: Radius.circular(prevIsSame ? 8 : 22),
        bottomRight: Radius.circular(nextIsSame ? 8 : 6),
        bottomLeft: const Radius.circular(22),
      );
    } else {
      rad = BorderRadius.only(
        topLeft: Radius.circular(prevIsSame ? 8 : 22),
        topRight: const Radius.circular(22),
        bottomRight: const Radius.circular(22),
        bottomLeft: Radius.circular(nextIsSame ? 8 : 6),
      );
    }

    final bubble = Container(
      constraints: BoxConstraints(maxWidth: isDesktop ? 540 : 320),
      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 10),
      decoration: BoxDecoration(
        borderRadius: rad,
        gradient: isMe
            ? LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: tc.bubbleMeGradient,
              )
            : null,
        color: isMe ? null : tc.bubbleOtherBg,
        border: Border.all(
          color: isMe ? tc.bubbleMeBorder : tc.bubbleOtherBorder,
        ),
        boxShadow: [
          BoxShadow(
            color: tc.isDark
                ? const Color(0x3305030D)
                : const Color(0x1F6D3AE0),
            blurRadius: isMe ? 16 : 10,
            offset: Offset(0, isMe ? 6 : 2),
            spreadRadius: isMe ? -8 : -2,
          ),
        ],
      ),
      child: Text(
        msg.message,
        style: TextStyle(
          fontSize: 15,
          height: 1.5,
          color: isMe ? tc.bubbleMeText : tc.ink,
        ),
      ),
    );

    return Row(
      mainAxisAlignment: isMe ? MainAxisAlignment.end : MainAxisAlignment.start,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        // 客服头像或占位
        if (!isMe) ...[
          if (!nextIsSame)
            Container(
              width: 32,
              height: 32,
              margin: const EdgeInsets.only(bottom: 22),
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(
                  begin: Alignment(-0.8, -0.6),
                  end: Alignment(0.8, 0.6),
                  colors: [Color(0xFFB9A0FF), Color(0xFF6D3AE0)],
                ),
                boxShadow: [
                  BoxShadow(
                    color: Color(0x806D3AE0),
                    blurRadius: 12,
                    offset: Offset(0, 6),
                    spreadRadius: -4,
                  ),
                ],
              ),
              alignment: Alignment.center,
              child: const Icon(
                Icons.support_agent_rounded,
                size: 16,
                color: Colors.white,
              ),
            )
          else
            const SizedBox(width: 32),
          const SizedBox(width: 8),
        ],

        // 气泡 + 时间戳
        Column(
          crossAxisAlignment:
              isMe ? CrossAxisAlignment.end : CrossAxisAlignment.start,
          children: [
            bubble,
            if (!nextIsSame)
              Padding(
                padding: const EdgeInsets.only(top: 5, left: 6, right: 6),
                child: Text(
                  isMe
                      ? msg.timeMinute
                      : '${t.ticket.detail.customerService} · ${msg.timeMinute}',
                  style: TextStyle(
                    fontSize: 11.5,
                    color: tc.sub,
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }

  Widget _buildBottomDock(NanoTicketColors tc, Ticket ticket) {
    if (ticket.isClosed) {
      return Container(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: tc.dockFadeColors,
            stops: const [0.0, 0.42],
          ),
        ),
        child: Container(
          decoration: nanoGlassDecoration(isDark: tc.isDark, radius: 28),
          padding: const EdgeInsets.all(16),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.lock_outline_rounded,
                size: 18,
                color: tc.sub,
              ),
              const SizedBox(width: 8),
              Text(
                t.ticket.detail.ticketClosedDock,
                style: TextStyle(
                  fontSize: 14,
                  color: tc.body,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: tc.dockFadeColors,
          stops: const [0.0, 0.42],
        ),
      ),
      child: Container(
        decoration: nanoGlassDecoration(isDark: tc.isDark, radius: 28),
        padding: const EdgeInsets.fromLTRB(16, 6, 8, 6),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: TextField(
                controller: _replyController,
                maxLength: 300,
                maxLines: 4,
                minLines: 1,
                style: TextStyle(
                  fontSize: 15,
                  height: 1.5,
                  color: tc.ink,
                ),
                decoration: InputDecoration(
                  hintText: t.ticket.detail.replyPlaceholder,
                  hintStyle: TextStyle(
                    fontSize: 15,
                    color: tc.hint,
                  ),
                  counterText: '',
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  contentPadding: const EdgeInsets.symmetric(vertical: 10),
                ),
              ),
            ),
            const SizedBox(width: 8),
            ValueListenableBuilder<TextEditingValue>(
              valueListenable: _replyController,
              builder: (context, value, _) {
                final canSend = value.text.trim().isNotEmpty && !_isSending;
                return NanoScaleTap(
                  onTap: canSend ? _replyTicket : null,
                  focusShape: BoxShape.circle,
                  child: AnimatedOpacity(
                    duration: const Duration(milliseconds: 180),
                    opacity: canSend ? 1.0 : 0.35,
                    child: Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: const LinearGradient(
                          begin: Alignment(-0.8, -0.6),
                          end: Alignment(0.8, 0.6),
                          colors: [Color(0xFFB9A0FF), Color(0xFF8B5CF6)],
                        ),
                        border: Border.all(
                          color: const Color(0x66FFFFFF), // 对齐 HTML inset 0 1px 0 rgba(255,255,255,.4)
                          width: 1,
                        ),
                        boxShadow: canSend
                            ? const [
                                BoxShadow(
                                  color: Color(0x808B5CF6), // 0 8px 16px -6px rgba(139,92,246,.5)
                                  blurRadius: 16,
                                  offset: Offset(0, 8),
                                  spreadRadius: -6,
                                ),
                              ]
                            : null,
                      ),
                      alignment: Alignment.center,
                      child: _isSending
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                valueColor:
                                    AlwaysStoppedAnimation<Color>(Colors.white),
                              ),
                            )
                          : const NanoArrowUpIcon(size: 20),
                    ),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPill({
    required Color bg,
    required Color fg,
    required Color dot,
    required String label,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(
              color: dot,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: fg,
            ),
          ),
        ],
      ),
    );
  }
}
