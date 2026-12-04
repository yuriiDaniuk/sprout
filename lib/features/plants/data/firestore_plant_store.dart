import 'dart:convert';
import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../domain/plant.dart';
import 'photo_repository.dart';

class CatalogueCacheMiss implements Exception {
  const CatalogueCacheMiss();
}

class CatalogueConflict implements Exception {
  const CatalogueConflict();
}

/// Transactions reject stale account revisions and write only changed records.
class FirestorePlantStore {
  FirestorePlantStore(this.db, this.auth, this.photos);

  final FirebaseFirestore db;
  final FirebaseAuth auth;
  final PhotoRepository photos;

  DocumentReference<Map<String, dynamic>> _account(String uid) {
    if (auth.currentUser?.uid != uid) {
      throw StateError('The signed-in account has changed.');
    }
    return db.collection('users').doc(uid);
  }

  Future<PlantData> load(String uid) async {
    try {
      return await loadFromServer(uid);
    } on FirebaseException catch (error) {
      if (error.code != 'unavailable' && error.code != 'deadline-exceeded') {
        rethrow;
      }
      try {
        return await _read(uid, Source.cache);
      } on FirebaseException catch (cacheError) {
        if (cacheError.code == 'unavailable') throw const CatalogueCacheMiss();
        rethrow;
      }
    }
  }

  Future<PlantData> loadFromServer(String uid) => _read(uid, Source.server);

  Future<PlantData> _read(String uid, Source source) async {
    final options = GetOptions(source: source);
    final account = _account(uid);
    // A revision read on both sides prevents mixing two committed versions.
    for (var attempt = 0; attempt < 5; attempt++) {
      final before = await account.get(options);
      if (source == Source.cache && !before.exists) {
        throw const CatalogueCacheMiss();
      }
      final plants = await account.collection('plants').get(options);
      final logs = await account.collection('careLogs').get(options);
      final after = await account.get(options);
      _account(uid);
      final revision = before.data()?['revision'] as int? ?? 0;
      if (revision == (after.data()?['revision'] as int? ?? 0)) {
        final data = PlantData(
          revision: revision,
          fromCache: source == Source.cache,
          plants: plants.docs.map((doc) => Plant.fromJson(doc.data())).toList(),
          logs: logs.docs.map((doc) => CareLog.fromJson(doc.data())).toList(),
        );
        if (source == Source.server) unawaited(_cleanRemovedPhotos(uid, data));
        return data;
      }
    }
    throw const CatalogueConflict();
  }

  Stream<PlantData> watch(String uid) =>
      _account(uid)
          .snapshots(includeMetadataChanges: true)
          .where((snapshot) => !snapshot.metadata.hasPendingWrites)
          .asyncMap((_) => load(uid));

  Future<void> save(String uid, PlantData data) async {
    final previous = await loadFromServer(uid);
    await saveChanges(uid, previous, data);
  }

  Future<PlantData> saveChanges(
    String uid,
    PlantData previous,
    PlantData next,
  ) async {
    _validate(next);
    final account = _account(uid);
    final changes = <String, Map<String, dynamic>?>{};
    _diff(
      'plants',
      previous.plants.map((p) => p.toJson()),
      next.plants.map((p) => p.toJson()),
      changes,
    );
    _diff(
      'careLogs',
      previous.logs.map((l) => l.toJson()),
      next.logs.map((l) => l.toJson()),
      changes,
    );
    if (changes.isEmpty) return previous;
    final nextPhotos = next.plants.map((p) => p.photo).toSet();
    final removedPhotos = previous.plants
        .map((p) => p.photo)
        .whereType<String>()
        .where(
          (path) => !path.startsWith('assets/') && !nextPhotos.contains(path),
        )
        .toSet();
    await db.runTransaction((transaction) async {
      final snapshot = await transaction.get(account);
      final revision = snapshot.data()?['revision'] as int? ?? 0;
      if (revision != previous.revision) throw const CatalogueConflict();
      _account(uid);
      for (final change in changes.entries) {
        final ref = account
            .collection(change.key.split('/').first)
            .doc(change.key.split('/').last);
        if (change.value == null) {
          transaction.delete(ref);
        } else {
          transaction.set(ref, change.value!);
        }
      }
      for (final path in removedPhotos) {
        final id = base64Url.encode(utf8.encode(path)).replaceAll('=', '');
        transaction.set(account.collection('migrations').doc('photo-$id'), {
          'kind': 'photoCleanup',
          'path': path,
        });
      }
      transaction.set(account, {
        'revision': revision + 1,
      }, SetOptions(merge: true));
    });
    final saved = PlantData(
      revision: previous.revision + 1,
      plants: next.plants,
      logs: next.logs,
    );
    await _cleanRemovedPhotos(uid, saved);
    return saved;
  }

  Future<void> _cleanRemovedPhotos(String uid, PlantData data) async {
    try {
      final jobs = await _account(uid)
          .collection('migrations')
          .where('kind', isEqualTo: 'photoCleanup')
          .get();
      final active = data.plants.map((plant) => plant.photo).toSet();
      for (final job in jobs.docs) {
        final path = job.data()['path'] as String;
        if (!active.contains(path)) await photos.delete(uid, path);
        await job.reference.delete();
      }
    } catch (_) {
      // The persisted job is retried on the next load or write.
    }
  }

  void _diff(
    String collection,
    Iterable<Map<String, dynamic>> previous,
    Iterable<Map<String, dynamic>> next,
    Map<String, Map<String, dynamic>?> changes,
  ) {
    final old = {for (final item in previous) item['id'] as String: item};
    final current = {for (final item in next) item['id'] as String: item};
    for (final id in old.keys) {
      if (!current.containsKey(id)) changes['$collection/$id'] = null;
    }
    for (final entry in current.entries) {
      if (!mapEquals(old[entry.key], entry.value)) {
        changes['$collection/${entry.key}'] = entry.value;
      }
    }
  }

  void _validate(PlantData data) {
    final ids = data.plants.map((p) => p.id).toSet();
    final completedDays = <String>{};
    for (final p in data.plants) {
      if (p.name.trim().isEmpty ||
          p.species.trim().isEmpty ||
          p.interval < 1 ||
          p.interval > 365) {
        throw const FormatException('Invalid plant.');
      }
    }
    for (final log in data.logs) {
      if (!ids.contains(log.plantId)) {
        throw const FormatException('Watering must belong to a plant.');
      }
      final key = jsonEncode([log.plantId, day(log.date).toIso8601String()]);
      if (log.completed && !completedDays.add(key)) {
        throw const FormatException('Watering already completed for this day.');
      }
    }
  }

  Future<String> importPhoto(String uid, String path) => photos.upload(
    uid,
    path,
    objectId: 'photo-${db.collection('photoIds').doc().id}',
  );

  Future<void> discardPhoto(String uid, String path) =>
      photos.delete(uid, path);

  Future<String> photoPath(String uid, String name) => photos.url(uid, name);
}
