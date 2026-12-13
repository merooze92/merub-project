
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/life_sync_models.dart';

abstract interface class DataStore {
  Future<AppSnapshot> load(String userId);
  Future<void> save(String userId, AppSnapshot snapshot);
}

// Firestore storage: each user's data is stored separately.
class FirestoreDataStore implements DataStore {
  FirestoreDataStore({FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  DocumentReference<Map<String, dynamic>> _document(String userId) {
    return _firestore
        .collection('users')
        .doc(userId)
        .collection('appData')
        .doc('snapshot');
  }

  @override
  Future<AppSnapshot> load(String userId) async {
    final document = await _document(userId).get();

    if (!document.exists) {
      return const AppSnapshot();
    }

    final data = document.data();

    if (data == null) {
      return const AppSnapshot();
    }

    return AppSnapshot.fromJson(data);
  }

  @override
  Future<void> save(String userId, AppSnapshot snapshot) async {
    await _document(userId).set(snapshot.toJson());
  }
}

// Kept so your previous local data is not deleted.
// This store is no longer used by the main app.
class LocalDataStore implements DataStore {
  LocalDataStore(this._preferences);

  final SharedPreferences _preferences;

  static Future<LocalDataStore> create() async {
    return LocalDataStore(await SharedPreferences.getInstance());
  }

  String _storageKey(String userId) => 'lifesync.data.v1.$userId';

  @override
  Future<AppSnapshot> load(String userId) async {
    final encoded = _preferences.getString(_storageKey(userId));

    if (encoded == null) return const AppSnapshot();

    final decoded = jsonDecode(encoded);

    if (decoded is! Map<String, dynamic>) {
      throw const FormatException(
        'Saved LifeSync data has an invalid format.',
      );
    }

    return AppSnapshot.fromJson(decoded);
  }

  @override
  Future<void> save(String userId, AppSnapshot snapshot) async {
    final saved = await _preferences.setString(
      _storageKey(userId),
      jsonEncode(snapshot.toJson()),
    );

    if (!saved) {
      throw StateError(
        'LifeSync could not save data on this device.',
      );
    }
  }
}
