import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class LocalStorage extends ChangeNotifier {
  SharedPreferences? prefs;

  init() async {
    prefs = await SharedPreferences.getInstance();
  }

  // 获取存储的值
  T get<T>(String key) {
    final value = prefs?.getString(key);

    if (T == String) {
      if (value == null) return '' as T;
      return value as T;
    } else if (T == int) {
      if (value == null) return 0 as T;
      return int.parse(value) as T;
    } else if (T == double) {
      if (value == null) return 0.0 as T;
      return double.parse(value) as T;
    } else if (T == bool) {
      if (value == null) return false as T;
      return (value.toLowerCase() == 'true') as T;
    } else {
      return value as T;
    }
  }

  // 设置存储的值
  void set<T>(String key, T value) {
    prefs?.setString(key, value.toString());
    notifyListeners();
  }
}
