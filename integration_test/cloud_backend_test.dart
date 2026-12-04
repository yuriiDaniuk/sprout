import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:sprout/core/services/cloud_plant_services.dart';
import 'package:sprout/features/plants/data/firestore_plant_store.dart';
import 'package:sprout/features/plants/data/photo_repository.dart';
import 'package:supabase/supabase.dart';
import 'package:sprout/features/plants/domain/plant.dart';
import 'package:sprout/firebase_options.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('Live cloud saving, photo isolation and conflict protection', (
    tester,
  ) async {
    await tester.runAsync(() async {
      final suffix = DateTime.now().microsecondsSinceEpoch;
      final app = await Firebase.initializeApp(
        name: 'cloud-test-$suffix',
        options: DefaultFirebaseOptions.currentPlatform,
      );
      final auth = FirebaseAuth.instanceFor(app: app);
      final db = FirebaseFirestore.instanceFor(app: app);
      final photoRepository = createCloudPhotoRepository(auth);
      final store = FirestorePlantStore(db, auth, photoRepository);
      final random = Random.secure();
      String password() =>
          'Aa1!${List.generate(24, (_) => random.nextInt(36).toRadixString(36)).join()}';
      final aPassword = password();
      final bPassword = password();
      final aEmail = 'sprout-lab6-a-$suffix@example.com';
      final bEmail = 'sprout-lab6-b-$suffix@example.com';
      String? owner;
      String? other;
      final directory = await Directory.systemTemp.createTemp('sprout-live');
      try {
        owner = (await auth.createUserWithEmailAndPassword(
          email: aEmail,
          password: aPassword,
        )).user!.uid;
        final imagePath = '${directory.path}/sample.png';
        await File(imagePath).parent.create(recursive: true);
        await File(imagePath).writeAsBytes(
          base64Decode(
            'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+jRZkAAAAASUVORK5CYII=',
          ),
        );
        final uploaded = await store.importPhoto(owner, imagePath);
        await store.save(
          owner,
          PlantData(
            plants: [
              Plant(
                id: 'migration-test',
                name: 'Cloud verification',
                species: 'Test',
                interval: 7,
                created: DateTime(2026, 11, 24),
                photo: uploaded,
              ),
            ],
            logs: [
              CareLog(
                id: 'watering-test',
                plantId: 'migration-test',
                date: DateTime(2026, 11, 24),
                completed: true,
              ),
            ],
          ),
        );
        final transferred = await store.load(owner);
        expect(transferred.plants.single.name, 'Cloud verification');
        expect(transferred.logs, hasLength(1));
        final photo = transferred.plants.single.photo!;
        final url = await photoRepository.url(owner, photo);
        final http = HttpClient();
        try {
          final response = await (await http.getUrl(Uri.parse(url))).close();
          expect(response.statusCode, 200);
          await response.drain<void>();
        } finally {
          http.close(force: true);
        }
        final received = store
            .watch(owner)
            .firstWhere(
              (data) => data.plants.any((plant) => plant.name == 'Updated'),
            );
        final stale = await store.load(owner);
        await store.saveChanges(
          owner,
          transferred,
          PlantData(
            plants: [
              Plant(
                id: 'migration-test',
                name: 'Updated',
                species: 'Test',
                interval: 3,
                created: transferred.plants.single.created,
                photo: photo,
              ),
            ],
            logs: transferred.logs,
          ),
        );
        expect((await received).plants.single.name, 'Updated');
        await expectLater(
          store.saveChanges(owner, stale, const PlantData()),
          throwsA(isA<CatalogueConflict>()),
        );
        other = (await auth.createUserWithEmailAndPassword(
          email: bEmail,
          password: bPassword,
        )).user!.uid;
        await expectLater(
          db.collection('users').doc(owner).collection('plants').get(),
          throwsA(isA<FirebaseException>()),
        );
        await expectLater(photoRepository.url(other, photo), throwsStateError);
        // Bypass local checks to verify the deployed storage policy itself.
        final direct =
            createCloudPhotoRepository(auth) as SupabasePhotoRepository;
        await expectLater(
          direct.client.storage
              .from(SupabasePhotoRepository.bucket)
              .createSignedUrl(photo, 60),
          throwsA(isA<StorageException>()),
        );
        await auth.currentUser!.delete();
        other = null;
        await auth.signInWithEmailAndPassword(
          email: aEmail,
          password: aPassword,
        );
        final latest = await store.load(owner);
        await store.saveChanges(owner, latest, const PlantData());
        expect((await store.load(owner)).plants, isEmpty);
        expect((await store.load(owner)).logs, isEmpty);
      } finally {
        // Cleanup is restricted to the accounts and records created by this test.
        if (other != null && auth.currentUser?.uid == other) {
          await auth.currentUser!.delete();
        }
        if (owner != null) {
          if (auth.currentUser?.uid != owner) {
            await auth.signInWithEmailAndPassword(
              email: aEmail,
              password: aPassword,
            );
          }
          final account = db.collection('users').doc(owner);
          for (final name in ['plants', 'careLogs', 'migrations']) {
            for (final doc in (await account.collection(name).get()).docs) {
              await doc.reference.delete();
            }
          }
          await auth.currentUser!.delete();
        }
        await directory.delete(recursive: true);
        await db.terminate();
        await app.delete();
      }
    });
  }, timeout: const Timeout(Duration(minutes: 5)));
}
