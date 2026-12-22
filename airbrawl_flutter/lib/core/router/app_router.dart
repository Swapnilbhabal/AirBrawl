import 'package:airbrawl/core/theme/app_theme.dart';
import 'package:airbrawl/features/home/home_screen.dart';
import 'package:airbrawl/features/sensors/calibration_screen.dart';
import 'package:airbrawl/features/settings/settings_screen.dart';
// Serverpod's Flutter packages still build on package:flutter/material.dart.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

/// App router using default hash URL strategy on web (e.g., `/#/join?code=ABCD`)
/// so Serverpod's `FlutterRoute` never collides with client deep links.
final GoRouter appRouter = GoRouter(
  initialLocation: '/',
  routes: <RouteBase>[
    GoRoute(
      path: '/',
      builder: (context, state) => const HomeScreen(),
    ),
    GoRoute(
      path: '/sensor-lab',
      builder: (context, state) => const CalibrationScreen(),
    ),
    GoRoute(
      path: '/calibrate',
      builder: (context, state) => const CalibrationScreen(),
    ),
    GoRoute(
      path: '/settings',
      builder: (context, state) => const SettingsScreen(),
    ),
    GoRoute(
      path: '/solo',
      builder: (context, state) => const _ComingSoonScreen(
        title: 'SOLO GHOST',
        phase: 'Phase 2',
        detail: '60 Hz deterministic fight engine, Sparring Bot & Roar Blast.',
      ),
    ),
    GoRoute(
      path: '/leaderboard',
      builder: (context, state) => const _ComingSoonScreen(
        title: 'LEADERBOARD',
        phase: 'Phase 3',
        detail:
            'Serverpod PostgreSQL persistence, Ghost replays & top fighters.',
      ),
    ),
    GoRoute(
      path: '/arena',
      builder: (context, state) => const _ComingSoonScreen(
        title: 'HOST ARENA',
        phase: 'Phase 4A',
        detail:
            'Big-screen live display with QR join code & Serverpod streams.',
      ),
    ),
    GoRoute(
      path: '/join',
      builder: (context, state) {
        final code = state.uri.queryParameters['code'];
        return _ComingSoonScreen(
          title: 'JOIN ROOM',
          phase: 'Phase 4',
          detail: code != null && code.isNotEmpty
              ? 'Room code detected: ${code.toUpperCase()} (Controller & Spectator arrive in Phase 4).'
              : 'Player controller & Spectator Crowd Roar arrive in Phase 4.',
        );
      },
    ),
  ],
);

class _ComingSoonScreen extends StatelessWidget {
  const _ComingSoonScreen({
    required this.title,
    required this.phase,
    required this.detail,
  });

  final String title;
  final String phase;
  final String detail;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(
                phase.toUpperCase(),
                style: const TextStyle(
                  color: AppTheme.roarCyan,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.5,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                detail,
                textAlign: TextAlign.center,
                style: const TextStyle(color: AppTheme.textMuted),
              ),
              const SizedBox(height: 20),
              ElevatedButton(
                onPressed: () => context.go('/sensor-lab'),
                child: const Text('Open Sensor Lab'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
