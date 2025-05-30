import 'dart:convert';
import 'package:phantom/data/const.dart';
import 'package:phantom/types/plan.dart';
import 'package:http/http.dart' as http;

List<Map<String, dynamic>> getFirstPrice(Plan item) {
  List<Map<String, dynamic>> result = [];
  for (var i in item.toJson().keys) {
    if (periodText.containsKey(i)) {
      if (item.toJson()[i] != null) {
        result.add({
          'price': item.toJson()[i],
          'period': i,
        });
      }
    }
  }
  return result;
}

Future<Map<String, dynamic>> getBaseConfig() async {
  try {
    final res = await http.get(Uri.parse(serviceUrl));
    return jsonDecode(res.body);
  } catch (e) {
    throw '获取服务器地址失败';
  }
}
