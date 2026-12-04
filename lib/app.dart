import 'package:provider/provider.dart';

import 'features/plants/data/firestore_plant_store.dart';

import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';

import 'core/theme/sprout_theme.dart';
import 'features/auth/auth_gate.dart';
import 'features/auth/auth_scope.dart';
import 'features/auth/data/auth_repository.dart';
import 'core/services/analytics_service.dart';

class SproutApp extends StatelessWidget {
  const SproutApp({
    super.key,
    required this.auth,
    this.analytics = const AnalyticsService(),
    required this.plantStore,
  });
  final AuthRepository auth;
  final FirestorePlantStore plantStore;
  final AnalyticsService analytics;

  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
    value: SystemUiOverlayStyle.dark,
    child: MaterialApp(
      title: 'Sprout',
      debugShowCheckedModeBanner: false,
      scrollBehavior: const MaterialScrollBehavior().copyWith(
        dragDevices: {
          PointerDeviceKind.touch,
          PointerDeviceKind.mouse,
          PointerDeviceKind.trackpad,
          PointerDeviceKind.stylus,
          PointerDeviceKind.invertedStylus,
        },
      ),
      theme: SproutTheme.light,
      home: MultiProvider(
        providers: [
          ChangeNotifierProvider<AuthRepository>.value(value: auth),
          Provider<FirestorePlantStore>.value(value: plantStore),
        ],
        child: AuthScope(
          repository: auth,
          analytics: analytics,
          child: const AuthGate(),
        ),
      ),
    ),
  );
}
