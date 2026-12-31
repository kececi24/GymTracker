import 'dart:async';

import 'package:flutter/widgets.dart';

/// Root-navigator modals otherwise outlive the authenticated screen that
/// opened them. Remove only this Studio's routes, never the next user's route.
class StudioRouteOwner {
  final _routes = <ModalRoute<dynamic>>{};
  bool _active = true;

  bool get active => _active;

  Widget guard(BuildContext context, Widget child) {
    final route = ModalRoute.of(context);
    if (route == null) return const SizedBox.shrink();
    if (!_active) {
      _removeAfterFrame([route]);
      return const SizedBox.shrink();
    }
    if (_routes.add(route)) {
      unawaited(route.popped.then<void>((_) => _routes.remove(route)));
    }
    return child;
  }

  void dispose() {
    _active = false;
    _removeAfterFrame(_routes.toList().reversed);
    _routes.clear();
  }

  void _removeAfterFrame(Iterable<ModalRoute<dynamic>> routes) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      for (final route in routes) {
        final navigator = route.navigator;
        if (navigator != null && navigator.mounted && route.isActive) {
          navigator.removeRoute(route);
        }
      }
    });
  }
}
