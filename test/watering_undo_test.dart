import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:sprout/core/widgets/ios_delete_dialog.dart';
import 'package:sprout/features/home/home_screen.dart';
import 'package:sprout/features/plants/domain/plant.dart';
import 'package:sprout/features/plants/state/plants_model.dart';
import 'package:sprout/features/session/app_user.dart';

import 'support/memory_plant_store.dart';

const user = AppUser(uid: 'a', name: 'Alex', email: 'a@example.com');
Future<PlantsModel> setup(WidgetTester tester, MemoryPlantStore store) async {
  final model = PlantsModel(store, user.uid);
  await model.load();
  await model.savePlant(
    Plant(
      id: 'p',
      name: 'Fern',
      species: 'Boston',
      interval: 7,
      created: DateTime(2020),
    ),
  );
  await tester.pumpWidget(
    ChangeNotifierProvider<PlantsModel>(
      create: (_) => model,
      child: const MaterialApp(
        home: Scaffold(body: HomeScreen(user: user)),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return model;
}

void main() {
  testWidgets(
    'Checked task remains for 15 seconds then disappears, while watering stays saved',
    (tester) async {
      final store = MemoryPlantStore();
      final model = await setup(tester, store);
      await tester.tap(find.byKey(const ValueKey('water-p')));
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.check_circle), findsOneWidget);
      expect(find.text('Watered. Tap the checkmark to undo.'), findsOneWidget);
      expect(find.text('You have 0 plants to water today'), findsOneWidget);
      await tester.pump(const Duration(seconds: 14));
      expect(find.byKey(const ValueKey('water-p')), findsOneWidget);
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('water-p')), findsNothing);
      expect(model.logs.where((l) => l.completed).length, 1);
      expect(store.data[user.uid]!.logs.where((l) => l.completed).length, 1);
    },
  );

  testWidgets(
    'Unchecking restores the counter and consumed plans; failed undo can retry',
    (tester) async {
      final store = MemoryPlantStore();
      final model = await setup(tester, store);
      final today = day(model.clock());
      await model.saveLog(
        CareLog(id: 'planned', plantId: 'p', date: today, completed: false),
      );
      await tester.pumpAndSettle();
      final before = model.nextWatering(model.plants.single);
      await tester.tap(find.byKey(const ValueKey('water-p')));
      await tester.pumpAndSettle();
      store.fail = true;
      await tester.tap(find.byKey(const ValueKey('water-p')));
      await tester.pumpAndSettle();
      expect(model.wateredToday(model.plants.single), isTrue);
      expect(find.byIcon(Icons.check_circle), findsOneWidget);
      store.fail = false;
      await tester.tap(find.byKey(const ValueKey('water-p')));
      await tester.pumpAndSettle();
      expect(model.wateredToday(model.plants.single), isFalse);
      expect(model.logs.single.id, 'planned');
      expect(model.nextWatering(model.plants.single), before);
      expect(find.text('You have 1 plant to water today'), findsOneWidget);
      expect(find.byIcon(Icons.radio_button_unchecked), findsOneWidget);
      expect(store.data[user.uid]!.logs.single.completed, isFalse);
      await tester.pump(const Duration(seconds: 16));
      expect(model.duePlants.length, 1);
    },
  );

  testWidgets(
    'Delete confirmation uses native iOS actions; cancel preserves intent',
    (tester) async {
      bool? result;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () async {
                  result = await confirmDeletion(
                    context,
                    title: 'Delete Watering?',
                  );
                },
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      expect(find.byType(CupertinoAlertDialog), findsOneWidget);
      final delete = tester.widget<CupertinoDialogAction>(
        find.widgetWithText(CupertinoDialogAction, 'Delete'),
      );
      expect(delete.isDestructiveAction, isTrue);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(result, isFalse);
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();
      expect(result, isTrue);
    },
  );
}
