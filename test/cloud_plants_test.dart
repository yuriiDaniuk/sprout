import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';

import 'package:sprout/features/plants/data/migrating_plant_store.dart';
import 'package:sprout/features/plants/data/plant_store.dart';

import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sprout/features/plants/data/firestore_plant_store.dart';
import 'package:sprout/features/plants/data/photo_repository.dart';
import 'package:sprout/features/plants/domain/plant.dart';

class TestPhotos implements PhotoRepository {
  final objects = <String>{};
  bool fail = false;
  @override
  Future<String> upload(
    String uid,
    String path, {
    required String objectId,
  }) async {
    if (fail) throw StateError('Offline');
    await File(path).readAsBytes();
    final name = '$uid/$objectId.png';
    objects.add(name);
    return name;
  }

  @override
  Future<String> url(String uid, String objectPath) async {
    if (!objects.contains(objectPath)) throw StateError('Missing photo');
    return 'https://example.com/$objectPath';
  }

  @override
  Future<void> delete(String uid, String objectPath) async {
    objects.remove(objectPath);
  }
}

class OfflineStore extends FirestorePlantStore {
  OfflineStore(super.db, super.auth, super.photos);

  @override
  Future<PlantData> loadFromServer(String uid) async =>
      throw FirebaseException(plugin: 'cloud_firestore', code: 'unavailable');
}

void main() {
  late FakeFirebaseFirestore db;
  late MockFirebaseAuth auth;
  late TestPhotos photos;
  late FirestorePlantStore store;
  Plant plant(String id, {String name = 'Plant', String? photo}) => Plant(
    id: id,
    name: name,
    species: 'Species',
    interval: 7,
    created: DateTime(2026, 11, 24),
    photo: photo,
  );
  setUp(() {
    db = FakeFirebaseFirestore();
    auth = MockFirebaseAuth(mockUser: MockUser(uid: 'a'), signedIn: true);
    photos = TestPhotos();
    store = FirestorePlantStore(db, auth, photos);
  });

  test(
    'Unavailable server displays only the signed-in catalogue from cache',
    () async {
      final offline = OfflineStore(db, auth, photos);
      await expectLater(offline.load('a'), throwsA(isA<CatalogueCacheMiss>()));
      await store.save('a', PlantData(plants: [plant('fern')]));
      final cached = await offline.load('a');
      expect(cached.plants.single.id, 'fern');
      expect(cached.fromCache, isTrue);
      await expectLater(offline.load('other'), throwsStateError);
      expect((await store.load('a')).fromCache, isFalse);
    },
  );

  test(
    'Stale device cannot erase another device records; retry uses latest',
    () async {
      final first = await store.load('a');
      final other = await store.load('a');
      await store.saveChanges('a', first, PlantData(plants: [plant('one')]));
      await expectLater(
        store.saveChanges('a', other, PlantData(plants: [plant('two')])),
        throwsA(isA<CatalogueConflict>()),
      );
      final latest = await store.load('a');
      await store.saveChanges(
        'a',
        latest,
        PlantData(plants: [...latest.plants, plant('two')]),
      );
      expect((await store.load('a')).plants.map((p) => p.id), ['one', 'two']);
    },
  );

  test(
    'Watering duplicate is rejected and plant deletion removes its logs',
    () async {
      final before = await store.load('a');
      final log = CareLog(
        id: 'log',
        plantId: 'one',
        date: DateTime(2026, 11, 24),
        completed: true,
      );
      final saved = await store.saveChanges(
        'a',
        before,
        PlantData(plants: [plant('one')], logs: [log]),
      );
      await expectLater(
        store.saveChanges(
          'a',
          saved,
          PlantData(
            plants: saved.plants,
            logs: [
              log,
              CareLog(
                id: 'duplicate',
                plantId: 'one',
                date: log.date,
                completed: true,
              ),
            ],
          ),
        ),
        throwsFormatException,
      );
      await store.saveChanges('a', saved, const PlantData());
      expect((await store.load('a')).logs, isEmpty);
    },
  );

  test(
    'Repository rejects another UID and stream receives committed changes',
    () async {
      await expectLater(store.load('b'), throwsStateError);
      final updated = store
          .watch('a')
          .firstWhere((data) => data.plants.isNotEmpty);
      await store.saveChanges(
        'a',
        await store.load('a'),
        PlantData(plants: [plant('one')]),
      );
      expect((await updated).plants.single.id, 'one');
    },
  );

  test('Removing a plant cleans its unreferenced cloud photograph', () async {
    photos.objects.add('a/photo.png');
    final before = await store.load('a');
    final saved = await store.saveChanges(
      'a',
      before,
      PlantData(plants: [plant('photo', photo: 'a/photo.png')]),
    );
    await store.saveChanges('a', saved, const PlantData());
    expect(photos.objects, isEmpty);
  });

  test(
    'Migration preserves originals on failure and resumes once per dataset',
    () async {
      final dir = await Directory.systemTemp.createTemp('sprout-migration');
      addTearDown(() => dir.delete(recursive: true));
      final local = FilePlantStore(root: dir);
      final original = PlantData(plants: [plant('old', photo: 'old.png')]);
      await local.save('a', original);
      final photo = File(await local.photoPath('a', 'old.png'));
      await photo.parent.create(recursive: true);
      await photo.writeAsBytes([1, 2, 3]);
      final migrating = MigratingPlantStore(db, auth, photos, local);
      photos.fail = true;
      await expectLater(migrating.load('a'), throwsStateError);
      expect((await local.load('a')).plants.single.id, 'old');
      expect(await photo.exists(), isTrue);
      photos.fail = false;
      final saved = await migrating.load('a');
      expect(saved.plants.single.id, 'old');
      expect(await photo.exists(), isFalse);
      expect((await local.load('a')).plants, isEmpty);
      // A second device has the same old backup after this plant was edited.
      await store.save(
        'a',
        PlantData(
          plants: [
            plant('old', name: 'Edited', photo: saved.plants.single.photo),
          ],
        ),
      );
      await local.save('a', original);
      await photo.parent.create(recursive: true);
      await photo.writeAsBytes([1, 2, 3]);
      final restarted = await MigratingPlantStore(
        db,
        auth,
        photos,
        local,
      ).load('a');
      expect(restarted.plants.single.name, 'Edited');
      expect((await db.collection('users/a/migrations').get()).docs.length, 1);
    },
  );
}
