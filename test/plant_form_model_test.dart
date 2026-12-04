import 'package:flutter_test/flutter_test.dart';
import 'package:sprout/features/plants/state/plant_form_model.dart';
import 'package:sprout/features/plants/state/plants_model.dart';

import 'support/memory_plant_store.dart';

void main() {
  late MemoryPlantStore store;
  late PlantsModel plants;
  late DateTime now;

  setUp(() async {
    store = MemoryPlantStore();
    now = DateTime(2026, 11, 24, 12);
    plants = PlantsModel(store, 'user', clock: () => now);
    await plants.load();
  });

  tearDown(() => plants.dispose());

  test(
    'Create trims fields and editing preserves identity and creation day',
    () async {
      final create = PlantFormModel(plants);
      addTearDown(create.dispose);
      expect(
        await create.save(
          name: ' Monstera ',
          species: ' Deliciosa ',
          interval: 7,
          rules: ' Shade ',
        ),
        isTrue,
      );
      final original = plants.plants.single;
      expect(original.name, 'Monstera');
      expect(original.rules, 'Shade');
      expect(original.created, DateTime(2026, 11, 24));
      now = DateTime(2026, 12, 1);
      final edit = PlantFormModel(plants, plantId: original.id);
      addTearDown(edit.dispose);
      expect(
        await edit.save(
          name: 'Updated',
          species: original.species,
          interval: 3,
          rules: '',
        ),
        isTrue,
      );
      expect(plants.plants.single.id, original.id);
      expect(plants.plants.single.created, original.created);
      expect(plants.plants.single.name, 'Updated');
    },
  );

  test(
    'Failed save publishes error and allows retry without duplicate plants',
    () async {
      final form = PlantFormModel(plants);
      addTearDown(form.dispose);
      final states = <bool>[];
      form.addListener(() => states.add(form.busy));
      store.fail = true;
      expect(
        await form.save(
          name: 'Plant',
          species: 'Species',
          interval: 7,
          rules: '',
        ),
        isFalse,
      );
      expect(form.error, isNotNull);
      expect(form.busy, isFalse);
      expect(plants.plants, isEmpty);
      store.fail = false;
      expect(
        await form.save(
          name: 'Plant',
          species: 'Species',
          interval: 7,
          rules: '',
        ),
        isTrue,
      );
      expect(form.error, isNull);
      expect(plants.plants, hasLength(1));
      expect(states, [true, false, true, false]);
    },
  );

  test(
    'Gallery error retains previous photo and successful retry replaces it',
    () async {
      final form = PlantFormModel(plants, photo: 'original.png');
      addTearDown(form.dispose);
      expect(
        await form.chooseGalleryPhoto(() async => throw Exception('Access')),
        isFalse,
      );
      expect(form.photo, 'original.png');
      expect(form.error, isNotNull);
      expect(await form.chooseGalleryPhoto(() async => '/picked.png'), isTrue);
      expect(form.photo, 'test.png');
      expect(form.error, isNull);
      expect(await form.chooseGalleryPhoto(() async => null), isTrue);
      expect(form.photo, 'test.png');
    },
  );

  test('Editing an absent plant does not recreate it', () async {
    final form = PlantFormModel(plants, plantId: 'removed');
    addTearDown(form.dispose);
    expect(
      await form.save(
        name: 'Plant',
        species: 'Species',
        interval: 7,
        rules: '',
      ),
      isFalse,
    );
    expect(plants.plants, isEmpty);
  });
}
