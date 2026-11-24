import 'package:phantom/view/shared/presentation/errors.dart';
import 'package:phantom/view/shared/dialogs/error_dialog.dart';
import 'package:material_ui/material_ui.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:phantom/gen/translations.g.dart';
import 'package:phantom/state/checkin.dart';
import 'package:phantom/models/user.dart';

class DailyCheckinPage extends ConsumerStatefulWidget {
  const DailyCheckinPage({super.key});

  @override
  ConsumerState<DailyCheckinPage> createState() => _DailyCheckinPageState();
}

class _DailyCheckinPageState extends ConsumerState<DailyCheckinPage> {
  CheckinController get _controller => ref.read(checkinControllerProvider);
  bool get _isLoading =>
      _controller.state.loading ||
      (_controller.state.data == null && _controller.state.error == null);
  bool get _isChecking => _controller.state.busy;
  CheckStatus? get _checkStatus => _controller.state.data;
  String? get _errorMessage => _controller.state.error == null
      ? null
      : describeError(_controller.state.error);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _loadCheckStatus();
      }
    });
  }

  Future<void> _loadCheckStatus() async {
    try {
      await _controller.refresh();
    } catch (_) {
      /* Rendered from state. */
    }
  }

  Future<void> _performCheckIn() async {
    try {
      final result = await _controller.checkIn();
      if (mounted) {
        showErrorDialog(
          context,
          message: result.message,
          title: t.general.tips,
        );
      }
    } catch (error) {
      if (mounted) showErrorDialog(context, error: error);
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(checkinControllerProvider);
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
                  Icon(Icons.error_outline, size: 64, color: colorScheme.error),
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
                  height:
                      MediaQuery.of(context).size.height -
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
                              onPressed: !_isChecking ? _performCheckIn : null,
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
