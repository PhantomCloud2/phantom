import 'dart:async';
import 'dart:collection';

import 'package:flutter/services.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:phantom/gen/translations.g.dart';
import 'package:phantom/services/per_app_proxy_service.dart';
import 'package:phantom/services/singbox/model/singbox_status.dart';
import 'package:phantom/state/providers.dart';
import 'package:phantom/view/nano/pages/my/settings/nano_settings_art.dart';
import 'package:phantom/view/nano/pages/my/settings/nano_settings_tiles.dart';
import 'package:phantom/view/nano/theme/nano_theme.dart';
import 'package:phantom/view/nano/widgets/nano_snackbar.dart';
import 'package:phantom/view/nano/widgets/nano_status_dialog.dart';

enum _OverflowMenuAction {
  sortReverse,
  toggleSystemApps,
  toggleOfflineApps,
  toggleDisabledApps,
  selectAll,
  deselectAll,
  importClipboard,
  exportClipboard,
  refreshApps,
}

/// Nano Android 分应用代理设置页（支持黑白名单、托管模式与零依赖 DEX 中国应用扫描）
class NanoPerAppProxyPage extends ConsumerStatefulWidget {
  const NanoPerAppProxyPage({super.key});

  @override
  ConsumerState<NanoPerAppProxyPage> createState() =>
      _NanoPerAppProxyPageState();
}

class _NanoPerAppProxyPageState extends ConsumerState<NanoPerAppProxyPage>
    with WidgetsBindingObserver {
  static const int _maxIconCacheSize = 120;
  static const double _appRowExtent = 66.0;

  final TextEditingController _searchController = TextEditingController();
  final LinkedHashMap<String, Uint8List?> _iconCache =
      LinkedHashMap<String, Uint8List?>();
  final Map<String, Future<Uint8List?>> _inFlightIcons = {};

  PerAppProxyConfig _config = const PerAppProxyConfig();
  PerAppProxyConfig _appliedSnapshot = const PerAppProxyConfig();
  List<InstalledAppInfo> _allApps = const [];
  List<InstalledAppInfo> _visibleApps = const [];
  Map<String, InstalledAppInfo> _appByPackage = const {};
  Set<String> _pinnedPackages = const {};

  bool _isConfigLoading = true;
  bool _isAppsLoading = false;
  bool _hasLoadedApps = false;
  bool _autoRequestedAppsPermission = false;
  bool _isRequestingPermission = false;
  String? _appsLoadError;
  bool _isReloading = false;
  bool _exitReloadTriggered = false;
  bool _isOverflowMenuOpen = false;
  Future<void> _saveQueue = Future<void>.value();
  Timer? _searchDebounce;
  PerAppScanProgress? _scanProgress;
  String _searchQuery = '';
  PerAppSortMode _sortMode = PerAppSortMode.name;
  bool _sortReverse = false;
  bool _hideSystemApps = false;
  bool _hideOfflineApps = true;
  bool _hideDisabledApps = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadInitialData();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _searchDebounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed &&
        _config.enabled &&
        _hasLoadedApps &&
        _allApps.isEmpty &&
        !_isAppsLoading &&
        !_isRequestingPermission) {
      unawaited(_ensureAppsLoaded(forceRefresh: true));
    }
  }

  bool get _hasPendingChanges =>
      _config.hasEffectiveDifference(_appliedSnapshot);

  Future<void> _loadInitialData() async {
    final service = ref.read(perAppProxyServiceProvider);
    try {
      final config = await service.getConfig();
      if (!mounted) return;
      setState(() {
        _config = config;
        _appliedSnapshot = config;
        _pinnedPackages = Set.of(config.effectivePackages);
        _isConfigLoading = false;
      });
      if (config.enabled) {
        unawaited(_ensureAppsLoaded());
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _isConfigLoading = false);
      showNanoSnackBar(context, e.toString(), isError: true);
    }
  }

  Future<void> _ensureAppsLoaded({bool forceRefresh = false}) async {
    if (_isAppsLoading) return;
    if (!forceRefresh && _hasLoadedApps && _allApps.isNotEmpty) return;
    final wasEmptyBefore = _hasLoadedApps && _allApps.isEmpty;
    final cachedEmpty =
        ref.read(perAppInstalledAppsProvider).asData?.value.isEmpty == true;
    final shouldInvalidate =
        forceRefresh || _appsLoadError != null || cachedEmpty;
    setState(() {
      _isAppsLoading = true;
      _appsLoadError = null;
    });
    try {
      if (shouldInvalidate) {
        ref.invalidate(perAppInstalledAppsProvider);
      }
      var apps = await ref.read(perAppInstalledAppsProvider.future);
      if (!mounted) return;
      var grantedAfterEmpty = false;
      if (apps.isEmpty && !_autoRequestedAppsPermission) {
        _autoRequestedAppsPermission = true;
        final service = ref.read(perAppProxyServiceProvider);
        final granted = await service
            .requestInstalledAppsPermission()
            .catchError((_) => false);
        if (!mounted) return;
        if (granted) {
          grantedAfterEmpty = true;
          ref.invalidate(perAppInstalledAppsProvider);
          apps = await ref.read(perAppInstalledAppsProvider.future);
          if (!mounted) return;
        }
      }
      setState(() {
        _allApps = apps;
        _appByPackage = {for (final app in apps) app.packageName: app};
        _isAppsLoading = false;
        _hasLoadedApps = true;
        _appsLoadError = null;
        _rebuildVisibleApps();
      });
      if (apps.isNotEmpty &&
          (wasEmptyBefore || grantedAfterEmpty) &&
          _config.enabled &&
          _config.managedMode &&
          _config.managedPackages.isEmpty) {
        unawaited(
          _runChinaScan(saveToManaged: true, showResultDialog: false),
        );
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isAppsLoading = false;
        _appsLoadError = e.toString();
      });
    }
  }

  Future<void> _requestPermissionAndReload() async {
    if (_isAppsLoading || _isRequestingPermission) return;
    _isRequestingPermission = true;
    final service = ref.read(perAppProxyServiceProvider);
    try {
      await service.requestInstalledAppsPermission();
    } catch (_) {
      // Proceed to reload anyway; ROMs using Blank Pass may not show a dialog.
    } finally {
      _isRequestingPermission = false;
    }
    if (!mounted) return;
    await _ensureAppsLoaded(forceRefresh: true);
  }

  Future<void> _openAppSettings() async {
    try {
      await ref.read(perAppProxyServiceProvider).openAppSettings();
    } catch (e) {
      if (mounted) {
        showNanoSnackBar(context, e.toString(), isError: true);
      }
    }
  }

  void _rebuildVisibleApps() {
    if (_config.managedMode) {
      final excluded = _config.managedPackages;
      _visibleApps = filterAndSortApps(
        _allApps.where((a) => excluded.contains(a.packageName)).toList(),
        hideSystemApps: false,
        hideOfflineApps: false,
        hideDisabledApps: false,
        query: '',
        sortMode: PerAppSortMode.name,
      );
      return;
    }
    _visibleApps = filterAndSortApps(
      _allApps,
      hideSystemApps: _hideSystemApps,
      hideOfflineApps: _hideOfflineApps,
      hideDisabledApps: _hideDisabledApps,
      query: _searchQuery,
      sortMode: _sortMode,
      sortReverse: _sortReverse,
      pinnedPackages: _pinnedPackages,
    );
  }

  Future<void> _persistConfig(
    PerAppProxyConfig next, {
    bool refreshPins = false,
    bool rebuildList = false,
  }) {
    final shouldRebuild =
        rebuildList || refreshPins || next.managedMode != _config.managedMode;
    setState(() {
      _config = next;
      if (refreshPins) {
        _pinnedPackages = Set.of(next.effectivePackages);
      }
      if (shouldRebuild) {
        _rebuildVisibleApps();
      }
    });
    final service = ref.read(perAppProxyServiceProvider);
    final queued = _saveQueue.then((_) => service.saveConfig(next));
    _saveQueue = queued.catchError((Object e) {
      if (mounted) {
        showNanoSnackBar(context, e.toString(), isError: true);
      }
    });
    return _saveQueue;
  }

  Future<void> _applyReloadNow() async {
    if (_isReloading || !_hasPendingChanges) return;
    final service = ref.read(perAppProxyServiceProvider);
    final connection = ref.read(singboxStateProvider);
    if (connection.status != const SingboxStatus.started()) return;

    setState(() => _isReloading = true);
    try {
      await _saveQueue;
      final reloaded = await connection.reloadPerAppProxyIfRunning(
        service.reloadVpn,
      );
      if (!mounted) return;
      setState(() {
        _appliedSnapshot = _config;
        _isReloading = false;
      });
      if (reloaded) {
        showNanoSnackBar(
          context,
          t.settings.connection.perAppProxy.appliedToast,
        );
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _isReloading = false);
      showNanoSnackBar(context, e.toString(), isError: true);
    }
  }

  void _triggerReloadOnExit() {
    if (_exitReloadTriggered || !_hasPendingChanges) return;
    final connection = ref.read(singboxStateProvider);
    if (connection.status != const SingboxStatus.started()) return;
    _exitReloadTriggered = true;
    final service = ref.read(perAppProxyServiceProvider);
    unawaited(
      _saveQueue.then(
        (_) => connection.reloadPerAppProxyIfRunning(service.reloadVpn),
      ),
    );
  }

  bool _hasCachedIcon(String packageName) => _iconCache.containsKey(packageName);

  Uint8List? _peekIcon(String packageName) {
    if (!_iconCache.containsKey(packageName)) return null;
    final cached = _iconCache.remove(packageName);
    _iconCache[packageName] = cached;
    return cached;
  }

  Future<Uint8List?> _loadIcon(String packageName) {
    if (_iconCache.containsKey(packageName)) {
      final cached = _iconCache.remove(packageName);
      _iconCache[packageName] = cached;
      return Future.value(cached);
    }
    return _inFlightIcons.putIfAbsent(packageName, () async {
      try {
        final bytes = await ref
            .read(perAppProxyServiceProvider)
            .getPackageIcon(packageName, size: 72);
        if (_iconCache.length >= _maxIconCacheSize) {
          _iconCache.remove(_iconCache.keys.first);
        }
        _iconCache[packageName] = bytes;
        return bytes;
      } catch (_) {
        return null;
      } finally {
        _inFlightIcons.remove(packageName);
      }
    });
  }

  Future<void> _runChinaScan({
    required bool saveToManaged,
    required bool showResultDialog,
  }) async {
    if (_scanProgress != null) return;
    if (!saveToManaged && _isAppsLoading) return;
    final service = ref.read(perAppProxyServiceProvider);
    final targetPackages = saveToManaged
        ? null
        : _visibleApps.map((e) => e.packageName).toList();
    if (targetPackages != null && targetPackages.isEmpty) {
      if (showResultDialog && mounted) {
        await _showEmptyScanDialog();
      }
      return;
    }

    setState(() {
      _scanProgress = PerAppScanProgress(
        current: 0,
        total: targetPackages?.length ?? _allApps.length,
      );
    });

    final subscription = service.watchScanProgress().listen((progress) {
      if (mounted) {
        setState(() => _scanProgress = progress);
      }
    });

    List<String> matched = const [];
    Object? scanError;
    try {
      matched = await service.scanChinaApps(
        packages: targetPackages,
        saveToManaged: saveToManaged,
      );
    } catch (e) {
      scanError = e;
    } finally {
      unawaited(subscription.cancel());
      if (mounted) {
        setState(() => _scanProgress = null);
      }
    }

    if (!mounted) return;
    if (scanError != null) {
      showNanoSnackBar(context, scanError.toString(), isError: true);
      return;
    }

    if (saveToManaged) {
      final next = _config.copyWith(
        managedMode: true,
        managedPackages: matched.toSet(),
      );
      setState(() {
        _config = next;
        _pinnedPackages = Set.of(next.effectivePackages);
        _rebuildVisibleApps();
      });
      final hasUnknownPackage =
          matched.any((pkg) => !_appByPackage.containsKey(pkg));
      if (!_hasLoadedApps || hasUnknownPackage) {
        unawaited(_ensureAppsLoaded(forceRefresh: _hasLoadedApps));
      }
      return;
    }

    if (!showResultDialog) return;
    if (matched.isEmpty) {
      await _showEmptyScanDialog();
    } else {
      await _showScanResultDialog(matched);
    }
  }

  Future<void> _showEmptyScanDialog() {
    final pp = t.settings.connection.perAppProxy;
    return NanoStatusAlertDialog.show(
      context: context,
      icon: Icons.manage_search_rounded,
      title: pp.scanResultTitle,
      message: pp.scanNoAppsFound,
      confirmText: t.general.confirm,
    );
  }

  Future<void> _showScanResultDialog(List<String> matchedPackages) async {
    final pp = t.settings.connection.perAppProxy;
    final palette = NanoDialogPalette.of(context);

    final action = await showDialog<bool>(
      context: context,
      useRootNavigator: false,
      barrierColor: const Color(0x52141028),
      builder: (dialogCtx) {
        return Dialog(
          backgroundColor: Colors.transparent,
          elevation: 0,
          insetPadding:
              const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 380),
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: palette.sheetBg,
                borderRadius: BorderRadius.circular(28),
                border: palette.isDark
                    ? Border.all(color: const Color(0x1FFFFFFF), width: 1)
                    : null,
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x4D322378),
                    blurRadius: 42,
                    offset: Offset(0, 18),
                  ),
                ],
              ),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 22, 20, 16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      pp.scanResultTitle,
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: palette.titleText,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      pp.scanFoundDesc(count: matchedPackages.length),
                      style: TextStyle(fontSize: 13.5, color: palette.subText),
                    ),
                    const SizedBox(height: 12),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxHeight: 280),
                      child: Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: palette.optionBg,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: palette.optionBorder),
                        ),
                        child: SingleChildScrollView(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              for (final pkg in matchedPackages)
                                Padding(
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 4),
                                  child: Text(
                                    '${_appByPackage[pkg]?.name ?? pkg} ($pkg)',
                                    style: TextStyle(
                                      fontSize: 13,
                                      color: palette.titleText,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        TextButton(
                          onPressed: () => Navigator.of(dialogCtx).pop(null),
                          child: Text(
                            t.general.cancel,
                            style: TextStyle(color: palette.subText),
                          ),
                        ),
                        const SizedBox(width: 4),
                        TextButton(
                          onPressed: () => Navigator.of(dialogCtx).pop(false),
                          child: Text(
                            pp.actionDeselect,
                            style: TextStyle(color: palette.error),
                          ),
                        ),
                        const SizedBox(width: 6),
                        DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: NanoColors.storeBtnGradientOf(context),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Material(
                            color: Colors.transparent,
                            borderRadius: BorderRadius.circular(12),
                            clipBehavior: Clip.antiAlias,
                            child: InkWell(
                              onTap: () => Navigator.of(dialogCtx).pop(true),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 9,
                                ),
                                child: Text(
                                  pp.actionSelect,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );

    if (action == null || !mounted) return;
    final updated = Set<String>.of(_config.selectedPackages);
    if (action) {
      updated.addAll(matchedPackages);
    } else {
      updated.removeAll(matchedPackages);
    }
    await _persistConfig(
      _config.copyWith(selectedPackages: updated),
      refreshPins: true,
    );
  }

  void _setSortMode(PerAppSortMode mode) {
    if (_sortMode == mode) return;
    setState(() {
      _sortMode = mode;
      _rebuildVisibleApps();
    });
  }

  Future<void> _handleOverflowAction(_OverflowMenuAction action) async {
    final pp = t.settings.connection.perAppProxy;
    switch (action) {
      case _OverflowMenuAction.sortReverse:
        setState(() {
          _sortReverse = !_sortReverse;
          _rebuildVisibleApps();
        });
      case _OverflowMenuAction.toggleSystemApps:
        setState(() {
          _hideSystemApps = !_hideSystemApps;
          _rebuildVisibleApps();
        });
      case _OverflowMenuAction.toggleOfflineApps:
        setState(() {
          _hideOfflineApps = !_hideOfflineApps;
          _rebuildVisibleApps();
        });
      case _OverflowMenuAction.toggleDisabledApps:
        setState(() {
          _hideDisabledApps = !_hideDisabledApps;
          _rebuildVisibleApps();
        });
      case _OverflowMenuAction.selectAll:
        final nextSet = Set<String>.of(_config.selectedPackages)
          ..addAll(_visibleApps.map((e) => e.packageName));
        await _persistConfig(
          _config.copyWith(selectedPackages: nextSet),
          refreshPins: true,
        );
      case _OverflowMenuAction.deselectAll:
        await _persistConfig(
          _config.copyWith(selectedPackages: const {}),
          refreshPins: true,
        );
      case _OverflowMenuAction.importClipboard:
        final data = await Clipboard.getData(Clipboard.kTextPlain);
        if (!mounted) return;
        final lines = (data?.text ?? '')
            .split(RegExp(r'\r?\n'))
            .map((e) => e.trim())
            .where((e) => e.isNotEmpty)
            .toSet();
        if (lines.isEmpty) {
          showNanoSnackBar(context, pp.clipboardEmpty, isError: true);
          return;
        }
        final valid = lines.where(_appByPackage.containsKey).toSet();
        await _persistConfig(
          _config.copyWith(selectedPackages: valid),
          refreshPins: true,
        );
        if (mounted) {
          showNanoSnackBar(context, pp.importedCount(count: valid.length));
        }
      case _OverflowMenuAction.exportClipboard:
        final exported = _config.selectedPackages.toList()..sort();
        await Clipboard.setData(ClipboardData(text: exported.join('\n')));
        if (mounted) {
          showNanoSnackBar(context, pp.exportedToast(count: exported.length));
        }
      case _OverflowMenuAction.refreshApps:
        await _ensureAppsLoaded(forceRefresh: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final vpnStarted = ref.watch(
      singboxStateProvider.select(
        (s) => s.status == const SingboxStatus.started(),
      ),
    );
    final pp = t.settings.connection.perAppProxy;
    final showManualControls = _config.enabled && !_config.managedMode;
    final safeBottom = MediaQuery.paddingOf(context).bottom;

    return PopScope(
      canPop: true,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) {
          _triggerReloadOnExit();
        }
      },
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: Stack(
          children: [
            NanoSettingsBackground(
              child: SafeArea(
                bottom: false,
                child: Align(
                  alignment: Alignment.topCenter,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 680),
                    child: CustomScrollView(
                      physics: const BouncingScrollPhysics(),
                      slivers: [
                        SliverToBoxAdapter(
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                _buildTopHeader(
                                  title: pp.title,
                                  showMenu: showManualControls,
                                  isDark: isDark,
                                ),
                                if (_hasPendingChanges && vpnStarted) ...[
                                  const SizedBox(height: 8),
                                  _buildPendingReloadBanner(isDark),
                                ],
                                const SizedBox(height: 12),
                                _buildMasterCard(),
                                if (_config.enabled && _config.managedMode) ...[
                                  const SizedBox(height: 10),
                                  _buildManagedBanner(isDark),
                                ],
                                if (showManualControls) ...[
                                  const SizedBox(height: 10),
                                  _buildManualControlCard(isDark),
                                ],
                                if (_config.enabled) const SizedBox(height: 10),
                              ],
                            ),
                          ),
                        ),
                        if (_config.enabled && _isAppsLoading)
                          SliverToBoxAdapter(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 48),
                              child: Column(
                                children: [
                                  const CircularProgressIndicator(
                                    strokeWidth: 2.5,
                                    color: NanoColors.storePrimary,
                                  ),
                                  const SizedBox(height: 12),
                                  Text(
                                    pp.loadingApps,
                                    style: TextStyle(
                                      fontSize: 13.5,
                                      color: isDark
                                          ? const Color(0xFF9D98BC)
                                          : const Color(0xFF8F8AB0),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          )
                        else if (_config.enabled && _appsLoadError != null)
                          SliverToBoxAdapter(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 20,
                              ),
                              child: NanoGlassCard(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 20,
                                  vertical: 28,
                                ),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.error_outline_rounded,
                                      size: 30,
                                      color: isDark
                                          ? const Color(0xFFF58B96)
                                          : const Color(0xFFEF4455),
                                    ),
                                    const SizedBox(height: 10),
                                    Text(
                                      pp.loadAppsFailed,
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w600,
                                        color: isDark
                                            ? const Color(0xFFF4F1FF)
                                            : const Color(0xFF241C4A),
                                      ),
                                    ),
                                    const SizedBox(height: 14),
                                    DecoratedBox(
                                      decoration: BoxDecoration(
                                        gradient: NanoColors.storeBtnGradientOf(
                                          context,
                                        ),
                                        borderRadius:
                                            BorderRadius.circular(999),
                                      ),
                                      child: Material(
                                        color: Colors.transparent,
                                        borderRadius:
                                            BorderRadius.circular(999),
                                        clipBehavior: Clip.antiAlias,
                                        child: InkWell(
                                          onTap: () => _ensureAppsLoaded(
                                            forceRefresh: true,
                                          ),
                                          child: Padding(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 18,
                                              vertical: 8,
                                            ),
                                            child: Text(
                                              t.general.retry,
                                              style: const TextStyle(
                                                color: Colors.white,
                                                fontSize: 13,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          )
                        else if (_config.enabled &&
                            _hasLoadedApps &&
                            _allApps.isEmpty)
                          SliverToBoxAdapter(
                            child: _buildNoInstalledAppsCard(isDark),
                          )
                        else if (_config.enabled &&
                            _hasLoadedApps &&
                            _visibleApps.isEmpty)
                          SliverToBoxAdapter(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 20,
                              ),
                              child: NanoGlassCard(
                                padding:
                                    const EdgeInsets.symmetric(vertical: 36),
                                child: Center(
                                  child: Text(
                                    pp.emptyApps,
                                    style: TextStyle(
                                      fontSize: 14,
                                      color: isDark
                                          ? const Color(0xFF9D98BC)
                                          : const Color(0xFF8F8AB0),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          )
                        else if (_config.enabled)
                          SliverPadding(
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            sliver: SliverFixedExtentList(
                              itemExtent: _appRowExtent,
                              delegate: SliverChildBuilderDelegate(
                                (context, index) => _buildAppRow(
                                  context,
                                  _visibleApps[index],
                                  index: index,
                                  total: _visibleApps.length,
                                  isDark: isDark,
                                ),
                                childCount: _visibleApps.length,
                              ),
                            ),
                          ),
                        SliverToBoxAdapter(
                          child: SizedBox(height: safeBottom + 24),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            if (_scanProgress != null)
              Positioned.fill(
                child: AbsorbPointer(
                  child: ColoredBox(
                    color: const Color(0x52141028),
                    child: Center(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 24),
                        child: _ScanProgressCard(progress: _scanProgress!),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildTopHeader({
    required String title,
    required bool showMenu,
    required bool isDark,
  }) {
    final titleColor =
        isDark ? const Color(0xFFF4F1FF) : const Color(0xFF241C4A);
    return SizedBox(
      height: 52,
      child: Stack(
        alignment: Alignment.center,
        children: [
          const Positioned(
            left: 0,
            child: NanoGlassBackButton(size: 40),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 54),
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: titleColor,
              ),
            ),
          ),
          if (showMenu)
            Positioned(
              right: 0,
              child: _buildOverflowMenuButton(isDark),
            ),
        ],
      ),
    );
  }

  Widget _buildOverflowMenuButton(bool isDark) {
    final pp = t.settings.connection.perAppProxy;
    final bg = isDark ? const Color(0x66322A5A) : const Color(0xB8FFFFFF);
    final border = isDark ? const Color(0x2EFFFFFF) : const Color(0xF2FFFFFF);
    final iconColor =
        isDark ? const Color(0xFFF4F1FF) : const Color(0xFF241C4A);

    return Builder(
      builder: (buttonContext) => DecoratedBox(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF7C5CF2).withValues(alpha: 0.12),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
            if (!isDark)
              const BoxShadow(
                color: Colors.white,
                blurRadius: 0,
                spreadRadius: 1,
                offset: Offset(0, 1),
              ),
          ],
        ),
        child: Material(
          color: bg,
          shape: CircleBorder(
            side: BorderSide(color: border, width: 1.2),
          ),
          clipBehavior: Clip.antiAlias,
          child: Tooltip(
            message: pp.sortTitle,
            child: InkWell(
              onTap: () => _showOverflowMenu(buttonContext),
              customBorder: const CircleBorder(),
              mouseCursor: SystemMouseCursors.click,
              hoverColor: const Color(0xFF7C5CF2).withValues(alpha: 0.08),
              splashColor: const Color(0xFF7C5CF2).withValues(alpha: 0.12),
              highlightColor: const Color(0xFF7C5CF2).withValues(alpha: 0.08),
              child: SizedBox(
                width: 40,
                height: 40,
                child: Center(
                  child: Icon(
                    Icons.more_vert_rounded,
                    size: 20,
                    color: iconColor,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _showOverflowMenu(BuildContext buttonContext) async {
    if (_isOverflowMenuOpen) return;
    final buttonBox = buttonContext.findRenderObject() as RenderBox?;
    final overlayBox =
        Overlay.of(buttonContext).context.findRenderObject() as RenderBox?;
    if (buttonBox == null || overlayBox == null) return;

    FocusScope.of(context).unfocus();

    const preferredWidth = 232.0;
    final bottomRight = buttonBox.localToGlobal(
      buttonBox.size.bottomRight(Offset.zero),
      ancestor: overlayBox,
    );
    final overlaySize = overlayBox.size;
    final padding = MediaQuery.paddingOf(context);
    final menuWidth = preferredWidth.clamp(
      0.0,
      (overlaySize.width - 24.0).clamp(0.0, preferredWidth),
    );
    final minTop = padding.top + 8.0;
    final maxTop = (overlaySize.height - padding.bottom - 120.0)
        .clamp(minTop, overlaySize.height);
    final top = (bottomRight.dy + 8.0).clamp(minTop, maxTop);
    final maxRight = (overlaySize.width - menuWidth - 12.0)
        .clamp(12.0, overlaySize.width);
    final right = (overlaySize.width - bottomRight.dx).clamp(12.0, maxRight);
    final maxHeight =
        (overlaySize.height - top - padding.bottom - 16.0).clamp(0.0, 520.0);

    _isOverflowMenuOpen = true;
    try {
      await showGeneralDialog<void>(
        context: context,
        useRootNavigator: false,
        barrierDismissible: true,
        barrierLabel:
            MaterialLocalizations.of(context).modalBarrierDismissLabel,
        barrierColor: Colors.transparent,
        transitionDuration: const Duration(milliseconds: 180),
        pageBuilder: (dialogCtx, animation, secondaryAnimation) {
          final curved = animation.drive(
            CurveTween(curve: Curves.easeOutCubic),
          );
          final scale = curved.drive(Tween<double>(begin: 0.94, end: 1.0));
          return Stack(
            children: [
              Positioned(
                top: top,
                right: right,
                child: FadeTransition(
                  opacity: curved,
                  child: ScaleTransition(
                    alignment: Alignment.topRight,
                    scale: scale,
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        maxWidth: menuWidth,
                        maxHeight: maxHeight,
                      ),
                      child: _PerAppOverflowMenu(
                        initialSortMode: _sortMode,
                        initialSortReverse: _sortReverse,
                        initialHideSystemApps: _hideSystemApps,
                        initialHideOfflineApps: _hideOfflineApps,
                        initialHideDisabledApps: _hideDisabledApps,
                        onSortModeChanged: _setSortMode,
                        onAction: (action) =>
                            unawaited(_handleOverflowAction(action)),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      );
    } finally {
      _isOverflowMenuOpen = false;
    }
  }

  Widget _buildNoInstalledAppsCard(bool isDark) {
    final pp = t.settings.connection.perAppProxy;
    final titleColor =
        isDark ? const Color(0xFFF4F1FF) : const Color(0xFF241C4A);
    final subColor = isDark ? const Color(0xFF9D98BC) : const Color(0xFF8F8AB0);
    final secondaryBg =
        isDark ? const Color(0x24FFFFFF) : const Color(0xFFF1EEFF);
    final secondaryBorder =
        isDark ? const Color(0x2EFFFFFF) : const Color(0xFFDAD3FA);
    final secondaryText =
        isDark ? const Color(0xFFE7DEFF) : const Color(0xFF5D42D6);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
      child: NanoGlassCard(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 26),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.admin_panel_settings_outlined,
              size: 32,
              color: isDark
                  ? const Color(0xFFA48FF6)
                  : const Color(0xFF6D4AF0),
            ),
            const SizedBox(height: 10),
            Text(
              pp.noInstalledAppsTitle,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: titleColor,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              pp.noInstalledAppsDesc,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 12.5,
                height: 1.45,
                color: subColor,
              ),
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              alignment: WrapAlignment.center,
              children: [
                DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: NanoColors.storeBtnGradientOf(context),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Material(
                    color: Colors.transparent,
                    borderRadius: BorderRadius.circular(999),
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: _requestPermissionAndReload,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 9,
                        ),
                        child: Text(
                          pp.grantAndRetry,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                Material(
                  color: secondaryBg,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(999),
                    side: BorderSide(color: secondaryBorder, width: 1),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: _openAppSettings,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 9,
                      ),
                      child: Text(
                        pp.openAppSettings,
                        style: TextStyle(
                          color: secondaryText,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPendingReloadBanner(bool isDark) {
    final pp = t.settings.connection.perAppProxy;
    return NanoGlassCard(
      borderRadius: 18,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
      lightBackground: const Color(0xCCF3EFFF),
      darkBackground: const Color(0x99352866),
      child: Row(
        children: [
          const NanoPulsingDot(color: Color(0xFF7C5CF2)),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              pp.pendingReloadBanner,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: isDark
                    ? const Color(0xFFE7DEFF)
                    : const Color(0xFF4B3799),
              ),
            ),
          ),
          const SizedBox(width: 8),
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: NanoColors.storeBtnGradientOf(context),
              borderRadius: BorderRadius.circular(999),
            ),
            child: Material(
              color: Colors.transparent,
              borderRadius: BorderRadius.circular(999),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: _isReloading ? null : () => _applyReloadNow(),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  child: _isReloading
                      ? const SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : Text(
                          pp.applyNow,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMasterCard() {
    final pp = t.settings.connection.perAppProxy;
    return NanoSettingsGroup(
      margin: EdgeInsets.zero,
      children: [
        NanoSettingsTileSwitch.palette(
          palette: NanoTilePalette.k1,
          icon: Icons.apps_rounded,
          title: pp.enableTitle,
          subtitle: pp.enableDesc,
          value: _config.enabled,
          disabled: _isConfigLoading,
          divider: _config.enabled,
          onChanged: (value) async {
            final persistFuture = _persistConfig(
              _config.copyWith(enabled: value),
              refreshPins: true,
            );
            final willAutoScanManaged =
                value && _config.managedMode && _config.managedPackages.isEmpty;
            if (value && !willAutoScanManaged) {
              unawaited(_ensureAppsLoaded());
            }
            await persistFuture;
            if (willAutoScanManaged && _config.enabled && mounted) {
              await _runChinaScan(
                saveToManaged: true,
                showResultDialog: false,
              );
              if (mounted && _config.enabled) {
                unawaited(_ensureAppsLoaded());
              }
            }
          },
        ),
        if (_config.enabled)
          NanoSettingsTileSwitch.palette(
            palette: NanoTilePalette.k3,
            icon: Icons.auto_awesome_rounded,
            title: pp.managedTitle,
            subtitle: pp.managedDesc,
            value: _config.managedMode,
            divider: false,
            onChanged: (value) async {
              await _persistConfig(
                _config.copyWith(managedMode: value),
                refreshPins: true,
              );
              if (value && mounted) {
                await _runChinaScan(
                  saveToManaged: true,
                  showResultDialog: false,
                );
              }
            },
          ),
      ],
    );
  }

  Widget _buildManagedBanner(bool isDark) {
    final pp = t.settings.connection.perAppProxy;
    final subColor = isDark ? const Color(0xFF9D98BC) : const Color(0xFF8F8AB0);
    return NanoGlassCard(
      borderRadius: 20,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: [
          NanoSquircleTile.fromPalette(
            palette: NanoTilePalette.k3,
            icon: Icons.verified_user_rounded,
            isDark: isDark,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  pp.managedBanner(count: _config.effectivePackages.length),
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: isDark
                        ? const Color(0xFFF4F1FF)
                        : const Color(0xFF241C4A),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  pp.managedHint,
                  style: TextStyle(fontSize: 12, color: subColor),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: NanoColors.storeBtnGradientOf(context),
              borderRadius: BorderRadius.circular(999),
            ),
            child: Material(
              color: Colors.transparent,
              borderRadius: BorderRadius.circular(999),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () => _runChinaScan(
                  saveToManaged: true,
                  showResultDialog: false,
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 7,
                  ),
                  child: Text(
                    pp.rescan,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildManualControlCard(bool isDark) {
    final pp = t.settings.connection.perAppProxy;
    final trackBg = isDark ? const Color(0x3D1E1838) : const Color(0xFFF1EEFF);
    final inactiveText =
        isDark ? const Color(0xFF9D98BC) : const Color(0xFF706599);
    final subText = isDark ? const Color(0xFF9D98BC) : const Color(0xFF8F8AB0);
    final isExclude = _config.mode == PerAppProxyMode.exclude;

    return NanoGlassCard(
      borderRadius: 22,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 黑名单 / 白名单分段切换
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: trackBg,
              borderRadius: BorderRadius.circular(999),
            ),
            child: Row(
              children: [
                Expanded(
                  child: _ModePillButton(
                    label: pp.modeExclude,
                    selected: isExclude,
                    inactiveText: inactiveText,
                    onTap: () => _persistConfig(
                      _config.copyWith(mode: PerAppProxyMode.exclude),
                    ),
                  ),
                ),
                Expanded(
                  child: _ModePillButton(
                    label: pp.modeInclude,
                    selected: !isExclude,
                    inactiveText: inactiveText,
                    onTap: () => _persistConfig(
                      _config.copyWith(mode: PerAppProxyMode.include),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Text(
            isExclude ? pp.modeExcludeDesc : pp.modeIncludeDesc,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12, color: subText),
          ),
          const SizedBox(height: 12),
          // 搜索框 + 扫描中国应用按钮
          Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: 40,
                  child: TextField(
                    controller: _searchController,
                    onChanged: (value) {
                      _searchDebounce?.cancel();
                      if (value.isEmpty) {
                        if (_searchQuery.isEmpty) return;
                        setState(() {
                          _searchQuery = '';
                          _rebuildVisibleApps();
                        });
                        return;
                      }
                      _searchDebounce = Timer(
                        const Duration(milliseconds: 150),
                        () {
                          if (!mounted || _searchQuery == value) return;
                          setState(() {
                            _searchQuery = value;
                            _rebuildVisibleApps();
                          });
                        },
                      );
                    },
                    style: TextStyle(
                      fontSize: 13.5,
                      color: isDark
                          ? const Color(0xFFF4F1FF)
                          : const Color(0xFF241C4A),
                    ),
                    decoration: InputDecoration(
                      isDense: true,
                      hintText: pp.searchHint,
                      hintStyle: TextStyle(fontSize: 12.5, color: subText),
                      filled: true,
                      fillColor: isDark
                          ? const Color(0x24FFFFFF)
                          : const Color(0xE6FFFFFF),
                      prefixIcon: Icon(
                        Icons.search_rounded,
                        size: 18,
                        color: subText,
                      ),
                      suffixIcon: _searchController.text.isNotEmpty
                          ? IconButton(
                              padding: EdgeInsets.zero,
                              icon: Icon(
                                Icons.close_rounded,
                                size: 17,
                                color: subText,
                              ),
                              onPressed: () {
                                _searchDebounce?.cancel();
                                _searchController.clear();
                                setState(() {
                                  _searchQuery = '';
                                  _rebuildVisibleApps();
                                });
                              },
                            )
                          : null,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide(
                          color: isDark
                              ? const Color(0x26FFFFFF)
                              : const Color(0xFFEBE9F6),
                        ),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide(
                          color: isDark
                              ? const Color(0x26FFFFFF)
                              : const Color(0xFFEBE9F6),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: NanoColors.storeBtnGradientOf(context),
                  borderRadius: BorderRadius.circular(14),
                  boxShadow: [
                    BoxShadow(
                      color: NanoColors.storeBtnShadowOf(context),
                      blurRadius: 10,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: Material(
                  color: Colors.transparent,
                  borderRadius: BorderRadius.circular(14),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () => _runChinaScan(
                      saveToManaged: false,
                      showResultDialog: true,
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.auto_awesome_rounded,
                            size: 16,
                            color: Colors.white,
                          ),
                          const SizedBox(width: 5),
                          Text(
                            pp.scanChinaApps,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          // 筛选 Chips + 已选计数徽标
          Row(
            children: [
              _FilterPillChip(
                label: pp.hideSystemApps,
                active: _hideSystemApps,
                isDark: isDark,
                onTap: () => setState(() {
                  _hideSystemApps = !_hideSystemApps;
                  _rebuildVisibleApps();
                }),
              ),
              const SizedBox(width: 8),
              _FilterPillChip(
                label: pp.hideOfflineApps,
                active: _hideOfflineApps,
                isDark: isDark,
                onTap: () => setState(() {
                  _hideOfflineApps = !_hideOfflineApps;
                  _rebuildVisibleApps();
                }),
              ),
              const Spacer(),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0xFF7C5CF2)
                      .withValues(alpha: isDark ? 0.28 : 0.12),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  pp.selectedCount(count: _config.selectedPackages.length),
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: isDark
                        ? const Color(0xFFD9CCFF)
                        : const Color(0xFF6D4AF0),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildAppRow(
    BuildContext context,
    InstalledAppInfo app, {
    required int index,
    required int total,
    required bool isDark,
  }) {
    final isFirst = index == 0;
    final isLast = index == total - 1;
    final bg = isDark ? const Color(0x8C322A5A) : const Color(0xCCFFFFFF);
    final border = isDark ? const Color(0x1FFFFFFF) : const Color(0xF2FFFFFF);
    final dividerColor =
        isDark ? const Color(0x14FFFFFF) : const Color(0x177C60F2);
    final titleColor =
        isDark ? const Color(0xFFF4F1FF) : const Color(0xFF241C4A);
    final subColor = isDark ? const Color(0xFF9D98BC) : const Color(0xFF8F8AB0);

    final radius = BorderRadius.vertical(
      top: isFirst ? const Radius.circular(22) : Radius.zero,
      bottom: isLast ? const Radius.circular(22) : Radius.zero,
    );

    final isManaged = _config.managedMode;
    final isToggleOn = isManaged
        ? !_config.managedOverrides.contains(app.packageName)
        : _config.selectedPackages.contains(app.packageName);

    void handleToggle() {
      if (isManaged) {
        final nextOverrides = Set<String>.of(_config.managedOverrides);
        if (isToggleOn) {
          nextOverrides.add(app.packageName);
        } else {
          nextOverrides.remove(app.packageName);
        }
        _persistConfig(_config.copyWith(managedOverrides: nextOverrides));
        return;
      }
      final next = Set<String>.of(_config.selectedPackages);
      if (isToggleOn) {
        next.remove(app.packageName);
      } else {
        next.add(app.packageName);
      }
      _persistConfig(_config.copyWith(selectedPackages: next));
    }

    final rowContent = Column(
      children: [
        Expanded(
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: handleToggle,
              onLongPress: () async {
                await Clipboard.setData(
                  ClipboardData(text: app.packageName),
                );
                if (context.mounted) {
                  showNanoSnackBar(
                    context,
                    t.settings.connection.perAppProxy.copyPackage,
                  );
                }
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: Row(
                  children: [
                    _LazyAppIcon(
                      packageName: app.packageName,
                      hasCached: _hasCachedIcon(app.packageName),
                      cachedBytes: _peekIcon(app.packageName),
                      loader: _loadIcon,
                      isDark: isDark,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            app.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w600,
                              color: titleColor,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            app.packageName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              color: subColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    if (isManaged) ...[
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: (isToggleOn
                                  ? const Color(0xFF12A083)
                                  : const Color(0xFF7C5CF2))
                              .withValues(alpha: isDark ? 0.28 : 0.12),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          isToggleOn
                              ? t.settings.connection.perAppProxy.managedChip
                              : t.settings.connection.perAppProxy
                                  .managedProxyChip,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: isToggleOn
                                ? (isDark
                                    ? const Color(0xFF6CC4B2)
                                    : const Color(0xFF12A083))
                                : (isDark
                                    ? const Color(0xFFD9CCFF)
                                    : const Color(0xFF6D4AF0)),
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                    ],
                    _buildProxySwitch(
                      value: isToggleOn,
                      onToggle: handleToggle,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        if (!isLast)
          Divider(
            height: 1,
            indent: 64,
            endIndent: 14,
            color: dividerColor,
          ),
      ],
    );

    return Container(
      key: ValueKey(app.packageName),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: radius,
        border: Border(
          left: BorderSide(color: border, width: 1),
          right: BorderSide(color: border, width: 1),
          top: isFirst ? BorderSide(color: border, width: 1) : BorderSide.none,
          bottom: isLast ? BorderSide(color: border, width: 1) : BorderSide.none,
        ),
      ),
      child: (isFirst || isLast)
          ? ClipRRect(borderRadius: radius, child: rowContent)
          : rowContent,
    );
  }

  Widget _buildProxySwitch({
    required bool value,
    required VoidCallback onToggle,
  }) {
    return Switch(
      value: value,
      onChanged: (_) => onToggle(),
      activeThumbColor: Colors.white,
      activeTrackColor: const Color(0xFF8B5CF6),
      inactiveThumbColor: Colors.white,
      inactiveTrackColor: const Color(0x3B8C82B4),
      trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
    );
  }
}

class _ModePillButton extends StatelessWidget {
  final String label;
  final bool selected;
  final Color inactiveText;
  final VoidCallback onTap;

  const _ModePillButton({
    required this.label,
    required this.selected,
    required this.inactiveText,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: selected ? NanoColors.storeBtnGradientOf(context) : null,
        borderRadius: BorderRadius.circular(999),
        boxShadow: selected
            ? [
                BoxShadow(
                  color: NanoColors.storeBtnShadowOf(context),
                  blurRadius: 8,
                  offset: const Offset(0, 3),
                ),
              ]
            : null,
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(999),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text(
              label,
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: selected ? Colors.white : inactiveText,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _FilterPillChip extends StatelessWidget {
  final String label;
  final bool active;
  final bool isDark;
  final VoidCallback onTap;

  const _FilterPillChip({
    required this.label,
    required this.active,
    required this.isDark,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final bg = active
        ? const Color(0xFF7C5CF2).withValues(alpha: isDark ? 0.34 : 0.14)
        : (isDark ? const Color(0x1AFFFFFF) : const Color(0x99F1EEFF));
    final fg = active
        ? (isDark ? const Color(0xFFE7DEFF) : const Color(0xFF6D4AF0))
        : (isDark ? const Color(0xFF9D98BC) : const Color(0xFF706599));

    return Material(
      color: bg,
      borderRadius: BorderRadius.circular(999),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: active ? FontWeight.w600 : FontWeight.w500,
              color: fg,
            ),
          ),
        ),
      ),
    );
  }
}

class _LazyAppIcon extends StatefulWidget {
  final String packageName;
  final bool hasCached;
  final Uint8List? cachedBytes;
  final Future<Uint8List?> Function(String) loader;
  final bool isDark;

  const _LazyAppIcon({
    required this.packageName,
    required this.hasCached,
    required this.cachedBytes,
    required this.loader,
    required this.isDark,
  });

  @override
  State<_LazyAppIcon> createState() => _LazyAppIconState();
}

class _LazyAppIconState extends State<_LazyAppIcon> {
  Timer? _delayTimer;
  Uint8List? _bytes;
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _initOrScheduleFetch();
  }

  @override
  void didUpdateWidget(covariant _LazyAppIcon oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.packageName != widget.packageName) {
      _delayTimer?.cancel();
      _initOrScheduleFetch();
    }
  }

  @override
  void dispose() {
    _delayTimer?.cancel();
    super.dispose();
  }

  void _initOrScheduleFetch() {
    if (widget.hasCached) {
      _bytes = widget.cachedBytes;
      _loaded = true;
      return;
    }
    _bytes = null;
    _loaded = false;
    _delayTimer = Timer(const Duration(milliseconds: 24), _fetch);
  }

  Future<void> _fetch() async {
    final pkg = widget.packageName;
    final bytes = await widget.loader(pkg);
    if (!mounted || widget.packageName != pkg) return;
    setState(() {
      _bytes = bytes;
      _loaded = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    final placeholderBg =
        widget.isDark ? const Color(0x24FFFFFF) : const Color(0xFFEFEBFD);
    if (_bytes != null) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: Image.memory(
          _bytes!,
          width: 38,
          height: 38,
          cacheWidth: 72,
          cacheHeight: 72,
          fit: BoxFit.cover,
          gaplessPlayback: true,
        ),
      );
    }
    return Container(
      width: 38,
      height: 38,
      decoration: BoxDecoration(
        color: placeholderBg,
        borderRadius: BorderRadius.circular(10),
      ),
      child: _loaded
          ? Icon(
              Icons.android_rounded,
              size: 20,
              color: widget.isDark
                  ? const Color(0xFF9D98BC)
                  : const Color(0xFF8F8AB0),
            )
          : null,
    );
  }
}

class _ScanProgressCard extends StatelessWidget {
  final PerAppScanProgress progress;

  const _ScanProgressCard({required this.progress});

  @override
  Widget build(BuildContext context) {
    final palette = NanoDialogPalette.of(context);
    final pp = t.settings.connection.perAppProxy;

    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 340),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: palette.sheetBg,
          borderRadius: BorderRadius.circular(28),
          border: palette.isDark
              ? Border.all(color: const Color(0x1FFFFFFF), width: 1)
              : null,
          boxShadow: const [
            BoxShadow(
              color: Color(0x4D322378),
              blurRadius: 42,
              offset: Offset(0, 18),
            ),
          ],
        ),
        child: Padding(
          padding: const EdgeInsets.all(22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                pp.scanningTitle,
                style: TextStyle(
                  fontSize: 16.5,
                  fontWeight: FontWeight.w700,
                  color: palette.titleText,
                ),
              ),
              const SizedBox(height: 16),
              ClipRRect(
                borderRadius: BorderRadius.circular(999),
                child: LinearProgressIndicator(
                  value: progress.total > 0 ? progress.fraction : null,
                  minHeight: 6,
                  backgroundColor: palette.inputFill,
                  valueColor: const AlwaysStoppedAnimation<Color>(
                    Color(0xFF8B5CF6),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Text(
                '${progress.current} / ${progress.total}',
                textAlign: TextAlign.end,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w500,
                  color: palette.subText,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

enum _OverflowMenuSection {
  sort,
  filter,
  select,
  backup,
}

class _PerAppOverflowMenu extends StatefulWidget {
  final PerAppSortMode initialSortMode;
  final bool initialSortReverse;
  final bool initialHideSystemApps;
  final bool initialHideOfflineApps;
  final bool initialHideDisabledApps;
  final ValueChanged<PerAppSortMode> onSortModeChanged;
  final ValueChanged<_OverflowMenuAction> onAction;

  const _PerAppOverflowMenu({
    required this.initialSortMode,
    required this.initialSortReverse,
    required this.initialHideSystemApps,
    required this.initialHideOfflineApps,
    required this.initialHideDisabledApps,
    required this.onSortModeChanged,
    required this.onAction,
  });

  @override
  State<_PerAppOverflowMenu> createState() => _PerAppOverflowMenuState();
}

class _MenuPalette {
  final Color cardBg;
  final Color cardBorder;
  final Color cardShadow;
  final Color insetBg;
  final Color accent;
  final Color title;
  final Color sub;
  final Color divider;

  const _MenuPalette._({
    required this.cardBg,
    required this.cardBorder,
    required this.cardShadow,
    required this.insetBg,
    required this.accent,
    required this.title,
    required this.sub,
    required this.divider,
  });

  factory _MenuPalette.of(bool isDark) {
    return isDark
        ? const _MenuPalette._(
            cardBg: Color(0xF5262044),
            cardBorder: Color(0x26FFFFFF),
            cardShadow: Color(0x66080514),
            insetBg: Color(0x290F0B20),
            accent: Color(0xFFA48FF6),
            title: Color(0xFFF4F1FF),
            sub: Color(0xFF9D98BC),
            divider: Color(0x14FFFFFF),
          )
        : const _MenuPalette._(
            cardBg: Color(0xFAFFFFFF),
            cardBorder: Color(0xFFE9E4FA),
            cardShadow: Color(0x2B5B44BF),
            insetBg: Color(0xFFF3F0FF),
            accent: Color(0xFF6D4AF0),
            title: Color(0xFF241C4A),
            sub: Color(0xFF8F8AB0),
            divider: Color(0x177C60F2),
          );
  }
}

class _PerAppOverflowMenuState extends State<_PerAppOverflowMenu> {
  _OverflowMenuSection? _expandedSection;
  late PerAppSortMode _sortMode = widget.initialSortMode;
  late bool _sortReverse = widget.initialSortReverse;
  late bool _hideSystemApps = widget.initialHideSystemApps;
  late bool _hideOfflineApps = widget.initialHideOfflineApps;
  late bool _hideDisabledApps = widget.initialHideDisabledApps;

  void _toggleSection(_OverflowMenuSection section) {
    setState(() {
      _expandedSection = _expandedSection == section ? null : section;
    });
  }

  void _selectSort(PerAppSortMode mode) {
    if (_sortMode == mode) return;
    setState(() => _sortMode = mode);
    widget.onSortModeChanged(mode);
  }

  void _toggleSortReverse() {
    setState(() => _sortReverse = !_sortReverse);
    widget.onAction(_OverflowMenuAction.sortReverse);
  }

  void _toggleFilter(
    _OverflowMenuAction action,
    VoidCallback applyLocal,
  ) {
    setState(applyLocal);
    widget.onAction(action);
  }

  void _runAndClose(_OverflowMenuAction action) {
    Navigator.of(context).pop();
    widget.onAction(action);
  }

  @override
  Widget build(BuildContext context) {
    final colors = _MenuPalette.of(
      Theme.of(context).brightness == Brightness.dark,
    );
    final pp = t.settings.connection.perAppProxy;

    final sortOptions = [
      (PerAppSortMode.name, pp.sortName),
      (PerAppSortMode.packageName, pp.sortPackage),
      (PerAppSortMode.uid, pp.sortUid),
      (PerAppSortMode.installTime, pp.sortInstallTime),
      (PerAppSortMode.updateTime, pp.sortUpdateTime),
    ];

    final filterOptions = [
      (
        pp.hideSystemApps,
        _hideSystemApps,
        _OverflowMenuAction.toggleSystemApps,
        () => _hideSystemApps = !_hideSystemApps,
      ),
      (
        pp.hideOfflineApps,
        _hideOfflineApps,
        _OverflowMenuAction.toggleOfflineApps,
        () => _hideOfflineApps = !_hideOfflineApps,
      ),
      (
        pp.hideDisabledApps,
        _hideDisabledApps,
        _OverflowMenuAction.toggleDisabledApps,
        () => _hideDisabledApps = !_hideDisabledApps,
      ),
    ];

    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: colors.cardShadow,
            blurRadius: 28,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: Material(
        color: colors.cardBg,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
          side: BorderSide(color: colors.cardBorder, width: 1),
        ),
        clipBehavior: Clip.antiAlias,
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildAccordionGroup(
                section: _OverflowMenuSection.sort,
                icon: Icons.sort_rounded,
                title: pp.menuSort,
                colors: colors,
                childrenBuilder: () => [
                  for (final (mode, label) in sortOptions)
                    _buildToggleRow(
                      label: label,
                      checked: _sortMode == mode,
                      isRadio: true,
                      colors: colors,
                      onTap: () => _selectSort(mode),
                    ),
                  Divider(
                    height: 8,
                    indent: 12,
                    endIndent: 12,
                    color: colors.divider,
                  ),
                  _buildToggleRow(
                    label: pp.sortReverse,
                    checked: _sortReverse,
                    isRadio: false,
                    colors: colors,
                    onTap: _toggleSortReverse,
                  ),
                ],
              ),
              _buildAccordionGroup(
                section: _OverflowMenuSection.filter,
                icon: Icons.filter_list_rounded,
                title: pp.menuFilter,
                colors: colors,
                childrenBuilder: () => [
                  for (final (label, active, action, toggle) in filterOptions)
                    _buildToggleRow(
                      label: label,
                      checked: active,
                      isRadio: false,
                      colors: colors,
                      onTap: () => _toggleFilter(action, toggle),
                    ),
                ],
              ),
              _buildAccordionGroup(
                section: _OverflowMenuSection.select,
                icon: Icons.select_all_rounded,
                title: pp.menuSelect,
                colors: colors,
                childrenBuilder: () => [
                  _buildLeafActionRow(
                    icon: Icons.done_all_rounded,
                    label: pp.selectAll,
                    colors: colors,
                    onTap: () => _runAndClose(_OverflowMenuAction.selectAll),
                  ),
                  _buildLeafActionRow(
                    icon: Icons.deselect_rounded,
                    label: pp.deselectAll,
                    colors: colors,
                    onTap: () => _runAndClose(_OverflowMenuAction.deselectAll),
                  ),
                ],
              ),
              _buildAccordionGroup(
                section: _OverflowMenuSection.backup,
                icon: Icons.save_rounded,
                title: pp.menuBackup,
                colors: colors,
                childrenBuilder: () => [
                  _buildLeafActionRow(
                    icon: Icons.content_paste_rounded,
                    label: pp.importClipboard,
                    colors: colors,
                    onTap: () =>
                        _runAndClose(_OverflowMenuAction.importClipboard),
                  ),
                  _buildLeafActionRow(
                    icon: Icons.content_copy_rounded,
                    label: pp.exportClipboard,
                    colors: colors,
                    onTap: () =>
                        _runAndClose(_OverflowMenuAction.exportClipboard),
                  ),
                ],
              ),
              Divider(
                height: 8,
                indent: 14,
                endIndent: 14,
                color: colors.divider,
              ),
              InkWell(
                onTap: () => _runAndClose(_OverflowMenuAction.refreshApps),
                child: SizedBox(
                  height: 44,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Row(
                      children: [
                        Icon(
                          Icons.refresh_rounded,
                          size: 20,
                          color: colors.accent,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            pp.refreshApps,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: colors.title,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildAccordionGroup({
    required _OverflowMenuSection section,
    required IconData icon,
    required String title,
    required _MenuPalette colors,
    required List<Widget> Function() childrenBuilder,
  }) {
    final expanded = _expandedSection == section;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        InkWell(
          onTap: () => _toggleSection(section),
          child: SizedBox(
            height: 46,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  Icon(icon, size: 20, color: colors.accent),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w600,
                        color: colors.title,
                      ),
                    ),
                  ),
                  AnimatedRotation(
                    turns: expanded ? 0.5 : 0.0,
                    duration: const Duration(milliseconds: 180),
                    curve: Curves.easeOutCubic,
                    child: Icon(
                      Icons.keyboard_arrow_down_rounded,
                      size: 20,
                      color: expanded ? colors.accent : colors.sub,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: expanded
              ? Padding(
                  padding: const EdgeInsets.fromLTRB(8, 0, 8, 6),
                  child: Material(
                    color: colors.insetBg,
                    borderRadius: BorderRadius.circular(14),
                    clipBehavior: Clip.antiAlias,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: childrenBuilder(),
                      ),
                    ),
                  ),
                )
              : const SizedBox.shrink(),
        ),
      ],
    );
  }

  Widget _buildToggleRow({
    required String label,
    required bool checked,
    required bool isRadio,
    required _MenuPalette colors,
    required VoidCallback onTap,
  }) {
    final icon = isRadio
        ? (checked
            ? Icons.radio_button_checked_rounded
            : Icons.radio_button_unchecked_rounded)
        : (checked
            ? Icons.check_box_rounded
            : Icons.check_box_outline_blank_rounded);

    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        child: Row(
          children: [
            Icon(icon, size: 18, color: checked ? colors.accent : colors.sub),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: checked ? FontWeight.w600 : FontWeight.w500,
                  color: colors.title,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLeafActionRow({
    required IconData icon,
    required String label,
    required _MenuPalette colors,
    required VoidCallback onTap,
  }) {
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        child: Row(
          children: [
            Icon(icon, size: 18, color: colors.accent),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w500,
                  color: colors.title,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
