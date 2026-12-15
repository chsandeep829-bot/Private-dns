import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'dns_profile.dart';
class ProfileStore {
  ProfileStore(this._prefs);
  final SharedPreferences _prefs;
  static const _key = 'dns_profiles_v1';
  List<DnsProfile> all() {
    final raw = _prefs.getString(_key);
    if (raw == null) return [];
    try {
      return (jsonDecode(raw) as List<dynamic>).map((e) => DnsProfile.fromMap(e as Map<String, dynamic>)).toList();
    } catch (_) { return []; }
  }
  Future<void> save(DnsProfile profile) async {
    final rows = all().where((p) => p.id != profile.id).toList()..add(profile);
    await _prefs.setString(_key, jsonEncode(rows.map((p) => p.toMap()).toList()));
  }
  Future<void> delete(String id) async {
    final rows = all().where((p) => p.id != id);
    await _prefs.setString(_key, jsonEncode(rows.map((p) => p.toMap()).toList()));
  }
}
