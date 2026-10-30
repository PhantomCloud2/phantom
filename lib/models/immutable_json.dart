/// Copies JSON collections so server metadata cannot mutate a published snapshot.
dynamic immutableJson(dynamic value) {
  if (value is List) {
    return List<dynamic>.unmodifiable(value.map(immutableJson));
  }
  if (value is Map) {
    return Map<String, dynamic>.unmodifiable(
      value.map((key, item) => MapEntry(key as String, immutableJson(item))),
    );
  }
  return value;
}
