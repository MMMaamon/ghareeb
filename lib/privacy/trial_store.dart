import 'package:shared_preferences/shared_preferences.dart';

/// An isolated per-session implementation. No backing disk, static singleton,
/// platform channel or access to the previous participant's preference map.
final class TrialStore implements SharedPreferences {
  final Map<String, Object> _values = {};
  bool _active = true;

  void retire() {
    _active = false;
    _values.clear();
  }

  Future<bool> _set(String key, Object value) async {
    if (!_active) return false;
    _values[key] = value;
    return true;
  }

  @override
  Object? get(String key) => _values[key];
  @override
  bool containsKey(String key) => _values.containsKey(key);
  @override
  Set<String> getKeys() => _values.keys.toSet();
  @override
  String? getString(String key) => get(key) as String?;
  @override
  List<String>? getStringList(String key) =>
      (get(key) as List<String>?)?.toList();
  @override
  int? getInt(String key) => get(key) as int?;
  @override
  double? getDouble(String key) => get(key) as double?;
  @override
  bool? getBool(String key) => get(key) as bool?;
  @override
  Future<bool> setString(String key, String value) => _set(key, value);
  @override
  Future<bool> setStringList(String key, List<String> value) =>
      _set(key, List<String>.unmodifiable(value));
  @override
  Future<bool> setInt(String key, int value) => _set(key, value);
  @override
  Future<bool> setDouble(String key, double value) => _set(key, value);
  @override
  Future<bool> setBool(String key, bool value) => _set(key, value);
  @override
  Future<bool> remove(String key) async {
    _values.remove(key);
    return _active;
  }

  @override
  Future<bool> clear() async {
    _values.clear();
    return _active;
  }

  @override
  Future<bool> commit() async => _active;
  @override
  Future<void> reload() async {}
}
