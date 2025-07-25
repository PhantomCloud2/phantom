import 'package:shared_preferences/shared_preferences.dart';

class LocalStorage<T> {
  final String key;
  final T defaultValue;
  // final String namespace; // 命名空间，用于区分不同的设置类

  static SharedPreferences? _prefs;
  // static final Map<String, VoidCallback> _notifyCallbacks = {};

  // {required this.namespace}
  const LocalStorage(
    this.key,
    this.defaultValue,
  );

  // 全局初始化 SharedPreferences（只需要初始化一次）
  static Future<void> initSharedPreferences() async {
    _prefs ??= await SharedPreferences.getInstance();
  }

  // // 为特定命名空间注册通知回调
  // static void registerNotifyCallback(String namespace, VoidCallback callback) {
  //   _notifyCallbacks[namespace] = callback;
  // }

  // // 移除特定命名空间的通知回调
  // static void unregisterNotifyCallback(String namespace) {
  //   _notifyCallbacks.remove(namespace);
  // }

  T get value {
    // debugPrint(
    //     'LOCALSTORAGE 获取Key：${key.toString()}  类型：${T.toString()}');
    if (_prefs == null) {
      throw StateError(
          'LocalStorage not initialized. Call LocalStorage.initSharedPreferences() first.');
    }
    if (T == bool) {
      return (_prefs?.getBool(key.toString()) ?? defaultValue) as T;
    } else if (T == String) {
      return (_prefs?.getString(key.toString()) ?? defaultValue) as T;
    } else if (T == int) {
      return (_prefs?.getInt(key.toString()) ?? defaultValue) as T;
    } else if (T == double) {
      return (_prefs?.getDouble(key.toString()) ?? defaultValue) as T;
    } else {
      throw UnsupportedError('Unsupported type: $T');
    }
  }

  set value(T newValue) {
    if (_prefs == null) {
      throw StateError(
          'LocalStorage not initialized. Call LocalStorage.initSharedPreferences() first.');
    }

    if (T == bool) {
      _prefs!.setBool(key, newValue as bool);
    } else if (T == String) {
      _prefs!.setString(key, newValue as String);
    } else if (T == int) {
      _prefs!.setInt(key, newValue as int);
    } else if (T == double) {
      _prefs!.setDouble(key, newValue as double);
    } else {
      throw UnsupportedError('Unsupported type: $T');
    }

    // 通知对应命名空间的监听器
    // _notifyCallbacks[namespace]?.call();
  }
}

// 便捷创建函数
LocalStorage<T> create<T>(
  String key,
  T defaultValue,
) {
  return LocalStorage<T>(key, defaultValue);
}
// LocalStorage<T> create<T>(String key, T defaultValue,
//     {required String namespace}) {
//   return LocalStorage<T>(key, defaultValue, namespace: namespace);
// }

// // 使用示例
// void main() async {
//   WidgetsFlutterBinding.ensureInitialized();

//   final appSettings = AppSettings.instance;
//   final panelSetting = PanelSetting.instance;

//   // 分别初始化各个设置类
//   await appSettings.init();
//   await panelSetting.init();

//   // 监听 AppSettings 的变化
//   appSettings.addListener(() {
//     debugPrint('AppSettings changed!');
//   });

//   // 监听 PanelSetting 的变化
//   panelSetting.addListener(() {
//     debugPrint('PanelSetting changed!');
//   });

//   // 使用 AppSettings
//   debugPrint('Global mode: ${AppSettings.isGlobalMode.value}');
//   AppSettings.isGlobalMode.value = true; // 只会触发 AppSettings 的监听器

//   debugPrint('User name: ${AppSettings.userName.value}');
//   AppSettings.userName.value = 'John Doe'; // 只会触发 AppSettings 的监听器

//   // 使用 PanelSetting
//   debugPrint('Panel width: ${PanelSetting.panelWidth.value}');
//   PanelSetting.panelWidth.value = 400.0; // 只会触发 PanelSetting 的监听器

//   debugPrint('Panel visible: ${PanelSetting.panelVisible.value}');
//   PanelSetting.panelVisible.value = false; // 只会触发 PanelSetting 的监听器

//   // 类型安全检查
//   bool globalMode = AppSettings.isGlobalMode.value; // ✅ 返回 bool
//   double width = PanelSetting.panelWidth.value; // ✅ 返回 double

//   // 以下代码会产生编译时错误
//   // AppSettings.isGlobalMode.value = 'true'; // ❌ 编译错误！
//   // PanelSetting.panelWidth.value = 'wide';  // ❌ 编译错误！
// }
