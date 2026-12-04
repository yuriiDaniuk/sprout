import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/sprout_theme.dart';
import '../../../core/widgets/sprout_icon.dart';
import '../../../core/widgets/sprout_button.dart';
import '../state/plants_model.dart';
import 'plant_form_screen.dart';
import 'plant_photo.dart';
import 'care_form_screen.dart';

class PlantDetailScreen extends StatelessWidget {
  const PlantDetailScreen({super.key, required this.id});
  final String id;
  @override
  Widget build(BuildContext context) {
    final model = context.watch<PlantsModel>();
    final plant = model.plant(id);
    if (plant == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Plant removed')),
        body: const Center(
          child: Text('This plant is no longer in your catalogue.'),
        ),
      );
    }
    final logs = model.history(id);
    return Scaffold(
      backgroundColor: SproutColors.home,
      body: SafeArea(
        child: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: Stack(
                children: [
                  PlantPhoto(
                    photo: plant.photo == 'assets/images/monstera.png'
                        ? 'assets/images/monstera-detail.png'
                        : plant.photo,
                    height: 377,
                  ),
                  const Positioned.fill(
                    child: IgnorePointer(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topRight,
                            end: Alignment.bottomLeft,
                            colors: [
                              Colors.transparent,
                              Colors.transparent,
                              Colors.white,
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        IconButton.filledTonal(
                          tooltip: 'Back',
                          style: IconButton.styleFrom(
                            backgroundColor: Colors.white.withValues(alpha: .7),
                          ),
                          onPressed: () => Navigator.pop(context),
                          icon: const Icon(Icons.chevron_left),
                        ),
                        IconButton.filledTonal(
                          tooltip: 'Edit Plant',
                          style: IconButton.styleFrom(
                            backgroundColor: Colors.white,
                            side: const BorderSide(
                              color: SproutColors.green,
                              width: 2,
                            ),
                          ),
                          onPressed: model.busy
                              ? null
                              : () async {
                                  await Navigator.push(
                                    context,
                                    CupertinoPageRoute<void>(
                                      builder: (_) =>
                                          PlantFormScreen(plant: plant),
                                    ),
                                  );
                                  if (context.mounted &&
                                      model.plant(id) == null) {
                                    Navigator.pop(context);
                                  }
                                },
                          icon: const Icon(Icons.edit_outlined),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
              sliver: SliverToBoxAdapter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      plant.name,
                      style: sproutText(32, weight: FontWeight.w700),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      plant.species,
                      style: sproutText(15, color: SproutColors.profileMuted),
                    ),
                    const SizedBox(height: 24),
                    if (plant.rules.isNotEmpty) ...[
                      Text(
                        plant.rules,
                        style: sproutText(16, color: SproutColors.muted),
                      ),
                      const SizedBox(height: 24),
                    ],
                    Text(
                      'Every ${plant.interval} days',
                      style: sproutText(
                        16,
                        weight: FontWeight.w600,
                        color: SproutColors.muted,
                      ),
                    ),
                    Text(
                      'Next watering: ${careDate(model.nextWatering(plant))}',
                      style: sproutText(13, color: SproutColors.muted),
                    ),
                    const SizedBox(height: 20),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Care History',
                            style: sproutText(18, weight: FontWeight.w700),
                          ),
                        ),
                        IconButton(
                          tooltip: 'Plan Watering',
                          onPressed: model.busy
                              ? null
                              : () => Navigator.push(
                                  context,
                                  CupertinoPageRoute<void>(
                                    builder: (_) => CareFormScreen(plantId: id),
                                  ),
                                ),
                          icon: const Icon(Icons.add),
                        ),
                      ],
                    ),
                    if (logs.isEmpty)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 20),
                        child: Text('No watering records yet.'),
                      ),
                  ],
                ),
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              sliver: SliverList.builder(
                itemCount: logs.length,
                itemBuilder: (context, index) {
                  final log = logs[index];
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Material(
                      color: SproutColors.softGreen,
                      borderRadius: BorderRadius.circular(16),
                      child: ListTile(
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                        leading: const SproutIcon('plant-droplets'),
                        title: Text(
                          log.completed ? 'Watered' : 'Planned Watering',
                        ),
                        subtitle: Text(careDate(log.date)),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: model.busy
                            ? null
                            : () => Navigator.push(
                                context,
                                CupertinoPageRoute<void>(
                                  builder: (_) =>
                                      CareFormScreen(plantId: id, log: log),
                                ),
                              ),
                      ),
                    ),
                  );
                },
              ),
            ),
            const SliverToBoxAdapter(child: SizedBox(height: 24)),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 12, 24, 16),
          child: SproutButton(
            label: model.canUndoWatering(id)
                ? '✓ Watered — Undo'
                : model.wateredToday(plant)
                ? 'Watered Today'
                : 'Log Watering',
            loading: model.busy,
            onPressed: model.wateredToday(plant) && !model.canUndoWatering(id)
                ? null
                : () async {
                    final saved = model.canUndoWatering(id)
                        ? await model.undoWatering(id)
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
          ),
        ),
      ),
    );
  }
}
