import 'package:flutter/material.dart';
import 'package:phantom/singbox/model/singbox_outbound.dart';
import 'package:phantom/singbox/model/singbox_proxy_type.dart';
import 'package:phantom/singbox/model/singbox_stats.dart';
import 'package:phantom/singbox/model/singbox_status.dart';
import 'package:phantom/singbox/service/singbox_service.dart';
import 'package:phantom/singbox/service/singbox_service_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:phantom/view/widget/appbar.dart';
import 'package:shared_preferences/shared_preferences.dart';

class Phantom extends ConsumerStatefulWidget {
  const Phantom({
    super.key,
    required this.title,
  });
  final String title;

  @override
  ConsumerState<Phantom> createState() => _PhantomProxyState();
}

class _PhantomProxyState extends ConsumerState<Phantom> {
  late final SingboxService _singboxService;
  SingboxStatus _status = const SingboxStatus.stopped();
  final TextEditingController _apiHostController = TextEditingController();
  final TextEditingController _tokenController = TextEditingController();
  bool _isPhantomFlag = false;

  @override
  void initState() {
    super.initState();
    _singboxService = ref.read(singboxServiceProvider);
    _initService();
    _loadSavedValues();
  }

  Future<void> _initService() async {
    // await _singboxService.init();
    _singboxService.watchStatus().listen(_updateStatus);
  }

  Future<void> _loadSavedValues() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _apiHostController.text =
          prefs.getString('apiHost') ?? 'https://edu.nitbook.me';
      _tokenController.text =
          prefs.getString('token') ?? '6734f3d5b5a1aa401107c4a73e453286';
      _isPhantomFlag = prefs.getBool('isPhantomFlag') ?? false;
    });
  }

  Future<void> _saveValues() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('apiHost', _apiHostController.text);
    await prefs.setString('token', _tokenController.text);
    await prefs.setBool('isPhantomFlag', _isPhantomFlag);
  }

  void _updateStatus(SingboxStatus status) {
    setState(() => _status = status);
  }

  Future<void> _toggleService() async {
    if (_status == const SingboxStatus.stopped()) {
      await _saveValues();
      await _start();
    } else if (_status == const SingboxStatus.started()) {
      await _stop();
    }
  }

  Future<void> _start() async {
    debugPrint('Starting');
    final setupResult = await _singboxService.setup(true).run();

    setupResult.fold(
      (error) => _handleError('Error starting', error),
      (_) => _fetchConfigAndStart(),
    );
  }

  Future<void> _fetchConfigAndStart() async {
    debugPrint('Fetching configuration');
    final response = await _fetchConfiguration();

    if (response.statusCode == 200) {
      await _startService(response.body);
    } else {
      _handleError(
          'Failed to fetch configuration', response.statusCode.toString());
    }
  }

  Future<void> _startService(String config) async {
    debugPrint('Starting service');
    final startResult =
        await _singboxService.start(config, 'Phantom', false).run();
    startResult.fold(
      (error) => _handleError('Error starting', error),
      (_) => _handleSuccess('Started successfully'),
    );
  }

  Future<void> _stop() async {
    final stopResult = await _singboxService.stop().run();
    stopResult.fold(
      (error) => _handleError('Error stopping', error),
      (_) => _handleSuccess('Stopped successfully'),
    );
  }

  void _handleError(String message, String error) {
    debugPrint('$message: $error');
  }

  void _handleSuccess(String message) {
    debugPrint(message);
  }

  Future<http.Response> _fetchConfiguration() {
    var u = Uri.parse(
      '${_apiHostController.text}/api/v1/client/subscribe?token=${_tokenController.text}&flag=${_isPhantomFlag ? 'phantom' : 'sing-box'}',
    );
    debugPrint(u.toString());
    return http.get(u);
  }

  Future<void> _selectOutbound(String groupTag, String outboundTag) async {
    final result =
        await _singboxService.selectOutbound(groupTag, outboundTag).run();
    result.fold(
      (error) => debugPrint('Error selecting outbound: $error'),
      (_) {
        debugPrint('Outbound selected successfully');
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: MyAppBar(
        title: widget.title,
      ),
      body: Stack(
        children: <Widget>[
          Column(
            children: <Widget>[
              if (_status == const SingboxStatus.stopped()) ...[
                Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Column(
                    children: [
                      TextField(
                        controller: _apiHostController,
                        decoration:
                            const InputDecoration(labelText: 'API Host'),
                      ),
                      TextField(
                        controller: _tokenController,
                        decoration: const InputDecoration(labelText: 'Token'),
                      ),
                      Row(
                        children: [
                          Checkbox(
                            value: _isPhantomFlag,
                            onChanged: (value) {
                              setState(() {
                                _isPhantomFlag = value ?? true;
                              });
                            },
                          ),
                          const Text('Use Phantom flag'),
                        ],
                      ),
                      const SizedBox(height: 20),
                    ],
                  ),
                ),
              ],
              if (_status == const SingboxStatus.started()) ...[
                _buildStatsInfo(),
                _buildActiveGroupsInfo(),
                Expanded(child: _buildGroupsList()),
              ],
            ],
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 16,
            child: _buildToggleButton(),
          ),
        ],
      ),
    );
  }

  Widget _buildToggleButton() {
    final isLoading = _status == const SingboxStatus.starting() ||
        _status == const SingboxStatus.stopping();
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16.0),
      child: SizedBox(
        width: double.infinity,
        child: ElevatedButton(
          onPressed: isLoading ? null : _toggleService,
          child: isLoading
              ? const SizedBox(
                  width: 24,
                  height: 24,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                  ),
                )
              : Text(
                  _status == const SingboxStatus.started() ? 'Stop' : 'Start'),
        ),
      ),
    );
  }

  Widget _buildActiveGroupsInfo() {
    return StreamBuilder<List<SingboxOutboundGroup>>(
      stream: _singboxService.watchActiveGroups(),
      builder: (context, snapshot) {
        if (snapshot.hasData) {
          final activeGroups = snapshot.data!;
          return Column(
            children: [
              Text(
                  'Selected group: ${activeGroups.isNotEmpty ? activeGroups.first.tag : "None"}'),
              Text(
                  'Selected outbound: ${activeGroups.isNotEmpty ? activeGroups.first.selected : "None"}'),
            ],
          );
        }
        return const Text('Loading active groups...');
      },
    );
  }

  Widget _buildGroupsList() {
    return StreamBuilder<List<SingboxOutboundGroup>>(
      stream: _singboxService.watchGroups(),
      builder: (context, snapshot) {
        if (snapshot.hasData) {
          final groups = snapshot.data!
              .where((group) => group.type != ProxyType.urltest)
              .toList();
          return ListView.builder(
            itemCount: groups.length,
            itemBuilder: (context, groupIndex) =>
                _buildGroupTile(groups[groupIndex]),
          );
        }
        return const Text('Loading...');
      },
    );
  }

  Widget _buildGroupTile(SingboxOutboundGroup group) {
    return ExpansionTile(
      title: Text(group.tag),
      children: group.items
          .map((outbound) => _buildOutboundTile(group, outbound))
          .toList(),
    );
  }

  Widget _buildOutboundTile(
      SingboxOutboundGroup group, SingboxOutboundGroupItem outbound) {
    return ListTile(
      title: Text(outbound.tag),
      onTap: () => _selectOutbound(group.tag, outbound.tag),
      selected: group.selected == outbound.tag,
    );
  }

  Widget _buildStatsInfo() {
    return StreamBuilder<SingboxStats>(
      stream: _singboxService.watchStats(),
      builder: (context, snapshot) {
        if (snapshot.hasData) {
          final stats = snapshot.data!;
          return _buildStatsCard(stats);
        }
        return const Card(
          elevation: 4,
          margin: EdgeInsets.all(8),
          child: Padding(
            padding: EdgeInsets.all(16),
            child: Text('Loading stats...'),
          ),
        );
      },
    );
  }

  Widget _buildStatsCard(SingboxStats stats) {
    return Card(
      elevation: 4,
      margin: const EdgeInsets.all(8),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: [
            _buildStatColumn(
                Icons.upload, Colors.blue, 'Uplink', stats.formattedUplink),
            _buildStatColumn(Icons.download, Colors.green, 'Downlink',
                stats.formattedDownlink),
            _buildStatColumn(Icons.arrow_upward, Colors.orange, 'Total Up',
                stats.formattedUplinkTotal),
            _buildStatColumn(Icons.arrow_downward, Colors.purple, 'Total Down',
                stats.formattedDownlinkTotal),
          ],
        ),
      ),
    );
  }

  Widget _buildStatColumn(
      IconData icon, Color color, String label, String value) {
    return Column(
      children: [
        Icon(icon, color: color),
        const SizedBox(height: 8),
        Text(label, style: Theme.of(context).textTheme.bodySmall),
        Text(value.toString(), style: Theme.of(context).textTheme.titleMedium),
      ],
    );
  }
}
