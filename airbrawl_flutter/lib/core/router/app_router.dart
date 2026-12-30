import 'package:airbrawl/core/api/lan_url_helper.dart';
import 'package:airbrawl/core/platform/orientation_manager.dart';
import 'package:airbrawl/features/arena/arena_host_screen.dart';
import 'package:airbrawl/features/arena/controller_screen.dart';
import 'package:airbrawl/features/arena/join_landing_screen.dart';
import 'package:airbrawl/features/crowd/crowd_roar_screen.dart';
import 'package:airbrawl/features/dev/gallery_screen.dart';
import 'package:airbrawl/features/engine/core/engine_models.dart';
import 'package:airbrawl/features/home/home_screen.dart';
import 'package:airbrawl/features/how_to_play/how_to_play_screen.dart';
import 'package:airbrawl/features/leaderboard/hall_of_fame_screen.dart';
import 'package:airbrawl/features/sensors/calibration_screen.dart';
import 'package:airbrawl/features/sensors/sensor_models.dart';
import 'package:airbrawl/features/settings/settings_screen.dart';
import 'package:airbrawl/features/solo/solo_fight_screen.dart';
import 'package:airbrawl/features/solo/solo_result_screen.dart';
import 'package:airbrawl/features/solo/solo_setup_screen.dart';
import 'package:airbrawl/features/splash/splash_screen.dart';
import 'package:flutter/foundation.dart';
// Serverpod's Flutter packages still build on package:flutter/material.dart.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

CustomTransitionPage<void> _fadePage(GoRouterState state, Widget child) {
  return CustomTransitionPage<void>(
    key: state.pageKey,
    child: child,
    transitionDuration: const Duration(milliseconds: 190),
    transitionsBuilder: (context, animation, secondary, child) {
      return FadeTransition(opacity: animation, child: child);
    },
  );
}

/// Extracts a valid room code from normal query parameters (`/fight?code=ABCD`)
/// or hash-fragment links (`/#/join?code=ABCD`) received from deep links.
String? extractRoomCodeFromUri(Uri uri) {
  final direct = uri.queryParameters['code']?.trim().toUpperCase();
  if (LanUrlHelper.isValidRoomCode(direct)) {
    return direct;
  }
  if (uri.fragment.contains('?')) {
    final fragUri = Uri.tryParse(uri.fragment);
    final fromFrag = fragUri?.queryParameters['code']?.trim().toUpperCase();
    if (LanUrlHelper.isValidRoomCode(fromFrag)) {
      return fromFrag;
    }
  }
  return null;
}

/// Canonical route paths shared across the app and tests.
class AppRoutes {
  AppRoutes._();

  static const String arena = '/arena';
  static const String fight = '/fight';
  static const String crowd = '/crowd';
  static const String join = '/join';
  static const String howToPlay = '/how-to-play';
  static const String settings = '/settings';
}

/// App router using default hash URL strategy on web (e.g., `/#/join?code=ABCD`).
final GoRouter appRouter = GoRouter(
  initialLocation: '/',
  observers: <NavigatorObserver>[AirBrawlOrientationObserver()],
  routes: <RouteBase>[
    GoRoute(
      path: '/',
      pageBuilder: (context, state) => _fadePage(state, const SplashScreen()),
    ),
    GoRoute(
      path: '/home',
      pageBuilder: (context, state) => _fadePage(state, const HomeScreen()),
    ),
    GoRoute(
      path: '/lab',
      pageBuilder: (context, state) =>
          _fadePage(state, const CalibrationScreen()),
    ),
    GoRoute(
      path: '/training-lab',
      redirect: (_, _) => '/lab',
    ),
    GoRoute(
      path: '/sensor-lab',
      redirect: (_, _) => '/lab',
    ),
    GoRoute(
      path: '/calibrate',
      pageBuilder: (context, state) =>
          _fadePage(state, const CalibrationScreen()),
    ),
    GoRoute(
      path: '/settings',
      pageBuilder: (context, state) => _fadePage(state, const SettingsScreen()),
    ),
    GoRoute(
      path: '/practice',
      pageBuilder: (context, state) =>
          _fadePage(state, const SoloSetupScreen()),
    ),
    GoRoute(
      path: '/practice/fight',
      pageBuilder: (context, state) {
        final cfg = state.extra is PracticeFightConfig
            ? state.extra as PracticeFightConfig
            : const PracticeFightConfig(
                difficulty: BotDifficulty.medium,
                quickMatch: false,
                playerName: 'BLAZE',
                controlScheme: kIsWeb
                    ? ControlScheme.keyboard
                    : ControlScheme.touch,
              );
        return _fadePage(state, SoloFightScreen(config: cfg));
      },
    ),
    GoRoute(
      path: '/practice/result',
      pageBuilder: (context, state) {
        if (state.extra is MatchSummary) {
          return _fadePage(
            state,
            SoloResultScreen(summary: state.extra as MatchSummary),
          );
        }
        return _fadePage(state, const SoloSetupScreen());
      },
    ),
    GoRoute(
      path: '/solo',
      redirect: (_, _) => '/practice',
    ),
    GoRoute(
      path: AppRoutes.howToPlay,
      pageBuilder: (context, state) =>
          _fadePage(state, const HowToPlayScreen()),
    ),
    if (kDebugMode)
      GoRoute(
        path: '/dev/gallery',
        pageBuilder: (context, state) =>
            _fadePage(state, const DevGalleryScreen()),
      ),
    GoRoute(
      path: '/hall',
      pageBuilder: (context, state) =>
          _fadePage(state, const HallOfFameScreen()),
    ),
    GoRoute(
      path: '/leaderboard',
      redirect: (_, _) => '/hall',
    ),
    GoRoute(
      path: AppRoutes.arena,
      pageBuilder: (context, state) =>
          _fadePage(state, const ArenaHostScreen()),
    ),
    GoRoute(
      path: AppRoutes.fight,
      pageBuilder: (context, state) => _fadePage(
        state,
        ControllerScreen(initialCode: extractRoomCodeFromUri(state.uri)),
      ),
    ),
    GoRoute(
      path: AppRoutes.crowd,
      pageBuilder: (context, state) => _fadePage(
        state,
        CrowdRoarScreen(initialCode: extractRoomCodeFromUri(state.uri)),
      ),
    ),
    GoRoute(
      path: AppRoutes.join,
      pageBuilder: (context, state) {
        final code = extractRoomCodeFromUri(state.uri);
        return _fadePage(
          state,
          JoinLandingScreen(initialCode: code),
        );
      },
    ),
  ],
);
