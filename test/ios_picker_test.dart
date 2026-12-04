import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:sprout/core/widgets/ios_picker_sheet.dart';
import 'package:sprout/features/plants/domain/plant.dart';
import 'package:sprout/features/plants/presentation/care_form_screen.dart';
import 'package:sprout/features/plants/state/plants_model.dart';

import 'support/memory_plant_store.dart';

void main() {
  testWidgets(
    'Interval wheel starts at current value; Cancel discards; Done accepts both boundaries',
    (tester) async {
      int? result;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () async {
                  result = await pickWateringInterval(context, 7);
                },
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      var picker = tester.widget<CupertinoPicker>(find.byType(CupertinoPicker));
      expect(picker.scrollController!.selectedItem, 6);
      picker.scrollController!.jumpToItem(100);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('picker-cancel')));
      await tester.pumpAndSettle();
      expect(result, isNull);
      for (final index in [0, 364]) {
        await tester.tap(find.text('Open'));
        await tester.pumpAndSettle();
        picker = tester.widget<CupertinoPicker>(find.byType(CupertinoPicker));
        picker.scrollController!.jumpToItem(index);
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('picker-done')));
        await tester.pumpAndSettle();
        expect(result, index + 1);
      }
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Date wheel drafts are cancelled or committed; Cupertino status retains future-date validation',
    (tester) async {
      final model = PlantsModel(
        MemoryPlantStore(),
        'user',
        clock: () => DateTime(2026, 11, 7),
      );
      await model.load();
      await model.savePlant(
        Plant(
          id: 'p',
          name: 'Fern',
          species: 'Boston',
          interval: 7,
          created: DateTime(2026, 11, 7),
        ),
      );
      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: model,
          child: const MaterialApp(home: CareFormScreen(plantId: 'p')),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(CupertinoSwitch), findsOneWidget);
      Future<void> chooseDate(String button) async {
        await tester.tap(find.byKey(const ValueKey('watering-date')));
        await tester.pumpAndSettle();
        expect(find.byType(CalendarDatePicker), findsNothing);
        final picker = tester.widget<CupertinoDatePicker>(
          find.byType(CupertinoDatePicker),
        );
        expect(picker.initialDateTime, DateTime(2026, 11, 7));
        picker.onDateTimeChanged(DateTime(2026, 11, 8));
        await tester.tap(find.byKey(ValueKey(button)));
        await tester.pumpAndSettle();
      }

      await chooseDate('picker-cancel');
      expect(find.text('07.11.2026'), findsOneWidget);
      await chooseDate('picker-done');
      expect(find.text('08.11.2026'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('watering-completed')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save Watering'));
      await tester.pumpAndSettle();
      expect(
        find.text('A completed watering cannot be in the future.'),
        findsOneWidget,
      );
      expect(model.logs, isEmpty);
      await tester.pumpWidget(const SizedBox.shrink());
      model.dispose();
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('Picker toolbar and wheels fit a narrow screen', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 568);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: Column(
              children: [
                TextButton(
                  onPressed: () =>
                      pickWateringDate(context, DateTime(2026, 11, 7)),
                  child: const Text('Date'),
                ),
                TextButton(
                  onPressed: () => pickWateringInterval(context, 365),
                  child: const Text('Interval'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    for (final title in ['Date', 'Interval']) {
      await tester.tap(find.text(title));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.tap(find.byKey(const ValueKey('picker-cancel')));
      await tester.pumpAndSettle();
    }
  });
}
