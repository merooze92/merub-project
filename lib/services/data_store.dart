import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/life_sync_models.dart';

abstract interface class DataStore {
  Future<AppSnapshot> load();
  Future<void> save(AppSnapshot snapshot);
}

class LocalDataStore implements DataStore {
  LocalDataStore(this._preferences);

  static const _storageKey = 'lifesync.data.v1';
  final SharedPreferences _preferences;

  static Future<LocalDataStore> create() async {
    return LocalDataStore(await SharedPreferences.getInstance());
  }

  @override
  Future<AppSnapshot> load() async {
    final encoded = _preferences.getString(_storageKey);
    if (encoded == null) return const AppSnapshot();

    final decoded = jsonDecode(encoded);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Saved LifeSync data has an invalid format.');
    }
    return AppSnapshot.fromJson(decoded);
  }

  @override
  Future<void> save(AppSnapshot snapshot) async {
    final saved = await _preferences.setString(
      _storageKey,
      jsonEncode(snapshot.toJson()),
    );
    if (!saved) {
      throw StateError('LifeSync could not save data on this device.');
    }
  }
}
