import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sprout/app.dart';
import 'package:sprout/features/plants/domain/plant.dart';

import 'support/fake_auth_repository.dart';
import 'support/memory_plant_store.dart';
import 'widget_test.dart' show tap;

Finder input(String hint) => find.byWidgetPredicate(
  (w) => w is TextField && w.decoration?.hintText == hint,
);
void main() {
  testWidgets('Create edit water plan delete and restore empty catalogue', (
    tester,
  ) async {
    final auth = FakeAuthRepository();
    auth.publish(auth.testUser);
    final store = MemoryPlantStore();
    addTearDown(auth.dispose);
    tester.view.physicalSize = const Size(402, 874);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(SproutApp(auth: auth, plantStore: store));
    await tester.pumpAndSettle();
    expect(find.text('Your garden starts here'), findsOneWidget);
    await tap(tester, find.byKey(const ValueKey('add-plant')));
    await tap(tester, find.text('Save Plant'));
    expect(find.text('Enter plant name.'), findsOneWidget);
    await tester.enterText(input('e.g. Fiddle Leaf Fig'), 'Fern');
    await tester.enterText(input('e.g. Ficus lyrata'), 'Boston');
    await tap(tester, find.byKey(const ValueKey('watering-interval')));
    final picker = tester.widget<CupertinoPicker>(find.byType(CupertinoPicker));
    picker.scrollController!.jumpToItem(2);
    await tester.pumpAndSettle();
    await tap(tester, find.byKey(const ValueKey('picker-done')));
    await tap(tester, find.text('Save Plant'));
    expect(store.data[auth.testUser.uid]!.plants.single.interval, 3);
    expect(find.text('You have 1 plant to water today'), findsOneWidget);
    final plant = store.data[auth.testUser.uid]!.plants.single;
    await tap(tester, find.byKey(ValueKey('plant-${plant.id}')));
    expect(find.text('Care History'), findsOneWidget);
    await tap(tester, find.text('Log Watering'));
    expect(find.text('✓ Watered — Undo'), findsOneWidget);
    await tester.pump(const Duration(seconds: 15));
    await tester.pumpAndSettle();
    expect(find.text('Watered Today'), findsOneWidget);
    await tap(tester, find.byTooltip('Plan Watering'));
    await tap(tester, find.text('Save Watering'));
    await tap(tester, find.text('Planned Watering'));
    await tap(tester, find.text('Delete Watering'));
    await tap(tester, find.text('Delete'));
    expect(find.text('Planned Watering'), findsNothing);
    await tap(tester, find.byTooltip('Edit Plant'));
    await tester.enterText(input('e.g. Fiddle Leaf Fig'), 'New Fern');
    await tap(tester, find.text('Save Changes'));
    expect(find.text('New Fern'), findsOneWidget);
    await tap(tester, find.byTooltip('Edit Plant'));
    await tap(tester, find.text('Delete Plant'));
    await tap(tester, find.text('Delete'));
    expect(find.text('Your garden starts here'), findsOneWidget);
    expect(store.data[auth.testUser.uid]!.logs, isEmpty);
    expect(tester.takeException(), isNull);
  });
  testWidgets(
    'Long catalogue scrolls and account switch removes all previous data',
    (tester) async {
      final auth = FakeAuthRepository();
      auth.publish(auth.testUser);
      final store = MemoryPlantStore();
      store.data[auth.testUser.uid] = PlantData(
        plants: List.generate(
          20,
          (i) => Plant(
            id: '$i',
            name: 'Plant $i',
            species: 'Species',
            interval: 7,
            created: DateTime(2030),
          ),
        ),
      );
      addTearDown(auth.dispose);
      await tester.pumpWidget(SproutApp(auth: auth, plantStore: store));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('plant-19')),
        350,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Plant 19'), findsOneWidget);
      await auth.signOut();
      await tester.pumpAndSettle();
      expect(find.text('Plant 19'), findsNothing);
      expect(store.data[auth.testUser.uid]!.plants.length, 20);
      expect(tester.takeException(), isNull);
    },
  );
  for (final size in [const Size(390, 844), const Size(320, 568)]) {
    testWidgets('Plant form and photo choices fit $size with keyboard', (
      tester,
    ) async {
      final auth = FakeAuthRepository();
      auth.publish(auth.testUser);
      addTearDown(auth.dispose);
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        SproutApp(auth: auth, plantStore: MemoryPlantStore()),
      );
      await tester.pumpAndSettle();
      await tap(tester, find.byKey(const ValueKey('add-plant')));
      tester.view.viewInsets = const FakeViewPadding(bottom: 260);
      await tester.pumpAndSettle();
      await tap(tester, find.text('Save Plant'));
      expect(tester.takeException(), isNull);
      tester.view.viewInsets = const FakeViewPadding();
      await tester.pumpAndSettle();
      await tap(tester, find.text('Upload Plant Photo'));
      expect(tester.takeException(), isNull);
      await tap(tester, find.bySemanticsLabel('pothos'));
      expect(tester.takeException(), isNull);
    });
  }
}
