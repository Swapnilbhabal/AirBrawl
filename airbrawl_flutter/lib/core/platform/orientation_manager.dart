import 'dart:async';

import 'package:flutter/foundation.dart';
// Serverpod's Flutter packages still build on package:flutter/material.dart.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Route-aware orientation manager (STEP 7):
/// - On phones (shortest side < 600):
///   - `/fight` (Join as Fighter controller): **portrait only**.
///   - All other screens & fights: **landscape only**.
///   - Hides system bars (immersive sticky) during fights.
/// - Tablets, desktop, and web are not locked.
class AirBrawlOrientationObserver extends NavigatorObserver {
  void _applyForRoute(Route<dynamic>? route) {
    if (kIsWeb) return;
    final view = WidgetsBinding.instance.platformDispatcher.implicitView;
    if (view == null) return;
    final logicalSize = view.physicalSize / view.devicePixelRatio;
    final shortestSide = logicalSize.shortestSide;
    if (shortestSide >= 600) return;

    final name = route?.settings.name ?? '';
    final isFighterController = name.startsWith('/fight');
    final isFightView =
        name.startsWith('/practice/fight') || name.startsWith('/arena');

    if (isFighterController) {
      unawaited(
        SystemChrome.setPreferredOrientations(const <DeviceOrientation>[
          DeviceOrientation.portraitUp,
          DeviceOrientation.portraitDown,
        ]),
      );
      unawaited(SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge));
    } else {
      unawaited(
        SystemChrome.setPreferredOrientations(const <DeviceOrientation>[
          DeviceOrientation.landscapeLeft,
          DeviceOrientation.landscapeRight,
        ]),
      );
      unawaited(
        SystemChrome.setEnabledSystemUIMode(
          isFightView ? SystemUiMode.immersiveSticky : SystemUiMode.edgeToEdge,
        ),
      );
    }
  }

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    super.didPush(route, previousRoute);
    _applyForRoute(route);
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    super.didPop(route, previousRoute);
    _applyForRoute(previousRoute);
  }

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    super.didReplace(newRoute: newRoute, oldRoute: oldRoute);
    _applyForRoute(newRoute);
  }
}
