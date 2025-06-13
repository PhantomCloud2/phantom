import 'package:country_flags/country_flags.dart';
import 'package:flutter/material.dart';
import 'package:phantom/data/const.dart';
import 'package:phantom/singbox/model/singbox_outbound.dart';
// import 'package:phantom/singbox/service/singbox_service.dart';
// import 'package:provider/provider.dart';

class NodesPage extends StatefulWidget {
  final List<SingboxOutboundGroup> groups;
  final String initialSelected;
  final Function(String groupTag, String nodeTag) onSelect;

  const NodesPage(
      {required this.groups,
      required this.initialSelected,
      required this.onSelect,
      super.key});

  @override
  State<NodesPage> createState() => _NodesPageState();
}

class _NodesPageState extends State<NodesPage> {
  late String _selected;
  late List<SingboxOutboundGroup> _filteredGroups;
  late TextEditingController _searchController;

  @override
  void initState() {
    super.initState();
    _selected = widget.initialSelected;
    _filteredGroups = widget.groups;
    _searchController = TextEditingController();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _filterNodes(String query) {
    setState(() {
      if (query.isEmpty) {
        _filteredGroups = widget.groups;
      } else {
        _filteredGroups = widget.groups
            .map((group) {
              final filteredItems = group.items
                  .where((item) =>
                      item.tag.toLowerCase().contains(query.toLowerCase()))
                  .toList();
              return SingboxOutboundGroup(
                tag: group.tag,
                items: filteredItems,
                type: group.type,
              );
            })
            .where((group) => group.items.isNotEmpty)
            .toList();
      }
    });
  }

  Color _getDelayColor(int delay) {
    if (delay > 999) return Theme.of(context).colorScheme.error;
    if (delay > 444) return Colors.orange;
    return Colors.green;
  }

  String _getDelayText(int delay) {
    return delay > 999 ? '超时' : '$delay ms';
  }

  Widget _buildNodeCard(dynamic item, int index) {
    final isSelected = _selected == item.tag;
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
              _selected = item.tag;
            });
            widget.onSelect(
                widget.groups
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
                if (item.tag != "♻️ 自动选择")
                  CountryFlag.fromCountryCode(
                    countryCodes[item.tag.split('-').first] ?? '',
                    height: 20,
                    width: 28,
                    shape: const Circle(),
                  )
                else
                  Container(
                    width: 28,
                    height: 20,
                    decoration: BoxDecoration(
                      color: theme.colorScheme.primaryContainer,
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Icon(
                      Icons.refresh,
                      size: 14,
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
                      ),
                      if (isSelected)
                        Text(
                          '已选中',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.primary,
                          ),
                        ),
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
                        item.urlTestDelay > 999
                            ? Icons.signal_wifi_off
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
    final items = _filteredGroups.expand((group) => group.items).toList();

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
            icon: const Icon(Icons.refresh),
            onPressed: () {
              // TODO: 刷新节点延迟的逻辑
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: const Text('正在刷新节点延迟...'),
                  behavior: SnackBarBehavior.floating,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              );
            },
          ),
        ],
      ),
      body: Column(
        children: [
          // 搜索框
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: TextField(
              controller: _searchController,
              decoration: const InputDecoration(
                border: OutlineInputBorder(),
                labelText: '搜索',
                prefixIcon: Icon(Icons.search),
                hintText: '请输入节点名称',
              ),
              onSubmitted: (value) {
                _filterNodes(value);
              },
            ),
          ),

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
                  if (_selected.isNotEmpty)
                    Text(
                      '已选择: $_selected',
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
            child: items.isEmpty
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
                          '请尝试其他搜索关键词',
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
                      return _buildNodeCard(items[index], index);
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
