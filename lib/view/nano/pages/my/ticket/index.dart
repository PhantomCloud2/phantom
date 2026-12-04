import 'package:material_ui/material_ui.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:phantom/gen/translations.g.dart';
import 'package:phantom/models/ticket.dart';
import 'package:phantom/models/ticket_quota.dart';
import 'package:phantom/state/tickets.dart';
import 'package:phantom/view/nano/pages/my/ticket/create.dart';
import 'package:phantom/view/nano/pages/my/ticket/detail.dart';
import 'package:phantom/view/nano/pages/my/ticket/nano_ticket_ui.dart';
import 'package:phantom/view/nano/theme/nano_theme.dart';
import 'package:phantom/view/nano/widgets/nano_snackbar.dart';
import 'package:phantom/view/shared/presentation/errors.dart';
import 'package:phantom/view/shared/presentation/formatters.dart';
import 'package:phantom/utils/platform_utils.dart';

enum _TicketFilter { all, pending, completed }

/// 对齐 HTML 原型的 Nano 工单列表页
class NanoTicketListPage extends ConsumerStatefulWidget {
  const NanoTicketListPage({super.key});

  @override
  ConsumerState<NanoTicketListPage> createState() => _NanoTicketListPageState();
}

class _NanoTicketListPageState extends ConsumerState<NanoTicketListPage> {
  _TicketFilter _filter = _TicketFilter.all;

  TicketListController get _controller =>
      ref.read(ticketListControllerProvider);
  bool get _isLoading => _controller.state.loading && _controller.state.data == null;
  List<Ticket> get _tickets => _controller.state.data ?? [];
  TicketQuota? get _quota => _controller.quota;
  String? get _errorMessage => _controller.state.error == null
      ? null
      : formatActionError(t.general.loadFailed, _controller.state.error);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _fetchTickets();
    });
  }

  Future<void> _fetchTickets() async {
    try {
      await _controller.refresh();
    } catch (_) {}
  }

  void _onTapNewTicket() {
    final quota = _quota;
    final isFull = quota != null &&
        !quota.isUnlimited &&
        (quota.remaining != null && quota.remaining! <= 0);

    if (isFull) {
      showNanoSnackBar(context, t.ticket.quotaExhaustedToast, isError: true);
      return;
    }

    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const NanoCreateTicketPage()),
    ).then((val) {
      if (val == true) _fetchTickets();
    });
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(ticketListControllerProvider);
    final tc = NanoTicketPalette.of(context);

    return NanoTicketScaffold(
      child: SafeArea(
        bottom: false,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final isDesktop =
                PlatformUtils.isDesktop || constraints.maxWidth >= 600;
            final maxContentWidth = isDesktop ? 780.0 : 480.0;
            final horizontalPadding = isDesktop ? 28.0 : 20.0;

            return RefreshIndicator(
              color: tc.primary,
              onRefresh: _fetchTickets,
              child: Align(
                alignment: Alignment.topCenter,
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: maxContentWidth),
                  child: _buildBody(tc, isDesktop, horizontalPadding),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildBody(
    NanoTicketColors tc,
    bool isDesktop,
    double horizontalPadding,
  ) {
    if (_isLoading) {
      return Center(
        child: CircularProgressIndicator(color: tc.primary),
      );
    }

    if (_errorMessage != null && _tickets.isEmpty) {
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
              onPressed: _fetchTickets,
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

    // 分类与排序逻辑（客服已回复 > 待客服回复 > 已完成，同状态按创建时间倒序）
    final uncompleted = _tickets.where((x) => !x.isClosed).toList();
    final completed = _tickets.where((x) => x.isClosed).toList();

    List<Ticket> currentList;
    switch (_filter) {
      case _TicketFilter.all:
        currentList = List.of(_tickets);
        break;
      case _TicketFilter.pending:
        currentList = List.of(uncompleted);
        break;
      case _TicketFilter.completed:
        currentList = List.of(completed);
        break;
    }

    currentList.sort((a, b) {
      final rankA = a.isClosed ? 2 : (a.isReplied ? 0 : 1);
      final rankB = b.isClosed ? 2 : (b.isReplied ? 0 : 1);
      if (rankA != rankB) return rankA.compareTo(rankB);
      return b.createdAt.compareTo(a.createdAt);
    });

    final quota = _quota ?? TicketQuota.defaultUnlimited(used: _tickets.length);
    final isFull = !quota.isUnlimited &&
        (quota.remaining != null && quota.remaining! <= 0);

    final topPadding = isDesktop ? 20.0 : 16.0;

    return CustomScrollView(
      physics: const BouncingScrollPhysics(),
      slivers: [
        SliverPadding(
          padding: EdgeInsets.fromLTRB(
            horizontalPadding,
            topPadding,
            horizontalPadding,
            16,
          ),
          sliver: SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // 1. 顶部 Nav 栏（返回 + 居中标题 + 创建）
                _buildNav(tc, isFull),
                const SizedBox(height: 18),

                // 2. 配额卡片
                _buildQuotaCard(tc, quota, isFull),
                const SizedBox(height: 20),

                // 3. 分段筛选器（桌面端左对齐，移动端撑满）
                _buildSegmentFilterWrapper(
                  tc: tc,
                  isDesktop: isDesktop,
                  totalCount: _tickets.length,
                  uncompletedCount: uncompleted.length,
                  completedCount: completed.length,
                ),
              ],
            ),
          ),
        ),
        if (currentList.isEmpty)
          SliverPadding(
            padding: EdgeInsets.fromLTRB(
              horizontalPadding,
              0,
              horizontalPadding,
              48,
            ),
            sliver: SliverToBoxAdapter(child: _buildEmptyState(tc)),
          )
        else
          SliverPadding(
            padding: EdgeInsets.fromLTRB(
              horizontalPadding,
              0,
              horizontalPadding,
              48,
            ),
            sliver: SliverList.builder(
              itemCount: currentList.length,
              itemBuilder: (context, index) => RepaintBoundary(
                child: _buildTicketCard(tc, currentList[index]),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildNav(NanoTicketColors tc, bool isFull) {
    return Stack(
      alignment: Alignment.center,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            NanoGlassCircleButton(
              onTap: () => Navigator.of(context).maybePop(),
              child: Icon(
                Icons.arrow_back_ios_new_rounded,
                size: 19,
                color: tc.ink,
              ),
            ),
            NanoGlassCircleButton(
              onTap: _onTapNewTicket,
              opacity: isFull ? 0.45 : 1.0,
              child: Icon(
                Icons.add_rounded,
                size: 24,
                color: tc.primary,
              ),
            ),
          ],
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 56),
          child: Text(
            t.ticket.pageTitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w600,
              color: tc.ink,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildQuotaCard(
    NanoTicketColors tc,
    TicketQuota quota,
    bool isFull,
  ) {
    final double fraction;
    if (quota.isUnlimited) {
      fraction = 1.0;
    } else {
      final total = quota.limit ?? 1;
      fraction = total > 0 ? (quota.used / total).clamp(0.0, 1.0) : 0.0;
    }

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(32),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: tc.quotaColors,
        ),
        border: Border.all(color: tc.quotaBorder, width: 1),
        boxShadow: [
          BoxShadow(
            color: tc.isDark
                ? const Color(0x4005030D)
                : const Color(0x146D3AE0),
            blurRadius: tc.isDark ? 12 : 2,
            offset: const Offset(0, 1),
          ),
          BoxShadow(
            color: tc.isDark
                ? const Color(0x3305030D)
                : const Color(0x596D3AE0),
            blurRadius: 36,
            offset: const Offset(0, 18),
            spreadRadius: -12,
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          // 右上角紫色光晕（严格采用同色透明度渐变，杜绝使用 Colors.transparent 导致生成黑灰脏色过渡）
          Positioned(
            right: -30,
            top: -45,
            child: IgnorePointer(
              child: Container(
                width: 220,
                height: 220,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: tc.isDark
                        ? const [Color(0x40A78BFA), Color(0x00A78BFA)]
                        : const [Color(0x80A78BFA), Color(0x00A78BFA)],
                    stops: const [0.0, 0.75],
                  ),
                ),
              ),
            ),
          ),

          // 主内容
          Padding(
            padding: const EdgeInsets.all(22),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // 工单小图标 + 标题
                      Row(
                        children: [
                          Container(
                            width: 26,
                            height: 26,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(9),
                              gradient: const LinearGradient(
                                begin: Alignment(-0.8, -0.6),
                                end: Alignment(0.8, 0.6),
                                colors: [Color(0xFFB9A0FF), Color(0xFF6D3AE0)],
                              ),
                              boxShadow: const [
                                BoxShadow(
                                  color: Color(0x996D3AE0),
                                  blurRadius: 10,
                                  offset: Offset(0, 4),
                                  spreadRadius: -3,
                                ),
                              ],
                            ),
                            alignment: Alignment.center,
                            child: const Icon(
                              Icons.confirmation_number_rounded,
                              size: 14,
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            t.ticket.monthlyQuotaTitle,
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: tc.body,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),

                      // 大数字配额
                      RichText(
                        text: TextSpan(
                          children: [
                            TextSpan(
                              text: '${quota.used}',
                              style: TextStyle(
                                fontSize: 44,
                                fontWeight: FontWeight.w700,
                                letterSpacing: -1.5,
                                color: tc.primaryDark,
                              ),
                            ),
                            TextSpan(
                              text: quota.isUnlimited
                                  ? ' / ${t.ticket.infinitySymbol}'
                                  : ' / ${quota.limit} ${t.ticket.timesUnit}',
                              style: TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.w500,
                                color: tc.quotaSub,
                              ),
                            ),
                          ],
                        ),
                      ),

                      // 插槽指示条
                      const SizedBox(height: 14),
                      _buildSlots(tc, quota),

                      // 已用完胶囊
                      if (isFull) ...[
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: tc.track,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            t.ticket.quotaExhausted,
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: tc.primaryDark,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),

                // 右侧环形进度
                SizedBox(
                  width: 100,
                  height: 100,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      CustomPaint(
                        size: const Size(100, 100),
                        painter: TicketQuotaRingPainter(
                          progress: fraction,
                          isUnlimited: quota.isUnlimited,
                          isDark: tc.isDark,
                        ),
                      ),
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            t.ticket.remaining,
                            style: TextStyle(
                              fontSize: 12,
                              color: tc.sub,
                            ),
                          ),
                          Text(
                            quota.isUnlimited
                                ? t.ticket.infinitySymbol
                                : '${quota.remaining ?? 0}',
                            style: TextStyle(
                              fontSize: 30,
                              height: 1.1,
                              fontWeight: FontWeight.w700,
                              color: tc.primaryDark,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSlots(NanoTicketColors tc, TicketQuota quota) {
    if (quota.isUnlimited) {
      return Container(
        height: 8,
        width: 120,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(999),
          gradient: const LinearGradient(
            colors: [Color(0xFFA78BFA), Color(0xFF6D3AE0)],
          ),
          boxShadow: const [
            BoxShadow(
              color: Color(0x666D3AE0),
              blurRadius: 6,
              offset: Offset(0, 2),
            ),
          ],
        ),
      );
    }

    final total = (quota.limit ?? 1).clamp(1, 10);
    final used = quota.used.clamp(0, total);

    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 140),
      child: Row(
        children: List.generate(total, (i) {
          final isOn = i < used;
          return Expanded(
            child: Container(
              margin: EdgeInsets.only(right: i == total - 1 ? 0 : 6),
              height: 8,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(999),
                color: isOn ? null : tc.track,
                gradient: isOn
                    ? const LinearGradient(
                        colors: [Color(0xFFA78BFA), Color(0xFF6D3AE0)],
                      )
                    : null,
                boxShadow: isOn
                    ? const [
                        BoxShadow(
                          color: Color(0x666D3AE0),
                          blurRadius: 6,
                          offset: Offset(0, 2),
                        ),
                      ]
                    : null,
              ),
            ),
          );
        }),
      ),
    );
  }

  Widget _buildSegmentFilterWrapper({
    required NanoTicketColors tc,
    required bool isDesktop,
    required int totalCount,
    required int uncompletedCount,
    required int completedCount,
  }) {
    final segment = _buildSegmentFilter(
      tc: tc,
      totalCount: totalCount,
      uncompletedCount: uncompletedCount,
      completedCount: completedCount,
    );
    if (!isDesktop) return segment;
    return Align(
      alignment: Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440),
        child: segment,
      ),
    );
  }

  Widget _buildSegmentFilter({
    required NanoTicketColors tc,
    required int totalCount,
    required int uncompletedCount,
    required int completedCount,
  }) {
    final items = [
      (
        filter: _TicketFilter.all,
        label: '${t.ticket.filterAll} $totalCount',
        dot: const Color(0xFF8B5CF6),
        glow: const Color(0xBFA78BFA),
      ),
      (
        filter: _TicketFilter.pending,
        label: '${t.ticket.filterPending} $uncompletedCount',
        dot: const Color(0xFFF5A623),
        glow: const Color(0xBFF5A623),
      ),
      (
        filter: _TicketFilter.completed,
        label: '${t.ticket.filterCompleted} $completedCount',
        dot: const Color(0xFF2FBF71),
        glow: const Color(0xBF2FBF71),
      ),
    ];

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: tc.segmentTrack,
        borderRadius: BorderRadius.circular(999),
        border: tc.isDark ? Border.all(color: tc.glassBorder) : null,
      ),
      child: Row(
        children: items.map((item) {
          final isSelected = _filter == item.filter;
          return Expanded(
            child: NanoFocusable(
              focusBorderRadius: BorderRadius.circular(999),
              onTap: () => setState(() => _filter = item.filter),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                height: 40,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(999),
                  color: isSelected ? tc.segmentActiveBg : Colors.transparent,
                  boxShadow: isSelected
                      ? [
                          BoxShadow(
                            color: tc.isDark
                                ? const Color(0x3D05030D)
                                : const Color(0x2E6D3AE0),
                            blurRadius: 8,
                            offset: const Offset(0, 2),
                          ),
                        ]
                      : null,
                ),
                alignment: Alignment.center,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: item.dot,
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: item.dot.withValues(alpha: 0.2),
                            spreadRadius: 3,
                          ),
                          BoxShadow(
                            color: item.glow,
                            blurRadius: 8,
                            spreadRadius: 1,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 7),
                    Flexible(
                      child: Text(
                        item.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight:
                              isSelected ? FontWeight.w600 : FontWeight.w500,
                          color: isSelected ? tc.primaryDark : tc.body,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildTicketCard(NanoTicketColors tc, Ticket ticket) {
    final level = ticket.ticketLevel;
    final statusStyle = NanoTicketStatusStyle.fromTicket(
      ticket,
      isDark: tc.isDark,
    );
    final isUnread = !ticket.isClosed && ticket.isReplied; // 客服已回复未处理

    final lastMsg = (ticket.message != null && ticket.message!.isNotEmpty)
        ? ticket.message!.last
        : null;

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: NanoScaleTap(
        focusBorderRadius: BorderRadius.circular(26),
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => NanoTicketDetailPage(ticketId: ticket.id),
            ),
          ).then((_) => _fetchTickets());
        },
        child: Container(
          decoration: nanoGlassDecoration(isDark: tc.isDark, radius: 26),
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 顶部：等级旗帜图标 + 标题与时间 + 箭头
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  // 44x44 Flag tile
                  Stack(
                    clipBehavior: Clip.none,
                    children: [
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
                      // 客服已回复时未读紫色圆点提示关注
                      if (isUnread)
                        Positioned(
                          top: -3,
                          right: -3,
                          child: Container(
                            width: 12,
                            height: 12,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: tc.primary,
                              border:
                                  Border.all(color: tc.unreadBorder, width: 2),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(width: 12),

                  // 标题与时间
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          ticket.subject,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w600,
                            letterSpacing: -0.2,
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
                              ticket.formattedCreatedMinute,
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

                  // Chevron-right
                  Icon(
                    Icons.chevron_right_rounded,
                    size: 20,
                    color: tc.sub,
                  ),
                ],
              ),

              // 最新消息摘要（若有）
              if (lastMsg != null) ...[
                const SizedBox(height: 12),
                RichText(
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  text: TextSpan(
                    style: TextStyle(
                      fontSize: 14,
                      height: 1.5,
                      color: tc.body,
                    ),
                    children: [
                      TextSpan(
                        text: lastMsg.isMe
                            ? '${t.ticket.detail.you}: '
                            : '${t.ticket.detail.customerService}: ',
                        style: TextStyle(
                          color: tc.infoHeaderPrefix,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      TextSpan(text: lastMsg.message),
                    ],
                  ),
                ),
              ],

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

              // 底部状态胶囊组
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _buildPill(
                    bg: level.pillBgFor(tc.isDark),
                    fg: level.pillFgFor(tc.isDark),
                    dot: level.dotColor,
                    label: '${t.ticket.levelPrefix} ${level.label}',
                  ),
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

  Widget _buildEmptyState(NanoTicketColors tc) {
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
              t.ticket.noTickets,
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
}
