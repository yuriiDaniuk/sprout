import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import '../domain/plant.dart';
import 'firestore_plant_store.dart';
import 'plant_store.dart';

/// Keeps local originals until every transferred record and photo is verified.
class MigratingPlantStore extends FirestorePlantStore {
  MigratingPlantStore(super.db, super.auth, super.photos, this.legacy);

  final FilePlantStore legacy;
  final _running = <String, Future<void>>{};

  @override
  Future<PlantData> loadFromServer(String uid) async {
    final task = _running.putIfAbsent(uid, () => _migrate(uid));
    try {
      await task;
    } catch (_) {
      _running.remove(uid);
      rethrow;
    }
    return super.loadFromServer(uid);
  }

  Future<void> _migrate(String uid) async {
    if (auth.currentUser?.uid != uid) throw StateError('Account changed.');
    final account = db.collection('users').doc(uid);
    final receipt = await legacy.migrationReceipt(uid);
    if (receipt != null) {
      if (!RegExp(r'^lab5-[a-f0-9]{64}$').hasMatch(receipt)) {
        throw const FormatException('Invalid migration receipt.');
      }
      final verified = await account
          .collection('migrations')
          .doc(receipt)
          .get(const GetOptions(source: Source.server));
      if (verified.data()?['complete'] != true) {
        throw StateError('Migration verification is incomplete.');
      }
      await legacy.removeMigratedFiles(uid);
      return;
    }
    final local = await legacy.load(uid);
    if (local.plants.isEmpty && local.logs.isEmpty) return;
    final fingerprint = <String>[jsonEncode(local.toJson())];
    for (final plant in local.plants) {
      final photo = plant.photo;
      if (photo != null && !photo.startsWith('assets/')) {
        final bytes = await File(await legacy.photoPath(uid, photo))
            .readAsBytes();
        fingerprint.add(sha256.convert(bytes).toString());
      }
    }
    final digest = sha256.convert(utf8.encode(jsonEncode(fingerprint)));
    final markerId = 'lab5-$digest';
    final marker = account.collection('migrations').doc(markerId);
    final status = await marker.get(const GetOptions(source: Source.server));
    if (status.data()?['complete'] == true) {
      await legacy.recordMigration(uid, markerId);
      await legacy.removeMigratedFiles(uid);
      return;
    }
    final migrated = <Plant>[];
    for (final plant in local.plants) {
      var photo = plant.photo;
      if (photo != null && !photo.startsWith('assets/')) {
        photo = await photos.upload(
          uid,
          await legacy.photoPath(uid, photo),
          objectId:
              'legacy-${plant.id}-${sha256.convert(await File(await legacy.photoPath(uid, photo)).readAsBytes())}',
        );
      }
      migrated.add(
        Plant(
          id: plant.id,
          name: plant.name,
          species: plant.species,
          interval: plant.interval,
          created: plant.created,
          rules: plant.rules,
          photo: photo,
        ),
      );
    }
    final entries = <String, Map<String, dynamic>>{
      for (final plant in migrated) 'plants/${plant.id}': plant.toJson(),
      for (final log in local.logs) 'careLogs/${log.id}': log.toJson(),
    };
    // One record per transaction permits safe restart with arbitrarily sized data.
    for (final entry in entries.entries) {
      final ref = account
          .collection(entry.key.split('/').first)
          .doc(entry.key.split('/').last);
      await db.runTransaction((transaction) async {
        final root = await transaction.get(account);
        final existing = await transaction.get(ref);
        if (existing.exists) {
          if (!mapEquals(existing.data(), entry.value)) {
            throw StateError('A migrated record conflicts with cloud data.');
          }
          return;
        }
        transaction.set(ref, entry.value);
        transaction.set(account, {
          'revision': (root.data()?['revision'] as int? ?? 0) + 1,
        }, SetOptions(merge: true));
      });
    }
    final verified = await super.loadFromServer(uid);
    final actual = <String, Map<String, dynamic>>{
      for (final plant in verified.plants) 'plants/${plant.id}': plant.toJson(),
      for (final log in verified.logs) 'careLogs/${log.id}': log.toJson(),
    };
    for (final entry in entries.entries) {
      if (!mapEquals(actual[entry.key], entry.value)) {
        throw StateError(
          'Cloud verification failed. Local originals retained.',
        );
      }
    }
    for (final plant in migrated) {
      if (plant.photo != null && !plant.photo!.startsWith('assets/')) {
        await photos.url(uid, plant.photo!);
      }
    }
    if (auth.currentUser?.uid != uid) throw StateError('Account changed.');
    await marker.set({
      'complete': true,
      'verifiedAt': FieldValue.serverTimestamp(),
    });
    await legacy.recordMigration(uid, markerId);
    await legacy.removeMigratedFiles(uid);
  }
}
