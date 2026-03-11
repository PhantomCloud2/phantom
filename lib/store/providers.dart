import 'package:flutter/foundation.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:phantom/singbox/service/singbox_service.dart';
import 'package:phantom/store/index.dart';
import 'package:phantom/store/sb.dart';
import 'package:phantom/store/i18n.dart';

/// 将 ChangeNotifier 包装为 Riverpod Notifier 的基类
/// 每当 ChangeNotifier.notifyListeners() 被调用时，触发 state 更新以驱动 UI 重建
class _ChangeNotifierWrapper<T extends ChangeNotifier> extends Notifier<T> {
  final T Function() _create;
  _ChangeNotifierWrapper(this._create);

  @override
  T build() {
    final notifier = _create();
    // 监听 ChangeNotifier 变化，通过 ref.notifyListeners() 强制驱动 riverpod 重建
    // 注意：不能用 state = notifier，因为同一对象引用 Riverpod == 检查会认为没有变化
    void listener() {
      // ignore: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member
      ref.notifyListeners();
    }

    notifier.addListener(listener);
    ref.onDispose(() {
      notifier.removeListener(listener);
      notifier.dispose();
    });
    return notifier;
  }
}

/// SingboxService provider（非 ChangeNotifier，直接用 Provider）
final singboxServiceProvider = Provider<SingboxService>((ref) {
  return SingboxService();
});

/// GlobalStore provider
final globalStoreProvider =
    NotifierProvider<_ChangeNotifierWrapper<GlobalStore>, GlobalStore>(
      () => _ChangeNotifierWrapper(() => GlobalStore()),
    );

/// I18nManager provider
final i18nManagerProvider =
    NotifierProvider<_ChangeNotifierWrapper<I18nManager>, I18nManager>(
      () => _ChangeNotifierWrapper(() => I18nManager()),
    );

/// SingboxState 专用 Notifier，需要从 ref 获取依赖
class _SingboxStateNotifier extends Notifier<SingboxState> {
  @override
  SingboxState build() {
    final singboxService = ref.read(singboxServiceProvider);
    final store = ref.read(globalStoreProvider);
    final singboxState = SingboxState(singboxService, store);
    singboxState.initService();

    void listener() {
      // ignore: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member
      ref.notifyListeners();
    }

    singboxState.addListener(listener);
    ref.onDispose(() {
      singboxState.removeListener(listener);
      singboxState.dispose();
    });
    return singboxState;
  }
}

/// SingboxState provider（依赖 singboxServiceProvider 和 globalStoreProvider）
final singboxStateProvider =
    NotifierProvider<_SingboxStateNotifier, SingboxState>(
      _SingboxStateNotifier.new,
    );
