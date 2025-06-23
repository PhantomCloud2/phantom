import 'dart:async';
import 'dart:io';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:phantom/data/const.dart';
import 'package:phantom/singbox/model/singbox_outbound.dart';
import 'package:phantom/singbox/model/singbox_stats.dart';
import 'package:phantom/singbox/model/singbox_status.dart';
import 'package:phantom/singbox/service/singbox_service.dart';
// import 'package:phantom/singbox/service/singbox_service_provider.dart';
import 'package:phantom/store/index.dart';
import 'package:http/http.dart' as http;
import 'package:phantom/view/page/home/nodes.dart';
import 'package:phantom/view/page/home/widget/sb_stat.dart';
import 'package:country_flags/country_flags.dart';
import 'package:phantom/app.dart' show appShellNavigatorKey;

class SingboxState extends ChangeNotifier {
  late final SingboxService _singboxService;
  late final GlobalStore _store;
  SingboxStatus status = const SingboxStatus.stopped();
  List<SingboxOutboundGroup> groups = [];
  bool cd = false;
  final _isPhantomFlag = true;
  String _host = '';

  // 是否取消启动
  bool _operationCancelled = false;

  String? _selected;

  StreamSubscription<List<SingboxOutboundGroup>>? _groupsSubscription;

  SingboxState(this._singboxService, this._store) {
    _host = _store.backendUrl;
  }

  Future<void> logToFile(dynamic message) async {
    Directory? directory;
    if (Platform.isAndroid) {
      directory = await getExternalStorageDirectory();
      if (directory != null) {
        directory = Directory('${directory.path}/Download');
      }
    } else {
      directory = await getApplicationDocumentsDirectory();
    }

    if (directory == null) {
      print('Unable to get directory for logging.');
      return;
    }

    // Create directory if it doesn't exist
    if (!await directory.exists()) {
      await directory.create(recursive: true);
    }
    final file = File('${directory.path}/log.txt');
    print(message);
    await file.writeAsString('${message}\n', mode: FileMode.append);
  }

  void _updateStatus(SingboxStatus s) {
    print(s);
    status = s;

    // 更新后要通知
    notifyListeners();
  }

  void _updateGroups(List<SingboxOutboundGroup> g) {
    print('_updateGroups() r groups: $g');
    groups = g;
    notifyListeners();
  }

  Future<void> initService() async {
    await _singboxService.init();
    _singboxService.watchStatus().listen(_updateStatus);
    _singboxService.watchLogs('').listen((msg) {
      // print('[core]: $msg');
    });

    print('sb init!');
  }

  Future<void> toggleService() async {
    await logToFile('clicked， status：$status');

    if (status == const SingboxStatus.started()) {
      await _stop();
    } else if (status == const SingboxStatus.stopping()) {
      //if (status == const SingboxStatus.stopped())
      return;
    } else if (status == const SingboxStatus.starting()) {
      _operationCancelled = true;
      await _stop();
    } else {
      await _start();
    }
  }

  // 启动
  Future<void> _start() async {
    _operationCancelled = false;
    _updateStatus(const SingboxStatus.starting());
    _groupsSubscription = _singboxService.watchGroups().listen(_updateGroups);
    await logToFile('Starting');

    final setupResult = await _singboxService.setup(true).run();
    // _groupsSubscription?.resume();
    setupResult.fold(
      (error) {
        _handleError('Error starting', error);
        // 重置状态为停止
        _updateStatus(const SingboxStatus.stopped());
      },
      (_) {
        if (_operationCancelled) {
          _updateStatus(const SingboxStatus.stopped());
          return;
        }
        _fetchConfigAndStart();
      },
    );
  }

  Future<void> _fetchConfigAndStart() async {
    if (_operationCancelled) {
      _updateStatus(const SingboxStatus.stopped());
      return;
    }

    await logToFile('Fetching configuration');
    try {
      final response = await _fetchConfiguration();

      if (_operationCancelled) {
        _updateStatus(const SingboxStatus.stopped());
        return;
      }

      if (response.statusCode == 200) {
        await logToFile('Fetched, prepare to start');
        await _startService(response.body);
      } else {
        _handleError(
            'Failed to fetch configuration', response.statusCode.toString());
      }
      // final data = await cs.getSingboxConfig(_store.sub?.token ?? '');
      // await logToFile('Get configuration：$data');
      // await logToFile(' configuration to String：${data.toString()}');
    } catch (err) {
      if (!_operationCancelled) {
        _handleError('Failed to fetch configuration', err.toString());
      }
    }
  }

  Future<void> _startService(String config) async {
    if (_operationCancelled) {
      _updateStatus(const SingboxStatus.stopped());
      return;
    }

    await logToFile('Starting service');

    // 修改配置文件以适配不同平台
    String modifiedConfig = _patchConfigForPlatform(config);

    final startResult =
        await _singboxService.start(modifiedConfig, 'Phantom', false).run();
    cd = false;
    notifyListeners();

    if (_operationCancelled) {
      _updateStatus(const SingboxStatus.stopped());
      return;
    }

    startResult.fold(
      (error) {
        // 检查是否是权限相关错误
        if (error.contains('permission') ||
            error.contains('denied') ||
            error.contains('proc')) {
          _showErrorDialog('权限不足', '应用缺少必要的系统权限，请检查VPN权限设置');
        } else {
          _showErrorDialog('启动失败', '连接服务失败: $error');
        }
        _handleError('Error starting', error);
        // 重置状态为停止
        _updateStatus(const SingboxStatus.stopped());
      },
      (s) => _handleSuccess(
        'Started successfully: $s',
      ),
    );
  }

  /// 根据平台修改配置文件
  String _patchConfigForPlatform(String originalConfig) {
    try {
      // 解析 JSON 配置
      Map<String, dynamic> config = jsonDecode(originalConfig);

      config['experimental'].remove('clash_api');

      // 根据平台设置不同的 inbounds
      if (Platform.isAndroid || Platform.isIOS) {
        // 移动平台使用 TUN 模式
        config['inbounds'] = [
          {
            "type": "tun",
            "tag": "tun-in",
            "stack": "gvisor",
            "mtu": 9000,
            "address": ["172.19.0.1/30", "2001:0470:f9da:fdfa::1/64"],
            "auto_route": true,
            "strict_route": true,
            "sniff": true,
            "sniff_override_destination": true
          }
        ];
      } else {
        // 桌面平台使用 mixed 模式
        config['inbounds'] = [
          {
            "type": "mixed",
            "tag": "mixed-in",
            "listen": "127.0.0.1",
            "listen_port": 9876,
            "sniff": true,
            "sniff_override_destination": true,
            "set_system_proxy": true
          }
        ];
      }

      // 将修改后的配置转换回 JSON 字符串
      String modifiedConfig = jsonEncode(config);

      return modifiedConfig;
    } catch (e) {
      // 如果解析或修改失败，记录错误并返回原始配置
      logToFile('Failed to patch configuration: $e');
      logToFile('Using original configuration');
      return originalConfig;
    }
  }

// 停止
  Future<void> _stop() async {
    _operationCancelled = true;
    await logToFile('Stopping service');
    _groupsSubscription?.cancel();
    final stopResult = await _singboxService.stop().run();
    stopResult.fold(
      (error) => _handleError('Error stopping', error),
      (_) => _handleSuccess('Stopped successfully'),
    );
  }

  void _handleError(String message, String error) {
    logToFile('$message: $error');
  }

  void _handleSuccess(String message) {
    logToFile(message);
  }

  void _showErrorDialog(String title, String message) {
    // 使用全局key来显示对话框，避免context问题
    Future.delayed(Duration.zero, () {
      if (appShellNavigatorKey.currentContext != null) {
        showDialog(
          context: appShellNavigatorKey.currentContext!,
          builder: (context) => AlertDialog(
            title: Text(title),
            content: Text(message),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('确定'),
              ),
            ],
          ),
        );
      } else {
        // 记录错误，无法显示对话框
        logToFile('无法显示错误对话框: $title - $message');
      }
    });
  }

  Future<http.Response> _fetchConfiguration() {
    var u = Uri.parse(
      '$_host/client/subscribe?token=${_store.sub?.token}&flag=${_isPhantomFlag ? 'phantom' : 'sing-box'}',
    );
    print('获取配置请求：${u.toString()}');
    return http.get(u);
  }

  Future<void> _selectOutbound(String groupTag, String outboundTag) async {
    final result =
        await _singboxService.selectOutbound(groupTag, outboundTag).run();
    result.fold(
      (error) => print('Error selecting outbound: $error'),
      (_) {
        print('Outbound selected successfully');
      },
    );
  }

  // 流量统计信息卡片
  Widget buildStatsInfo(BuildContext context) {
    return StreamBuilder<SingboxStats>(
      stream: _singboxService.watchStats(),
      builder: (context, snapshot) {
        if (snapshot.hasData) {
          final stats = snapshot.data!;
          return buildStatsFrame(stats, context);
        }
        return const Card(
          elevation: 0,
          margin: EdgeInsets.all(8),
          child: Padding(
            padding: EdgeInsets.all(16),
            child: Text('流量信息加载中...'),
          ),
        );
      },
    );
  }

  // 当前使用的节点（暂时无用）
  Widget buildActiveGroupsInfo() {
    return StreamBuilder<List<SingboxOutboundGroup>>(
      stream: _singboxService.watchActiveGroups(),
      builder: (context, snapshot) {
        if (snapshot.hasData) {
          final activeGroups = snapshot.data!;
          return Column(
            children: [
              Text(
                  '当前配置: ${activeGroups.isNotEmpty ? activeGroups.first.tag : "None"}'),
              Text(
                  '节点: ${activeGroups.isNotEmpty ? activeGroups.first.selected : "None"}'),
            ],
          );
        }
        return const Text('Loading active groups...');
      },
    );
  }

  // 节点选择卡片
  Widget buildGroupsList(BuildContext context) {
    final theme = Theme.of(context);
    final TextTheme textTheme = theme.textTheme;
    final ColorScheme colorScheme = theme.colorScheme;

    return Card(
      elevation: 0.0,
      child: InkWell(
        onTap: () {
          _store.toggleBottomNav();
          Navigator.push(
              context,
              MaterialPageRoute(
                  builder: (_) => NodesPage(
                          // initialSelected: groups.first.selected ?? '',
                          // groups: groups,
                          onSelect: (groupTag, nodeTag) {
                        _selectOutbound(groupTag, nodeTag);
                      }))).then((_) => _store.toggleBottomNav());
        },
        borderRadius: BorderRadius.circular(8),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '节点选择',
                style: TextStyle(
                  fontSize: theme.textTheme.titleMedium?.fontSize,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 10.0),
              // TODO: 可能会显示原始数据
              Expanded(
                child: FittedBox(
                  child: Text(
                    _selected ?? '未选择',
                    style: const TextStyle(
                      fontSize: 26.0,
                      // color: colorScheme.primary,
                    ),
                    maxLines: 1, // 限制最大行数为 1
                  ),
                ),
              ),
              const SizedBox(height: 4.0),
              Text(
                '当前配置: ${'未知'}', // 提供默认值
                style: TextStyle(
                    fontSize: textTheme.bodySmall?.fontSize,
                    color: colorScheme.secondary),
              ),
            ],
          ),
        ),
      ),
    );

    // return StreamBuilder<List<SingboxOutboundGroup>>(
    //   stream: _singboxService.watchGroups(),
    //   builder: (context, snapshot) {
    //     var activeGroups = snapshot.data?.first;
    //     final groups = snapshot.data
    //         ?.where((group) => group.type != ProxyType.urltest)
    //         .toList();
    //     _selected = activeGroups?.selected ?? '未选择'; // 提供默认值
    //     // _selected = groups.first.selected; // 提供默认值

    //     return Card(
    //       elevation: 0.0,
    //       child: InkWell(
    //         onTap: () {
    //           _store.toggleBottomNav();
    //           Navigator.push(
    //               context,
    //               MaterialPageRoute(
    //                   builder: (_) => NodesPage(
    //                       groups: groups ?? [],
    //                       initialSelected: _selected ?? '',
    //                       // stream: _singboxService.watchGroups(),
    //                       // singboxService: _singboxService, // 传入 service 实例
    //                       updateGroups: () => _groups,
    //                       onSelect: (groupTag, nodeTag) {
    //                         _selectOutbound(groupTag, nodeTag);
    //                       }))).then((_) => _store.toggleBottomNav());
    //           // showModalBottomSheet(
    //           //   context: context,
    //           //   isDismissible: true,
    //           //   showDragHandle: true,
    //           //   builder: (context) {
    //           //     return _NodeSelectionDialog(
    //           //       groups: groups ?? [],
    //           //       initialSelected: _selected ?? '', // 使用 _selected
    //           //       onSelect: (groupTag, nodeTag) {
    //           //         _selectOutbound(groupTag, nodeTag);
    //           //       },
    //           //     );
    //           //   },
    //           // );
    //         },
    //         borderRadius: BorderRadius.circular(8),
    //         child: Padding(
    //           padding: const EdgeInsets.all(14),
    //           child: Column(
    //             crossAxisAlignment: CrossAxisAlignment.start,
    //             children: [
    //               Text(
    //                 '节点选择',
    //                 style: TextStyle(
    //                   fontSize: theme.textTheme.titleMedium?.fontSize,
    //                   fontWeight: FontWeight.w500,
    //                 ),
    //               ),
    //               const SizedBox(height: 10.0),
    //               // TODO: 可能会显示原始数据
    //               Expanded(
    //                 child: FittedBox(
    //                   child: Text(
    //                     _selected ?? '',
    //                     style: const TextStyle(
    //                       fontSize: 26.0,
    //                       // color: colorScheme.primary,
    //                     ),
    //                     maxLines: 1, // 限制最大行数为 1
    //                   ),
    //                 ),
    //               ),
    //               const SizedBox(height: 4.0),
    //               Text(
    //                 '当前配置: ${activeGroups?.tag ?? '未知'}', // 提供默认值
    //                 style: TextStyle(
    //                     fontSize: textTheme.bodySmall?.fontSize,
    //                     color: colorScheme.secondary),
    //               ),
    //             ],
    //           ),
    //         ),
    //       ),
    //     );
    //   },
    // );
  }
}

// 新增一个 StatefulWidget 来管理节点选择对话框
class _NodeSelectionDialog extends StatefulWidget {
  final List<SingboxOutboundGroup> groups;
  final String initialSelected;
  final Function(String groupTag, String nodeTag) onSelect;

  const _NodeSelectionDialog({
    required this.groups,
    required this.initialSelected,
    required this.onSelect,
  });

  @override
  State<_NodeSelectionDialog> createState() => _NodeSelectionDialogState();
}

class _NodeSelectionDialogState extends State<_NodeSelectionDialog> {
  late String _selected;

  @override
  void initState() {
    super.initState();
    _selected = widget.initialSelected;
  }

  @override
  Widget build(BuildContext context) {
    return ListView.builder(
      itemCount: widget.groups.expand((group) => group.items).length,
      itemBuilder: (context, index) {
        final items = widget.groups.expand((group) => group.items).toList();
        final e = items[index];
        return RadioListTile(
          value: e.tag,
          title: Row(
            children: [
              CountryFlag.fromCountryCode(
                  countryCodes[e.tag.split('-').first] ?? '',
                  height: 14,
                  width: 16),
              const SizedBox(
                width: 4.0,
              ),
              Text(e.tag, style: const TextStyle(fontSize: 14.5)),
              const Spacer(),
              Text(
                '${e.urlTestDelay > 999 ? '999' : e.urlTestDelay}ms',
                style: TextStyle(
                  color: e.urlTestDelay > 999
                      ? Colors.red
                      : e.urlTestDelay > 444
                          ? Colors.orange
                          : Colors.green,
                  fontSize: 12.0,
                ),
              ),
            ],
          ),
          groupValue: _selected,
          onChanged: (value) {
            setState(() {
              _selected = value.toString();
            });
            widget.onSelect(
                widget.groups
                    .firstWhere((group) => group.items.contains(e))
                    .tag,
                value.toString());
          },
        );
      },
    );
  }
}
