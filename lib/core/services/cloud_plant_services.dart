import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:supabase/supabase.dart';

import '../../features/plants/data/photo_repository.dart';
import '../../features/plants/data/firestore_plant_store.dart';
import '../../features/plants/data/migrating_plant_store.dart';
import '../../features/plants/data/plant_store.dart';

/// Publishable client configuration. Access is enforced by backend owner rules.
PhotoRepository createCloudPhotoRepository(FirebaseAuth auth) {
  final client = SupabaseClient(
    'https://biscpectalwstcqkjano.supabase.co',
    'sb_publishable_eW8IBrz2Mktov7Yhgl7DLQ_fI3NPnjh',
    accessToken: () async => auth.currentUser?.getIdToken(),
  );
  return SupabasePhotoRepository(client, auth);
}

FirestorePlantStore createCloudPlantStore() {
  final auth = FirebaseAuth.instance;
  final db = FirebaseFirestore.instance;
  db.settings = const Settings(persistenceEnabled: true);
  return MigratingPlantStore(
    db,
    auth,
    createCloudPhotoRepository(auth),
    FilePlantStore(),
  );
}
