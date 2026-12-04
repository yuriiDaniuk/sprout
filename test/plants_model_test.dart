import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:sprout/features/plants/domain/plant.dart';
import 'package:sprout/features/plants/state/plants_model.dart';

import 'support/memory_plant_store.dart';

class DelayedStore extends MemoryPlantStore {
  final completed = Completer<PlantData>();
  @override
  Future<PlantData> load(String uid) => completed.future;
}

void main() {
  late MemoryPlantStore store;
  late PlantsModel model;
  late DateTime now;
  Plant plant({int interval = 3}) => Plant(
    id: 'p',
    name: 'Monstera',
    species: 'Deliciosa',
    interval: interval,
    created: DateTime(2026, 3, 27),
  );
  setUp(() async {
    now = DateTime(2026, 3, 27);
    store = MemoryPlantStore();
    model = PlantsModel(store, 'a', clock: () => now);
    await model.load();
  });
  tearDown(() => model.dispose());
  test('Empty catalogue; create due today; no duplicate; overdue and interval edit', () async {
    expect(model.plants, isEmpty);
    await model.savePlant(plant());
    expect(model.duePlants.length, 1);
    await model.water(plant());
    await model.water(plant());
    expect(model.logs.length, 1);
    expect(model.duePlants, isEmpty);
    expect(model.nextWatering(plant()), DateTime(2026, 3, 30));
    now = DateTime(2026, 4, 2);
    expect(model.duePlants.length, 1);
    await model.water(plant());
    expect(model.nextWatering(plant()), DateTime(2026, 4, 5));
    await model.savePlant(plant(interval: 7));
    expect(model.nextWatering(model.plants.single), DateTime(2026, 4, 9));
  });
  test(
    'Planned records, completion, edit, delete recalculate due state',
    () async {
      await model.savePlant(plant());
      await model.water(plant());
      now = DateTime(2026, 3, 28);
      final log = CareLog(
        id: 'plan',
        plantId: 'p',
        date: now,
        completed: false,
      );
      await model.saveLog(log);
      expect(model.duePlants.length, 1);
      await model.saveLog(
        CareLog(id: 'plan', plantId: 'p', date: now, completed: true),
      );
      expect(model.duePlants, isEmpty);
      expect(
        await model.saveLog(
          CareLog(id: 'dupe', plantId: 'p', date: now, completed: true),
        ),
        isFalse,
      );
      expect(
        await model.saveLog(
          CareLog(
            id: 'future',
            plantId: 'p',
            date: now.add(const Duration(days: 1)),
            completed: true,
          ),
        ),
        isFalse,
      );
      await model.deleteLog('plan');
      expect(model.logs.length, 1);
      await model.deletePlant('p');
      expect(model.logs, isEmpty);
      expect(model.plants, isEmpty);
    },
  );
  test(
    'Reload and identity separation; rejected writes preserve old state',
    () async {
      await model.savePlant(plant());
      final reload = PlantsModel(store, 'a');
      await reload.load();
      expect(reload.plants.length, 1);
      reload.dispose();
      final other = PlantsModel(store, 'b');
      await other.load();
      expect(other.plants, isEmpty);
      other.dispose();
      store.fail = true;
      expect(await model.deletePlant('p'), isFalse);
      expect(model.plants.length, 1);
      store.fail = false;
      expect(await model.deletePlant('p'), isTrue);
    },
  );
  test('Read errors prevent overwriting data; retry works', () async {
    store.fail = true;
    await model.load();
    expect(model.error, isNotNull);
    expect(await model.savePlant(plant()), isFalse);
    store.fail = false;
    await model.load();
    expect(model.error, isNull);
  });
  test('Late load after disposal cannot notify the old session', () async {
    final delayed = DelayedStore();
    final old = PlantsModel(delayed, 'old');
    var notifications = 0;
    old.addListener(() => notifications++);
    final load = old.load();
    old.dispose();
    delayed.completed.complete(PlantData(plants: [plant()]));
    await load;
    expect(notifications, 1);
  });
}
