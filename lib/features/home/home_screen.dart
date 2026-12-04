import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/sprout_theme.dart';
import '../../core/widgets/sprout_icon.dart';
import '../session/app_user.dart';
import '../plants/domain/plant.dart';
import '../plants/state/plants_model.dart';
import '../plants/presentation/plant_form_screen.dart';
import '../plants/presentation/plant_detail_screen.dart';
import '../plants/presentation/plant_photo.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key, required this.user});
  final AppUser user;
  @override
  Widget build(BuildContext context) {
    final model = context.watch<PlantsModel>();
    final due = model.duePlants;
    final tasks = model.taskPlants;
    return CustomScrollView(
      key: const PageStorageKey('home-scroll'),
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 12),
          sliver: SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Hello, ${user.firstName}',
                  style: sproutText(28, weight: FontWeight.w800),
                ),
                if (model.showingCachedCatalogue)
                  const Text('Offline · Showing cached catalogue'),
                const SizedBox(height: 4),
                Text(
                  'You have ${due.length} plant${due.length == 1 ? '' : 's'} to water today',
                  style: sproutText(15, color: SproutColors.muted),
                ),
                const SizedBox(height: 24),
                Text(
                  "Today's Task",
                  style: sproutText(18, weight: FontWeight.w700),
                ),
                const SizedBox(height: 12),
                if (model.loading)
                  const Center(child: CircularProgressIndicator())
                else if (model.error != null) ...[
                  Text(model.error!),
                  TextButton(onPressed: model.load, child: const Text('Retry')),
                ] else if (tasks.isEmpty)
                  const Text('All caught up. No plants need watering today.'),
              ],
            ),
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          sliver: SliverList.builder(
            itemCount: tasks.length,
            itemBuilder: (context, index) {
              final plant = tasks[index];
              final checked = model.canUndoWatering(plant.id);
              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: SproutColors.softGreen,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: SproutColors.border),
                  ),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 56,
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: PlantPhoto(photo: plant.photo, height: 56),
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              plant.name,
                              style: sproutText(16, weight: FontWeight.w700),
                            ),
                            Text(
                              checked
                                  ? 'Watered. Tap the checkmark to undo.'
                                  : 'Needs watering',
                              style: sproutText(13, color: SproutColors.muted),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        key: ValueKey('water-${plant.id}'),
                        tooltip: checked
                            ? 'Undo watering ${plant.name}'
                            : 'Water ${plant.name}',
                        onPressed: model.busy
                            ? null
                            : () async {
                                final saved = checked
                                    ? await model.undoWatering(plant.id)
                                    : await model.water(plant);
                                if (!saved && context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text(
                                        'Unable to save watering. Please retry.',
                                      ),
                                    ),
                                  );
                                }
                              },
                        icon: Icon(
                          checked
                              ? Icons.check_circle
                              : Icons.radio_button_unchecked,
                          color: SproutColors.green,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(24, 12, 24, 12),
          sliver: SliverToBoxAdapter(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'My Plants',
                  style: sproutText(18, weight: FontWeight.w700),
                ),
                if (!model.loading && model.error == null)
                  _AddPlantButton(
                    onPressed: () => Navigator.push(
                      context,
                      CupertinoPageRoute<void>(
                        builder: (_) => const PlantFormScreen(),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        if (!model.loading && model.error == null && model.plants.isEmpty)
          SliverPadding(
            padding: const EdgeInsets.all(24),
            sliver: SliverToBoxAdapter(
              child: Column(
                children: [
                  const Icon(
                    Icons.local_florist_outlined,
                    size: 56,
                    color: SproutColors.green,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Your garden starts here',
                    style: sproutText(20, weight: FontWeight.w700),
                  ),
                  const SizedBox(height: 8),
                  const Text('Tap + to add your first plant.'),
                ],
              ),
            ),
          ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
          sliver: SliverGrid.builder(
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: MediaQuery.sizeOf(context).width > 700 ? 3 : 2,
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
              mainAxisExtent:
                  250 + (MediaQuery.textScalerOf(context).scale(16) - 16) * 4,
            ),
            itemCount: model.plants.length,
            itemBuilder: (context, index) =>
                _PlantCard(plant: model.plants[index]),
          ),
        ),
      ],
    );
  }
}

class _AddPlantButton extends StatelessWidget {
  const _AddPlantButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: 'Add plant',
    child: GestureDetector(
      key: const ValueKey('add-plant'),
      behavior: HitTestBehavior.opaque,
      onTap: onPressed,
      child: SizedBox(
        width: 44,
        height: 44,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned(
              left: 6,
              top: 6,
              child: Container(
                width: 32,
                height: 32,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: Color(0x262D6A4F),
                      offset: Offset(0, 4),
                      blurRadius: 8,
                    ),
                  ],
                ),
              ),
            ),
            const Positioned(
              left: -6,
              top: -2,
              child: SproutIcon('add-background'),
            ),
            Positioned(
              left: 6,
              top: 5,
              width: 32,
              height: 32,
              child: Center(
                child: Text(
                  '+',
                  style: sproutText(
                    20,
                    weight: FontWeight.w600,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _PlantCard extends StatelessWidget {
  const _PlantCard({required this.plant});
  final Plant plant;
  @override
  Widget build(BuildContext context) => Material(
    color: Colors.white,
    clipBehavior: Clip.antiAlias,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(16),
      side: const BorderSide(color: SproutColors.border),
    ),
    child: InkWell(
      key: ValueKey('plant-${plant.id}'),
      onTap: () => Navigator.push(
        context,
        CupertinoPageRoute<void>(
          builder: (_) => PlantDetailScreen(id: plant.id),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          PlantPhoto(photo: plant.photo, height: 130),
          Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  plant.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: sproutText(15, weight: FontWeight.w700),
                ),
                Text(
                  plant.species,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: sproutText(12, color: SproutColors.muted),
                ),
                const SizedBox(height: 8),
                Text(
                  'Every ${plant.interval} days',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: sproutText(
                    12,
                    weight: FontWeight.w600,
                    color: SproutColors.muted,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}
