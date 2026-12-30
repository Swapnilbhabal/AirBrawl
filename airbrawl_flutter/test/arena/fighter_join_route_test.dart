import 'package:airbrawl/core/router/app_router.dart';
import 'package:airbrawl/core/theme/app_theme.dart';
import 'package:airbrawl/features/arena/controller_screen.dart';
import 'package:airbrawl/features/arena/join_landing_screen.dart';
import 'package:airbrawl/features/crowd/crowd_roar_screen.dart';
import 'package:airbrawl/providers/backend_providers.dart';
// Serverpod's Flutter packages still build on package:flutter/material.dart.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  group('extractRoomCodeFromUri', () {
    test('reads direct query parameter and uppercases it', () {
      expect(extractRoomCodeFromUri(Uri.parse('/fight?code=abcd')), 'ABCD');
      expect(
        extractRoomCodeFromUri(
          Uri.parse('http://localhost:8085/join?code=xy29'),
        ),
        'XY29',
      );
    });

    test('reads hash-fragment query parameter from QR links', () {
      expect(
        extractRoomCodeFromUri(
          Uri.parse('http://192.168.1.42:8085/#/join?code=pq7k'),
        ),
        'PQ7K',
      );
      expect(
        extractRoomCodeFromUri(
          Uri.parse('https://airbrawl.serverpod.space/#/join?code=ab7k'),
        ),
        'AB7K',
      );
    });

    test('returns null when missing, blank, or invalid placeholder', () {
      expect(extractRoomCodeFromUri(Uri.parse('/fight')), isNull);
      expect(extractRoomCodeFromUri(Uri.parse('/fight?code=   ')), isNull);
      expect(extractRoomCodeFromUri(Uri.parse('/join?code=----')), isNull);
      expect(extractRoomCodeFromUri(Uri.parse('/join?code=AB')), isNull);
    });
  });

  group('Fighter & Crowd GoRouter routes', () {
    Future<void> pumpRoute(WidgetTester tester, String location) async {
      await tester.binding.setSurfaceSize(const Size(360, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      appRouter.go(location);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            airbrawlClientProvider.overrideWith(
              (ref) => Future.error(StateError('offline')),
            ),
          ],
          child: MaterialApp.router(
            theme: AppTheme.darkNeon,
            routerConfig: appRouter,
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 250));
      await tester.pump(const Duration(milliseconds: 50));
    }

    testWidgets('/fight opens ControllerScreen without GoException', (
      tester,
    ) async {
      await pumpRoute(tester, '/fight');

      expect(tester.takeException(), isNull);
      expect(find.byType(ControllerScreen), findsOneWidget);
      expect(find.text('JOIN AS FIGHTER'), findsOneWidget);
      expect(find.text('P1 • BLAZE'), findsOneWidget);
      expect(find.text('P2 • VOLTAGE'), findsOneWidget);
    });

    testWidgets('/fight?code=abcd pre-fills room code in ControllerScreen', (
      tester,
    ) async {
      await pumpRoute(tester, '/fight?code=abcd');

      expect(tester.takeException(), isNull);
      expect(find.byType(ControllerScreen), findsOneWidget);
      final codeField = tester.widget<TextField>(find.byType(TextField).first);
      expect(codeField.controller?.text, 'ABCD');
    });

    testWidgets(
      '/join?code=wxyz opens JoinLandingScreen with both Fighter & Crowd actions',
      (tester) async {
        await pumpRoute(tester, '/join?code=wxyz');

        expect(tester.takeException(), isNull);
        expect(find.byType(JoinLandingScreen), findsOneWidget);
        expect(find.text('ROOM WXYZ'), findsOneWidget);
        expect(find.text('JOIN AS FIGHTER'), findsOneWidget);
        expect(find.text('JOIN AS CROWD'), findsOneWidget);
        final codeField = tester.widget<TextField>(
          find.byType(TextField).first,
        );
        expect(codeField.controller?.text, 'WXYZ');
      },
    );

    testWidgets(
      'tapping JOIN AS FIGHTER on JoinLandingScreen opens ControllerScreen with code',
      (tester) async {
        await pumpRoute(tester, '/join?code=wxyz');

        await tester.tap(find.text('JOIN AS FIGHTER'));
        await tester.pump(const Duration(milliseconds: 250));
        await tester.pump(const Duration(milliseconds: 50));

        expect(tester.takeException(), isNull);
        expect(find.byType(ControllerScreen), findsOneWidget);
        final codeField = tester.widget<TextField>(
          find.byType(TextField).first,
        );
        expect(codeField.controller?.text, 'WXYZ');
      },
    );

    testWidgets(
      'tapping JOIN AS CROWD on JoinLandingScreen opens CrowdRoarScreen with code',
      (tester) async {
        await pumpRoute(tester, '/join?code=wxyz');

        await tester.tap(find.text('JOIN AS CROWD'));
        await tester.pump(const Duration(milliseconds: 250));
        await tester.pump(const Duration(milliseconds: 50));

        expect(tester.takeException(), isNull);
        expect(find.byType(CrowdRoarScreen), findsOneWidget);
        final codeField = tester.widget<TextField>(
          find.byType(TextField).first,
        );
        expect(codeField.controller?.text, 'WXYZ');
      },
    );

    testWidgets('/crowd?code=qwer keeps CrowdRoarScreen working', (
      tester,
    ) async {
      await pumpRoute(tester, '/crowd?code=qwer');

      expect(tester.takeException(), isNull);
      expect(find.byType(CrowdRoarScreen), findsOneWidget);
      expect(find.text('JOIN AS CROWD'), findsOneWidget);
      final codeField = tester.widget<TextField>(find.byType(TextField).first);
      expect(codeField.controller?.text, 'QWER');
    });

    testWidgets(
      'ControllerScreen validates 4-character room code and allows P2 selection',
      (
        tester,
      ) async {
        await pumpRoute(tester, '/fight');

        await tester.tap(find.text('P2 • VOLTAGE'));
        await tester.pump();
        await tester.tap(find.text('JOIN ARENA'));
        await tester.pump();

        expect(tester.takeException(), isNull);
        expect(find.text('Enter a 4-character room code.'), findsOneWidget);
      },
    );
  });
}
