import 'package:flutter_test/flutter_test.dart';
import 'package:sprout/features/plants/data/firestore_plant_store.dart';
import 'package:sprout/features/plants/domain/plant.dart';

class MemoryPlantStore extends Fake implements FirestorePlantStore {
  final data = <String, PlantData>{};
  bool fail = false;
  @override
  Stream<PlantData> watch(String uid) => const Stream.empty();
  @override
  Future<void> discardPhoto(String uid, String path) async {}
  @override
  Future<PlantData> saveChanges(
    String uid,
    PlantData previous,
    PlantData next,
  ) async {
    final result = PlantData(
      revision: previous.revision + 1,
      plants: next.plants,
      logs: next.logs,
    );
    await save(uid, result);
    return result;
  }

  @override
  Future<PlantData> load(String uid) async {
    if (fail) throw Exception('Read failed');
    return data[uid] ?? const PlantData();
  }

  @override
  Future<void> save(String uid, PlantData value) async {
    if (fail) throw Exception('Write failed');
    data[uid] = value;
  }

  @override
  Future<String> photoPath(String uid, String name) async =>
      '/unused/$uid/$name';
  @override
  Future<String> importPhoto(String uid, String path) async => 'test.png';
}
