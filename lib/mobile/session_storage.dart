import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class ProjectPkceStorage extends GotrueAsyncStorage {
  const ProjectPkceStorage(this.prefs, this.prefix);
  final SharedPreferences prefs;
  final String prefix;
  String _name(String key) => '$prefix.pkce.$key';

  @override
  Future<String?> getItem({required String key}) async =>
      prefs.getString(_name(key));

  @override
  Future<void> setItem({required String key, required String value}) async {
    if (!await prefs.setString(_name(key), value)) {
      throw StateError('Local write failed');
    }
  }

  @override
  Future<void> removeItem({required String key}) async {
    await prefs.remove(_name(key));
  }
}
