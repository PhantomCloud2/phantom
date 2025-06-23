import 'package:country_flags/country_flags.dart';
import 'package:flutter/material.dart';
import 'package:phantom/data/const.dart';
import 'package:phantom/singbox/model/singbox_outbound.dart';
import 'package:phantom/singbox/model/singbox_proxy_type.dart';
// import 'package:phantom/singbox/service/singbox_service.dart';
// import 'package:phantom/store/sb.dart';
import 'dart:async';

import 'package:phantom/store/sb.dart';
import 'package:provider/provider.dart';

class NodesPage extends StatefulWidget {
  // final List<SingboxOutboundGroup> groups;
  // final String initialSelected;
  // final Stream<List<SingboxOutboundGroup>> stream;
  final Function(String groupTag, String nodeTag) onSelect;
  // final List<SingboxOutboundGroup> Function() updateGroups;
  // final SingboxService? singboxService; // 添加这个参数用于刷新

  const NodesPage({
    // required this.groups,
    // required this.initialSelected,
    // required this.updateGroups,
    // required this.stream,
    required this.onSelect,
    // this.singboxService, // 可选参数
    super.key,
  });

  @override
  State<NodesPage> createState() => _NodesPageState();
}

class _NodesPageState extends State<NodesPage> {
  // late String _selected;
  // late List<SingboxOutboundGroup> _currentGroups;
  bool _isLoading = false;
  bool _isRefreshing = false;

  @override
  void initState() {
    super.initState();
    // _selected = widget.initialSelected;
    // _currentGroups = widget.groups;
  }

  @override
  void dispose() {
    super.dispose();
  }

  Color _getDelayColor(int delay) {
    if (delay > 999 || delay == 0) return Theme.of(context).colorScheme.error;
    if ((delay / 3) > 120) return Colors.orange;
    return Colors.green;
  }

  String _getDelayText(int delay) {
    return (delay > 999 || delay == 0)
        ? '超时'
        : '${(delay / 3).floor() < 22 ? 22 : (delay / 3).floor()} ms';
  }

  // 刷新节点延迟的方法
  Future<void> _refreshNodeDelays() async {
    if (_isRefreshing) return;

    try {
      if (mounted) {
        setState(() {
          // _currentGroups = widget.updateGroups();
          // print('_currentGroups: $_currentGroups');
          _isRefreshing = true;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('节点延迟刷新完成'),
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('刷新失败: $e'),
            behavior: SnackBarBehavior.floating,
            backgroundColor: Theme.of(context).colorScheme.error,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isRefreshing = false;
        });
      }
    }
  }

  Widget _buildNodeCard(List<SingboxOutboundGroup> currentGroups,
      String selected, dynamic item, int index) {
    final isSelected = selected == item.tag;
    final theme = Theme.of(context);

    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Card(
        elevation: isSelected ? 8 : 0,
        shadowColor:
            isSelected ? theme.colorScheme.primary.withOpacity(0.3) : null,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: isSelected
              ? BorderSide(color: theme.colorScheme.primary, width: 2)
              : BorderSide.none,
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () {
            setState(() {
              selected = item.tag;
            });
            widget.onSelect(
                currentGroups
                    .firstWhere((group) => group.items.contains(item))
                    .tag,
                item.tag);
          },
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                // 选中状态指示器
                AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: isSelected
                          ? theme.colorScheme.primary
                          : theme.colorScheme.outline,
                      width: 2,
                    ),
                    color: isSelected
                        ? theme.colorScheme.primary
                        : Colors.transparent,
                  ),
                  child: isSelected
                      ? Icon(
                          Icons.check,
                          size: 16,
                          color: theme.colorScheme.onPrimary,
                        )
                      : null,
                ),
                const SizedBox(width: 16),

                // 国旗图标
                if (item.tag != "智能首选")
                  CountryFlag.fromCountryCode(
                    countryCodes[item.tag.split('-').first] ?? '',
                    height: 20,
                    width: 28,
                    shape: const Circle(),
                  )
                else
                  CircleAvatar(
                    key: ValueKey(item.tag),
                    backgroundColor: theme.colorScheme.primaryContainer,
                    radius: 14,
                    child: Icon(
                      Icons.webhook,
                      size: 16,
                      color: theme.colorScheme.onPrimaryContainer,
                    ),
                  ),

                const SizedBox(width: 12),

                // 节点名称
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.tag,
                        style: theme.textTheme.bodyLarge?.copyWith(
                          fontWeight:
                              isSelected ? FontWeight.w600 : FontWeight.w500,
                          color: isSelected
                              ? theme.colorScheme.primary
                              : theme.colorScheme.onSurface,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      )
                    ],
                  ),
                ),

                // 延迟信息
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: _getDelayColor(item.urlTestDelay).withOpacity(0.1),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: _getDelayColor(item.urlTestDelay).withOpacity(0.3),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        (item.urlTestDelay > 999 || item.urlTestDelay == 0)
                            ? Icons.signal_wifi_off
                            : (item.urlTestDelay / 3) > 120
                                ? Icons.network_wifi_3_bar
                                : Icons.signal_wifi_4_bar,
                        size: 14,
                        color: _getDelayColor(item.urlTestDelay),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        _getDelayText(item.urlTestDelay),
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: _getDelayColor(item.urlTestDelay),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    SingboxState sb = Provider.of<SingboxState>(context);
    // 处理当前的节点列表
    final groups =
        sb.groups.where((group) => group.type != ProxyType.urltest).toList();

    final selected = groups?.first?.selected;
    final items = groups.expand((group) => group.items).toList()
      ..sort((a, b) {
        final aTimeout = a.urlTestDelay > 999 || a.urlTestDelay == 0;
        final bTimeout = b.urlTestDelay > 999 || b.urlTestDelay == 0;
        if (aTimeout && !bTimeout) return 1;
        if (!aTimeout && bTimeout) return -1;
        return a.urlTestDelay.compareTo(b.urlTestDelay);
      });

    return Scaffold(
      backgroundColor: theme.colorScheme.surface,
      appBar: AppBar(
        title: const Text('节点选择'),
        backgroundColor: theme.colorScheme.surface,
        surfaceTintColor: theme.colorScheme.surfaceTint,
        elevation: 0,
        scrolledUnderElevation: 4,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.of(context).pop(),
        ),
        actions: [
          IconButton(
            icon: _isRefreshing
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.refresh),
            onPressed: _isRefreshing ? null : _refreshNodeDelays,
          ),
        ],
      ),
      body: Column(
        children: [
          // 节点统计信息
          if (items.isNotEmpty)
            Container(
              margin: const EdgeInsets.symmetric(horizontal: 16),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: theme.colorScheme.primaryContainer.withOpacity(0.3),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.info_outline,
                    size: 16,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '共找到 ${items.length} 个节点',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const Spacer(),
                  if (selected != null)
                    Text(
                      '已选择: $selected',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.primary,
                        fontWeight: FontWeight.w500,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                ],
              ),
            ),

          const SizedBox(height: 8),

          // 节点列表
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : items.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.search_off,
                              size: 64,
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                            const SizedBox(height: 16),
                            Text(
                              '未找到匹配的节点',
                              style: theme.textTheme.headlineSmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              '请尝试刷新或检查配置',
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      )
                    : ListView.builder(
                        itemCount: items.length,
                        itemBuilder: (context, index) {
                          return _buildNodeCard(
                              groups, selected ?? '', items[index], index);
                        },
                      ),
          ),
        ],
      ),
    );
  }
}
