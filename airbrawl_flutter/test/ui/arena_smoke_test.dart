import 'package:airbrawl/core/theme/app_theme.dart';
import 'package:airbrawl/features/arena/arena_host_screen.dart';
import 'package:airbrawl/features/arena/controller_screen.dart';
import 'package:airbrawl/features/crowd/crowd_roar_screen.dart';
import 'package:airbrawl/providers/backend_providers.dart';
// Serverpod's Flutter packages still build on package:flutter/material.dart.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Widget smoke tests for Arena lobby, Controller, and Crowd Roar screens at
/// phone and desktop viewports (fails on any FlutterError / layout exception).
void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  const viewports = <Size>[Size(360, 800), Size(1366, 768)];

  final screens = <String, Widget>{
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
        },
      );
    }
  }
}
