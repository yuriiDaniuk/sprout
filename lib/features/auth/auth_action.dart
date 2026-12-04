import 'package:flutter/material.dart';

import '../../core/theme/sprout_theme.dart';
import '../../core/services/screen_tracking_scope.dart';
import 'state/auth_operation.dart';
import 'auth_scope.dart';

mixin AuthAction<T extends StatefulWidget> on State<T> implements RouteAware {
  String? get analyticsScreen => null;
  bool _screenTracked = false;
  RouteObserver<PageRoute<dynamic>>? _observer;
  PageRoute<dynamic>? _route;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final observer = ScreenTrackingScope.maybeOf(context);
    final route = ModalRoute.of(context);
    if (observer != _observer || route != _route) {
      _observer?.unsubscribe(this);
      _observer = observer;
      _route = route is PageRoute<dynamic> ? route : null;
      if (observer != null && _route != null) {
        observer.subscribe(this, _route!);
        return;
      }
    }
    if (observer == null && !_screenTracked) {
      _screenTracked = true;
      _trackScreen();
    }
  }

  void _trackScreen() {
    final name = analyticsScreen;
    if (name != null) {
      AuthScope.of(context).analytics.screen(name);
    }
  }

  @override
  void didPush() => _trackScreen();

  @override
  void didPopNext() => _trackScreen();

  @override
  void didPushNext() {}

  @override
  void didPop() {}

  @override
  void dispose() {
    _observer?.unsubscribe(this);
    operation.dispose();
    super.dispose();
  }

  final operation = AuthOperation();
  bool get busy => operation.busy;
  String? get actionError => operation.error;
  Future<bool> runAction(Future<void> Function() action) {
    FocusScope.of(context).unfocus();
    return operation.run(action);
  }
}

class ActionError extends StatelessWidget {
  const ActionError(this.message, {super.key});
  final String? message;
  @override
  Widget build(BuildContext context) => message == null
      ? const SizedBox.shrink()
      : Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: Semantics(
            liveRegion: true,
            child: Text(
              message!,
              style: sproutText(14, color: const Color(0xFFB3261E)),
            ),
          ),
        );
}
