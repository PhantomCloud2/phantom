import 'dart:async';
import 'dart:io';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:phantom/data/settings.dart';
import 'package:phantom/data/offline_sub.dart';
import 'package:phantom/gen/translations.g.dart';
import 'package:phantom/services/apis/user.dart';
import 'package:phantom/singbox/model/singbox_outbound.dart';
import 'package:phantom/singbox/model/singbox_stats.dart';
import 'package:phantom/singbox/model/singbox_status.dart';
import 'package:phantom/singbox/service/singbox_service.dart';
// import 'package:phantom/singbox/service/singbox_service_provider.dart';
import 'package:phantom/store/index.dart';
import 'package:phantom/utils/index.dart';
import 'package:phantom/view/page/home/nodes.dart';
import 'package:phantom/view/page/home/widget/sb_stat.dart';
import 'package:phantom/app.dart' show appShellNavigatorKey;
import 'package:phantom/view/widget/country_flag_icon.dart';
import 'package:shared_preferences/shared_preferences.dart';

class SingboxState extends ChangeNotifier {
  late final SingboxService _singboxService;
  late final GlobalStore _store;
  // late final LocalStorage localStorage;
  SingboxStatus status = const SingboxStatus.stopped();
  List<SingboxOutboundGroup> groups = [];
  List<SingboxOutboundGroup> activeGroups = [];
  bool _cd = false;
  bool get cd => _cd;
  set cd(bool value) {
    if (_cd == value) return;
    _cd = value;
    notifyListeners();
  }

  // 操作令牌：每次新的 _start() 调用自增，异步回调持有启动时的令牌，
  // 若令牌与当前值不符说明操作已被取消/覆盖，直接放弃。
  int _startGeneration = 0;

  String _selected = t.proxies.unSelect;
  int _nodeDelay = 0;

  bool isGlobalMode = false;

  StreamSubscription<List<SingboxOutboundGroup>>? _groupsSubscription;
  Map<String, dynamic>? _config;
  SingboxState(this._singboxService, s) {
    _store = s;
  }

  Future<void> logToFile(dynamic message, [bool? dd]) async {
    debugPrint(message);
    if (dd == null) return;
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
      debugPrint('Unable to get directory for logging.');
      return;
    }

    // Create directory if it doesn't exist
    if (!await directory.exists()) {
      await directory.create(recursive: true);
    }
    final file = File('${directory.path}/log.txt');
    await file.writeAsString('$message\n', mode: FileMode.append);
  }

  void _updateStatus(SingboxStatus s) {
    debugPrint(s.toString());
    status = s;

    // 状态回到停止时自动清除冷却，避免按钮卡在 loading
    if (s == const SingboxStatus.stopped()) {
      _cd = false;
    }

    // 更新后要通知
    notifyListeners();
  }

  void _updateGroups(List<SingboxOutboundGroup> g) {
    // debugPrint('_updateGroups() r groups: $g');
    if (g.isNotEmpty) {
      groups = g;
      _selected = g.first.selected ?? t.proxies.unSelect;
      _nodeDelay = fakeDelay(
        g.first.items.where((e) => e.tag == _selected).first.urlTestDelay,
      );
      notifyListeners();
    }
  }

  // TODO: 初始化配置文件
  Future<void> initConfig([bool? force]) async {
    getConfig() async =>
        await UserService().getSubConfig(_store.sub?.subscribeUrl ?? '');

    if (force != null) {
      _config = await getConfig();
      return;
    }
    try {
      // 获取本地存储的时间
      final prefs = await SharedPreferences.getInstance();
      final savedTime = prefs.getString('config_expiry_time');

      // 如果存在保存的时间,检查是否过期
      if (savedTime != null) {
        final expiryTime = DateTime.parse(savedTime);
        if (DateTime.now().isAfter(expiryTime)) {
          debugPrint('配置文件已过期,需要重新获取');
          _config = await getConfig();

          // 保存新的过期时间(当前时间+24小时)
          final newExpiryTime = DateTime.now().add(const Duration(hours: 24));
          await prefs.setString(
            'config_expiry_time',
            newExpiryTime.toIso8601String(),
          );
        } else {
          // 未过期,使用缓存的配置
          _config = jsonDecode(prefs.getString('cached_config') ?? '{}');
        }
      } else {
        // 首次运行,获取配置并保存
        _config = await getConfig();

        // 保存配置和过期时间
        final expiryTime = DateTime.now().add(const Duration(hours: 24));
        await prefs.setString(
          'config_expiry_time',
          expiryTime.toIso8601String(),
        );
        await prefs.setString('cached_config', jsonEncode(_config));
      }
    } catch (e) {
      debugPrint('Error fetching configuration: $e');
    }
  }

  Future<void> initService() async {
    await _singboxService.init();
    // await initConfig();
    _singboxService.watchStatus().listen(_updateStatus);
    if (Platform.isAndroid) {
      // _singboxService.watchLogs('').listen((msg) {
      // debugPrint('[core]: $msg');
      // });
    }
    debugPrint('sb init!');
  }

  Future<void> toggleService() async {
    await logToFile('clicked， status：$status');

    if (status == const SingboxStatus.started()) {
      // 令牌自增，使正在运行的 _start 异步链失效
      _startGeneration++;
      await _stop();
    } else if (status == const SingboxStatus.stopping()) {
      return;
    } else if (status == const SingboxStatus.starting()) {
      // 令牌自增取消当前启动流程，再停止服务
      _startGeneration++;
      await _stop();
    } else {
      await _start();
    }
  }

  // 启动
  Future<void> _start() async {
    // 桌面平台：启动前检测端口是否被占用
    if (Platform.isWindows || Platform.isMacOS || Platform.isLinux) {
      final port = AppSettings.listenPort.value;
      if (await isPortInUse(port)) {
        _updateStatus(const SingboxStatus.stopped());
        _showErrorDialog(
          t.proxies.launchFailed,
          t.proxies.portInUse(port: port),
          () {},
        );
        return;
      }
    }

    // 每次启动自增令牌，之前未完成的启动链会因令牌不符而放弃
    final myGeneration = ++_startGeneration;

    _updateStatus(const SingboxStatus.starting());
    await logToFile('Starting');

    final setupResult = await _singboxService.setup(true).run();
    // _groupsSubscription?.resume();
    setupResult.fold(
      (error) {
        if (myGeneration != _startGeneration) return;
        _handleError('Error starting', error);
        // 重置状态为停止
        _updateStatus(const SingboxStatus.stopped());
      },
      (_) {
        if (myGeneration != _startGeneration) {
          _updateStatus(const SingboxStatus.stopped());
          return;
        }
        _fetchConfigAndStart(myGeneration);
      },
    );
  }

  // 重启（有BUG，暂时无用）
  Future<void> restart() async {
    _updateStatus(const SingboxStatus.starting());

    await logToFile('Restarting');
    await logToFile('Fetching configuration');
    // _groupsSubscription = _singboxService.watchGroups().listen(_updateGroups);
    final config = await UserService().getSubConfig(
      _store.sub?.subscribeUrl ?? '',
    );
    String modifiedConfig = _patchConfigForPlatform(config);

    final restartResult = await _singboxService
        .restart(modifiedConfig, 'Phantom', false)
        .run();

    cd = false;
    notifyListeners();

    restartResult.fold(
      (error) {
        _handleError('Error restarting', error);
        // 重置状态为停止
        _updateStatus(const SingboxStatus.stopped());
      },
      (s) {
        _handleSuccess('Restarted successfully: $s');
        _updateStatus(const SingboxStatus.started());
      },
    );
  }

  // todo: btn clicked loading
  Future<void> _fetchConfigAndStart(int generation) async {
    if (generation != _startGeneration) {
      _updateStatus(const SingboxStatus.stopped());
      return;
    }
    try {
      await logToFile('Fetching configuration');
      final Map<String, dynamic> data;
      String? rawToPersist; // 仅在线获取的密文，连接成功后写入离线缓存
      if (_store.isOfflineMode) {
        data = _loadOfflineConfig();
      } else {
        final r = await UserService().getSubConfigWithRaw(
          _store.sub?.subscribeUrl ?? '',
        );
        data = r.config;
        rawToPersist = r.raw;
      }
      await logToFile('Fetched, prepare to start');
      if (generation != _startGeneration) {
        _updateStatus(const SingboxStatus.stopped());
        return;
      }
      await _startService(data, generation, rawToPersist: rawToPersist);
    } catch (err) {
      if (generation != _startGeneration) return;
      _handleError(t.proxies.fetchConfigFailed, err.toString());
      final msg = _store.isOfflineMode
          ? err.toString()
          : t.proxies.fetchConfigFailed;
      _showErrorDialog(t.proxies.launchFailed, msg, () {
        _updateStatus(const SingboxStatus.stopped());
      });
    }
  }

  // 离线模式：读取本地缓存的未解密订阅，并在内存中解密
  Map<String, dynamic> _loadOfflineConfig() {
    final raw = OfflineSubStorage.read(AppSettings.token.value);
    if (raw == null) throw t.proxies.offlineConfigEmpty;
    final config = UserService.decryptSubConfig(raw);
    if (config == null) {
      OfflineSubStorage.clear();
      throw t.proxies.offlineConfigBroken;
    }
    return config;
  }

  Future<void> _startService(
    Map<String, dynamic> config,
    int generation, {
    String? rawToPersist,
  }) async {
    if (generation != _startGeneration) {
      _updateStatus(const SingboxStatus.stopped());
      return;
    }

    await logToFile('Starting service');

    // 修改配置文件以适配不同平台
    String modifiedConfig = _patchConfigForPlatform(config);

    final startResult = await _singboxService
        .start(modifiedConfig, 'Phantom', false)
        .run();
    cd = false;
    notifyListeners();

    if (generation != _startGeneration) {
      _updateStatus(const SingboxStatus.stopped());
      return;
    }

    startResult.fold(
      (error) {
        // 检查是否是权限相关错误
        if (error.contains('permission') ||
            error.contains('denied') ||
            error.contains('proc')) {
          _showErrorDialog(
            t.proxies.noPermit,
            '${t.proxies.noPermitMsg}: $error',
            () {
              _updateStatus(const SingboxStatus.stopped());
            },
          );
        } else {
          _showErrorDialog(
            t.proxies.launchFailed,
            '${t.proxies.connectFailed}: $error',
            () {
              _updateStatus(const SingboxStatus.stopped());
            },
          );
        }
        _handleError('Error starting', error);
        // 重置状态为停止
        _updateStatus(const SingboxStatus.stopped());
      },
      (s) {
        _handleSuccess('Started successfully: $s');
        if (!_store.isOfflineMode && rawToPersist != null) {
          OfflineSubStorage.save(
            rawConfig: rawToPersist,
            token: AppSettings.token.value,
          );
        }
        _groupsSubscription = _singboxService.watchGroups().listen(
          _updateGroups,
        );
      },
    );
  }

  /// 根据平台修改配置文件
  String _patchConfigForPlatform(Map<String, dynamic> originalConfig) {
    try {
      // 解析 JSON 配置
      Map<String, dynamic> config = originalConfig;

      if (AppSettings.isGlobalMode.value) {
        config['experimental']['clash_api']['default_mode'] = '全局代理';

        // 老配置
        // config['route'].remove('rule_set');
        // config['route']['rules'] = (config['route']['rules'] as List)
        //     .where((rule) =>
        //         rule['rule_set'] != 'geoip-cn' &&
        //         rule['rule_set'] != 'geosite-cn')
        //     .toList();
      }

      // 根据平台设置不同的 inbounds
      if (Platform.isAndroid || Platform.isIOS) {
        // 移动平台覆写规则
      } else {
        // 桌面平台覆写规则
        final isTun = AppSettings.proxyMode.value == "tun";

        if (!isTun) {
          // 遍历所有规则
          for (var rule in config["route"]["rules"]) {
            if (rule["inbound"] is List) {
              // 移除 "tun-in"
              (rule["inbound"] as List).remove("tun-in");
            }
          }
        }

        if (isTun) {
          config['inbounds'] = [
            {
              "type": "tun",
              "tag": "tun-in",
              "stack": "mixed",
              "mtu": 9000,
              "interface_name": Platform.isMacOS ? "" : "Phantom",
              "address": ["172.19.0.0/30", "fdfe:dcba:9876::0/126"],
              "auto_route": true,
              "strict_route": true,
              "platform": {
                "http_proxy": {
                  "enabled": true,
                  "server": "0.0.0.0",
                  "server_port": AppSettings.listenPort.value,
                },
              },
            },
          ];
        } else {
          config['inbounds'] = [
            {
              "type": "mixed",
              "tag": "mixed-in",
              "listen": "0.0.0.0",
              "listen_port": AppSettings.listenPort.value,
              "set_system_proxy": true,
            },
          ];
        }
      }

      // 如果关闭安全DNS，则使用本地DNS
      if (!AppSettings.safeDns.value) {
        config['dns']["servers"] = [
          {"tag": "google_dns", "type": "udp", "server": "223.5.5.5"},
          {"tag": "ali_dns", "type": "udp", "server": "223.6.6.6"},
        ];
      }

      // 将修改后的配置转换回 JSON 字符串
      String modifiedConfig = jsonEncode(config);

      return modifiedConfig;
    } catch (e) {
      // 如果解析或修改失败，记录错误并返回原始配置
      logToFile('Failed to patch configuration: $e');
      logToFile('Using original configuration');
      return originalConfig.toString();
    }
  }

  // 停止
  Future<void> _stop() async {
    await logToFile('Stopping service');
    _groupsSubscription?.cancel();
    final stopResult = await _singboxService.stop().run();
    stopResult.fold((error) => _handleError('Error stopping', error), (_) {
      _handleSuccess('Stopped successfully');
      _updateStatus(const SingboxStatus.stopped());
    });
  }

  Future<void> stop() async => _stop();

  void _handleError(String message, String error) {
    logToFile('$message: $error');
  }

  void _handleSuccess(String message) {
    logToFile(message);
  }

  void _showErrorDialog(String title, String message, [Function? callback]) {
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
                onPressed: () {
                  Navigator.of(context).pop();
                  if (callback != null) {
                    callback();
                  }
                },
                child: Text(t.general.confirm),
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

  Future<void> _selectOutbound(String groupTag, String outboundTag) async {
    final result = await _singboxService
        .selectOutbound(groupTag, outboundTag)
        .run();
    result.fold((error) => debugPrint('Error selecting outbound: $error'), (_) {
      debugPrint('Outbound selected successfully');
    });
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
        return Card(
          elevation: 0,
          margin: const EdgeInsets.all(8),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Text('${t.proxies.flowStatsLoading}...'),
          ),
        );
      },
    );
  }

  // 节点选择卡片
  Widget buildGroupsList(BuildContext context) {
    final theme = Theme.of(context);
    final TextTheme textTheme = theme.textTheme;
    final ColorScheme colorScheme = theme.colorScheme;
    var isStarted = status == const SingboxStatus.started();

    return Card(
      elevation: 0.0,
      color: theme.colorScheme.onPrimary,
      child: InkWell(
        onTap: () {
          if (!isStarted) return;
          if (groups.isEmpty) return;
          _store.toggleBottomNav();
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => NodesPage(
                onSelect: (groupTag, nodeTag) {
                  _selectOutbound(groupTag, nodeTag);
                },
              ),
            ),
          ).then((_) => _store.toggleBottomNav());
        },
        borderRadius: BorderRadius.circular(8),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                t.nodes.pageTitle,
                style: TextStyle(
                  fontSize: theme.textTheme.titleMedium?.fontSize,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 10.0),
              Expanded(
                child: FittedBox(
                  child: Text(
                    isStarted ? removeFlagEmojis(_selected) : t.nodes.unLaunch,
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
                isStarted
                    ? '${t.nodes.curDelay}:$_nodeDelay ms'
                    : t.nodes.plsLaunch,
                style: TextStyle(
                  fontSize: textTheme.bodySmall?.fontSize,
                  color: colorScheme.secondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget selectNodeCard(BuildContext context) {
    final theme = Theme.of(context);
    var isStarted = status == const SingboxStatus.started();
    const borderRadius = 16.0;
    return Card(
      shadowColor: theme.colorScheme.shadow.withOpacity(0.08),
      elevation: 4,
      color: theme.colorScheme.onPrimary.withOpacity(0.8),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(borderRadius),
        side: BorderSide(
          color: theme.colorScheme.outline.withOpacity(0.2),
          width: 0.5,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(borderRadius),
        onTap: () {
          if (!isStarted) return;
          if (groups.isEmpty) return;
          _store.toggleBottomNav();
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => NodesPage(
                onSelect: (groupTag, nodeTag) {
                  _selectOutbound(groupTag, nodeTag);
                },
              ),
            ),
          ).then((_) => _store.toggleBottomNav());
        },
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              if (_selected != "智能首选")
                CountryFlagIcon(nodeTag: _selected, height: 24, width: 24)
              else
                CircleAvatar(
                  key: ValueKey(_selected),
                  backgroundColor: theme.colorScheme.primaryContainer,
                  radius: 14,
                  child: Icon(
                    Icons.webhook,
                    size: 16,
                    color: theme.colorScheme.onPrimaryContainer,
                  ),
                ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  removeFlagEmojis(_selected),
                  style: TextStyle(
                    fontSize: theme.textTheme.titleMedium?.fontSize,
                    fontWeight: FontWeight.w500,
                  ),
                  maxLines: 1,
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: getDelayColor(_nodeDelay).withOpacity(0.1),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: getDelayColor(_nodeDelay).withOpacity(0.3),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      (_nodeDelay > 2000 || _nodeDelay == 0)
                          ? Icons.signal_wifi_off
                          : fakeDelay(_nodeDelay) > 120
                          ? Icons.network_wifi_3_bar
                          : Icons.signal_wifi_4_bar,
                      size: 14,
                      color: getDelayColor(_nodeDelay),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      // '${_nodeDelay} | ${_getDelayText(_nodeDelay)}',
                      getDelayText(_nodeDelay),
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: getDelayColor(_nodeDelay),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              CircleAvatar(
                backgroundColor: theme.colorScheme.secondary.withOpacity(0.1),
                radius: 14,
                child: Icon(
                  Icons.keyboard_arrow_right,
                  size: 16,
                  color: theme.colorScheme.onSecondaryContainer,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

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
              CountryFlagIcon(nodeTag: e.tag, height: 14, width: 16),
              const SizedBox(width: 4.0),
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
              widget.groups.firstWhere((group) => group.items.contains(e)).tag,
              value.toString(),
            );
          },
        );
      },
    );
  }
}
