import 'package:airbrawl/core/theme/app_theme.dart';
import 'package:airbrawl/features/arena/arena_host_screen.dart';
import 'package:airbrawl/features/arena/controller_screen.dart';
import 'package:airbrawl/features/crowd/crowd_roar_screen.dart';
import 'package:airbrawl/features/engine/core/engine_models.dart';
import 'package:airbrawl/features/home/home_screen.dart';
import 'package:airbrawl/features/how_to_play/how_to_play_screen.dart';
import 'package:airbrawl/features/leaderboard/hall_of_fame_screen.dart';
import 'package:airbrawl/features/sensors/calibration_screen.dart';
import 'package:airbrawl/features/settings/settings_screen.dart';
import 'package:airbrawl/features/solo/solo_result_screen.dart';
import 'package:airbrawl/features/solo/solo_setup_screen.dart';
import 'package:airbrawl/providers/backend_providers.dart';
// Serverpod's Flutter packages still build on package:flutter/material.dart.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Widget smoke tests catching paint/layout errors across all core screens at
/// phone portrait, phone landscape, laptop, and desktop viewports.
void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  const viewports = <Size>[
    Size(360, 800),
    Size(800, 360),
    Size(1366, 768),
    Size(1920, 1080),
  ];

  final victorySummary = MatchSummary(
    leftName: 'BLAZE',
    rightName: 'VOLTAGE',
    winnerSide: FighterSide.left,
    damageDealt: 100.0,
    damageTaken: 42.5,
    maxChargeLevel: 0.88,
    superMovesLanded: 1,
    roundsWon: 1,
    roundsLost: 0,
    durationSeconds: 18,
    durationTicks: 1080,
    inputRecords: const <InputRecord>[],
    isQuickMatch: true,
    opponentLabel: 'VOLTAGE',
  );

  final screens = <String, Widget>{
    'HomeScreen': const HomeScreen(),
    'HowToPlayScreen': const HowToPlayScreen(),
    'PracticeSetup': const SoloSetupScreen(),
    'SoloResultVictory': SoloResultScreen(summary: victorySummary),
    'TrainingLab': const CalibrationScreen(),
    'SettingsScreen': const SettingsScreen(),
    'HallOfFameScreen': const HallOfFameScreen(),
    'ArenaHostLobby': const ArenaHostScreen(),
    'ControllerScreen': const ControllerScreen(initialCode: 'ABCD'),
    'CrowdRoarScreen': const CrowdRoarScreen(initialCode: 'ABCD'),
  };

  for (final entry in screens.entries) {
    for (final size in viewports) {
      testWidgets(
        '${entry.key} renders cleanly at ${size.width.toInt()}x${size.height.toInt()}',
        (tester) async {
          await tester.binding.setSurfaceSize(size);
          addTearDown(() => tester.binding.setSurfaceSize(null));

          await tester.pumpWidget(
            ProviderScope(
              overrides: [
                airbrawlClientProvider.overrideWith(
                  (ref) => Future.error(StateError('offline')),
                ),
              ],
              child: MaterialApp(
                theme: AppTheme.darkNeon,
                home: entry.value,
              ),
            ),
          );
          await tester.pump(const Duration(milliseconds: 50));
          await tester.pump(const Duration(milliseconds: 50));

          final exception = tester.takeException();
          expect(
            exception,
            isNull,
            reason:
                '${entry.key} threw at ${size.width.toInt()}x${size.height.toInt()}: $exception',
          );

          if (entry.key == 'SoloResultVictory') {
            final stackSize = tester.getSize(find.byType(Stack).first);
            expect(stackSize.width, size.width);
            expect(stackSize.height, size.height);
          }
        },
      );
    }
  }
}
