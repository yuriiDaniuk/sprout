import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/sprout_theme.dart';
import '../state/plants_model.dart';

const plantPhotos = [
  'assets/images/monstera.png',
  'assets/images/snake-plant.png',
  'assets/images/fiddle-leaf.png',
  'assets/images/pothos.png',
];

class PlantPhoto extends StatelessWidget {
  const PlantPhoto({super.key, required this.photo, this.height = 200});
  final String? photo;
  final double height;
  Widget get fallback => ColoredBox(
    color: SproutColors.softGreen,
    child: Center(
      child: Icon(
        Icons.local_florist_outlined,
        size: 48,
        color: SproutColors.green,
      ),
    ),
  );
  @override
  Widget build(BuildContext context) {
    final source = photo;
    return SizedBox(
      height: height,
      width: double.infinity,
      child: source == null
          ? fallback
          : source.startsWith('assets/')
          ? Image.asset(
              source,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => fallback,
            )
          : FutureBuilder<String>(
              future: context.read<PlantsModel>().store.photoPath(
                context.read<PlantsModel>().uid,
                source,
              ),
              builder: (context, snapshot) {
                final path = snapshot.data;
                if (path == null) return fallback;
                if (path.startsWith('https://')) {
                  return Image.network(
                    path,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => fallback,
                  );
                }
                return fallback;
              },
            ),
    );
  }
}
