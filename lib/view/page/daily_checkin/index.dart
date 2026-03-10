import 'package:flutter/material.dart';
import 'package:phantom/gen/translations.g.dart';
import 'package:phantom/services/apis/user.dart';
import 'package:phantom/store/index.dart';
import 'package:phantom/types/user.dart';
import 'package:provider/provider.dart';

class DailyCheckinPage extends StatefulWidget {
  const DailyCheckinPage({super.key});

  @override
  State<DailyCheckinPage> createState() => _DailyCheckinPageState();
}

class _DailyCheckinPageState extends State<DailyCheckinPage> {
  final UserService _userService = UserService();
  bool _isLoading = false;
  bool _isChecking = false;
  CheckStatus? _checkStatus;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _loadCheckStatus();
  }

  Future<void> _loadCheckStatus() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final response = await _userService.checkInStatus();
      setState(() {
        _checkStatus = response.data;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _errorMessage = e.toString();
        _isLoading = false;
      });
    }
  }

  Future<void> _performCheckIn() async {
    if (_checkStatus?.canCheckin != true) return;
    final store = Provider.of<GlobalStore>(context, listen: false);
    try {
      setState(() {
        _isChecking = true;
      });
      final response = await _userService.checkIn();
      // 显示签到成功消息
      store.showAlert(context, response.data.message, useRootNavigator: false);

      // 重新加载签到状态
      await _loadCheckStatus();
    } catch (e) {
      store.showAlert(context, '${t.checkIn.checkInFailed}: ${e.toString()}', useRootNavigator: false);
    } finally {
      setState(() {
        _isChecking = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: Text(t.menu.dailyCheckIn),
        backgroundColor: colorScheme.surface,
        elevation: 0,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _errorMessage != null
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.error_outline,
                        size: 64,
                        color: colorScheme.error,
                      ),
                      const SizedBox(height: 16),
                      Text(
                        _errorMessage ?? t.general.serverErr,
                        style: theme.textTheme.bodyLarge?.copyWith(
                          color: colorScheme.error,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 24),
                      FilledButton(
                        onPressed: _loadCheckStatus,
                        child: Text(t.general.retry),
                      ),
                    ],
                  ),
                )
              : RefreshIndicator(
                  onRefresh: _loadCheckStatus,
                  child: SingleChildScrollView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    child: SizedBox(
                      height: MediaQuery.of(context).size.height -
                          AppBar().preferredSize.height -
                          MediaQuery.of(context).padding.top,
                      child: Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24.0),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                _checkStatus?.canCheckin == true
                                    ? Icons.emoji_events_outlined
                                    : Icons.check_circle_outline,
                                size: 120,
                                color: _checkStatus?.canCheckin == true
                                    ? colorScheme.primary
                                    : Colors.green,
                              ),
                              const SizedBox(height: 32),
                              Text(
                                _checkStatus?.canCheckin == true
                                    ? t.checkIn.noCheckIn
                                    : t.checkIn.alreadyCheckedIn,
                                style: theme.textTheme.headlineMedium?.copyWith(
                                  fontWeight: FontWeight.bold,
                                  color: colorScheme.onSurface,
                                ),
                              ),
                              const SizedBox(height: 14),
                              Text(
                                _checkStatus?.canCheckin == true
                                    ? t.checkIn.checkInDesc
                                    : '${t.checkIn.consecutiveDays} ${_checkStatus!.checkinDays} ${t.my.days}',
                                style: theme.textTheme.bodyLarge?.copyWith(
                                  color: colorScheme.onSurfaceVariant,
                                ),
                                textAlign: TextAlign.center,
                              ),
                              const SizedBox(height: 48),
                              if (_checkStatus?.canCheckin == true)
                                FilledButton.icon(
                                  onPressed:
                                      !_isChecking ? _performCheckIn : null,
                                  icon: _isChecking
                                      ? const SizedBox(
                                          width: 16,
                                          height: 16,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                          ),
                                        )
                                      : const Icon(Icons.check_circle),
                                  label: Text(t.checkIn.checkIn),
                                  style: FilledButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 32,
                                      vertical: 16,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
    );
  }
}
