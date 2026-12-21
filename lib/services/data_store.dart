import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/life_sync_models.dart';
import '../utils/local_id.dart';

abstract interface class DataStore {
  Future<AppSnapshot> load(String userId);
  Future<void> save(String userId, AppSnapshot snapshot);
}

// Firestore storage: each user's data is stored separately.
class FirestoreDataStore implements DataStore {
  FirestoreDataStore({FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;
  static String? writerDevice;
  final _sessionId = createLocalId();

  Stream<void> remoteChanges(String uid) => _document(uid)
      .snapshots()
      .where((doc) =>
          !doc.metadata.hasPendingWrites &&
          !doc.metadata.isFromCache &&
          doc.data()?['writerSession'] != _sessionId)
      .map((_) {});

  DocumentReference<Map<String, dynamic>> _document(String userId) {
    return _firestore
        .collection('users')
        .doc(userId)
        .collection('appData')
        .doc('snapshot');
  }

  CollectionReference<Map<String, dynamic>> _clothingImages(String userId) {
    return _document(userId).collection('clothingImages');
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

    final imageDocuments = await _clothingImages(userId).get();
    final imageChunks = <String, Map<int, String>>{};
    for (final imageDocument in imageDocuments.docs) {
      final imageData = imageDocument.data();
      final itemId = imageData['itemId'] as String;
      final chunkIndex = imageData['chunkIndex'] as int;
      final chunk = imageData['chunk'] as String;
      imageChunks.putIfAbsent(itemId, () => {})[chunkIndex] = chunk;
    }

    final clothing =
        (data['clothing'] as List<dynamic>? ?? const []).map((rawItem) {
      final item = Map<String, dynamic>.from(rawItem as Map);
      final chunks = imageChunks[item['id']];
      if (chunks != null) {
        item['referenceImageBase64'] = List.generate(
          chunks.length,
          (index) => chunks[index] ?? '',
        ).join();
      }
      return item;
    }).toList();
    data['clothing'] = clothing;

    return AppSnapshot.fromJson(data);
  }

  @override
  Future<void> save(String userId, AppSnapshot snapshot) async {
    final imageCollection = _clothingImages(userId);
    final existingImages = await imageCollection.get();
    final previous = {for (final doc in existingImages.docs) doc.id: doc};
    // Commit changed chunks together with the snapshot. Never clear all photos
    // before a profile, reminder or task write.
    const chunkLength = 500 * 1024;
    var imageBatch = _firestore.batch();
    var pendingBytes = 0;
    for (var itemIndex = 0; itemIndex < snapshot.clothing.length; itemIndex++) {
      final item = snapshot.clothing[itemIndex];
      final image = item.referenceImageBase64;
      for (var offset = 0, chunkIndex = 0;
          offset < image.length;
          offset += chunkLength, chunkIndex++) {
        final end = offset + chunkLength < image.length
            ? offset + chunkLength
            : image.length;
        final id = 'item_${itemIndex}_chunk_$chunkIndex';
        final old = previous.remove(id)?.data();
        final chunk = image.substring(offset, end);
        if (old?['itemId'] == item.id &&
            old?['chunkIndex'] == chunkIndex &&
            old?['chunk'] == chunk) {
          continue;
        }
        // Leave room for metadata under Firestore's 10 MiB request limit.
        if (pendingBytes + chunk.length > 8 * 1024 * 1024) {
          await imageBatch.commit();
          imageBatch = _firestore.batch();
          pendingBytes = 0;
        }
        pendingBytes += chunk.length;
        imageBatch.set(imageCollection.doc(id),
            {'itemId': item.id, 'chunkIndex': chunkIndex, 'chunk': chunk});
      }
    }
    for (final stale in previous.values) {
      imageBatch.delete(stale.reference);
    }

    final data = snapshot.toJson()
      ..['writerDevice'] = writerDevice
      ..['writerSession'] = _sessionId;
    data['clothing'] = snapshot.clothing.map((item) {
      final clothingData = item.toJson();
      clothingData['referenceImageBase64'] = '';
      return clothingData;
    }).toList();
    imageBatch.set(_document(userId), data);
    await imageBatch.commit();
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
