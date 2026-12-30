import 'dart:async';

import 'package:airbrawl/core/theme/app_theme.dart';
import 'package:airbrawl/features/arena/arena_host_screen.dart';
import 'package:airbrawl/providers/backend_providers.dart';
import 'package:airbrawl_client/airbrawl_client.dart';
// Serverpod's Flutter packages still build on package:flutter/material.dart.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakePlayerEndpoint extends EndpointPlayer {
  _FakePlayerEndpoint(super.caller, this.onLanInfo);

  final Future<String> Function() onLanInfo;

  @override
  Future<String> lanInfo() => onLanInfo();
}

class _FakeRoomEndpoint extends EndpointRoom {
  _FakeRoomEndpoint(
    super.caller,
    this.onCreateRoom, {
    this.onRoomChannel,
  });

  final Future<RoomSnapshot> Function(String token) onCreateRoom;
  final Stream<RoomMessage> Function(String roomCode)? onRoomChannel;

  @override
  Future<RoomSnapshot> createRoom(String token) => onCreateRoom(token);

  @override
  Future<RoomSnapshot> getRoom(String token, String code) =>
      Future.value(_snapshotForCode(code));

  @override
  Future<void> leaveRoom(String token, String code) async {}

  @override
  Stream<RoomMessage> roomChannel(
    Stream<RoomMessage> inbound, {
    required String token,
    required String roomCode,
  }) => onRoomChannel?.call(roomCode) ?? const Stream<RoomMessage>.empty();
}

class _FakeClient extends Client {
  _FakeClient({
    required Future<String> Function() onLanInfo,
    required Future<RoomSnapshot> Function(String token) onCreateRoom,
    Stream<RoomMessage> Function(String roomCode)? onRoomChannel,
    String host = 'https://airbrawl.api.serverpod.space/',
  }) : super(host) {
    _player = _FakePlayerEndpoint(this, onLanInfo);
    _room = _FakeRoomEndpoint(
      this,
      onCreateRoom,
      onRoomChannel: onRoomChannel,
    );
  }

  late final _FakePlayerEndpoint _player;
  late final _FakeRoomEndpoint _room;

  @override
  EndpointPlayer get player => _player;

  @override
  EndpointRoom get room => _room;
}

RoomSnapshot _snapshotForCode(String code) {
  final now = DateTime.utc(2026, 12, 27);
  return RoomSnapshot(
    room: Room(
      id: 1,
      code: code,
      state: RoomState.waiting,
      hostToken: 'host-token',
      createdAt: now,
      updatedAt: now,
    ),
    participants: <RoomParticipant>[],
    crowdCount: 0,
    player1Ready: false,
    player2Ready: false,
  );
}

PlayerSession _fakeSession() {
  final now = DateTime.utc(2026, 12, 27);
  return PlayerSession(
    id: 1,
    token: 'host-token',
    nickname: 'HOST',
    createdAt: now,
    lastSeenAt: now,
  );
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  testWidgets(
    'production ArenaHost generates HTTPS QR matching Copy Link and skips lanInfo',
    (tester) async {
      bool lanInfoCalled = false;
      String? copiedText;

      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'Clipboard.setData') {
            copiedText = (call.arguments as Map<Object?, Object?>)['text']
                ?.toString();
          }
          return null;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );

      final fakeClient = _FakeClient(
        onLanInfo: () async {
          lanInfoCalled = true;
          return '{"lanIp":"192.168.1.9","isDevelopment":false}';
        },
        onCreateRoom: (_) async => _snapshotForCode('AB7K'),
      );

      await tester.binding.setSurfaceSize(const Size(1280, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            airbrawlClientProvider.overrideWith((ref) async => fakeClient),
            playerSessionProvider.overrideWith((ref) async => _fakeSession()),
          ],
          child: MaterialApp(
            theme: AppTheme.darkNeon,
            home: ArenaHostScreen(
              pageUri: Uri.parse('https://airbrawl.serverpod.space/#/arena'),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      const expectedUrl = 'https://airbrawl.serverpod.space/#/join?code=AB7K';
      expect(lanInfoCalled, isFalse);
      expect(find.text('AB7K'), findsOneWidget);
      expect(find.textContaining('LAN IP not detected'), findsNothing);

      final qr = tester.widget<QrImageView>(find.byType(QrImageView));
      expect(qr.semanticsLabel, expectedUrl);
      expect(qr.semanticsLabel.contains('localhost'), isFalse);
      expect(find.text(expectedUrl), findsOneWidget);

      await tester.tap(find.text('Copy Link'));
      await tester.pump();
      expect(copiedText, expectedUrl);
    },
  );

  testWidgets(
    'production ArenaHost hides QR when createRoom fails and recovers on Retry',
    (tester) async {
      int attempts = 0;
      final fakeClient = _FakeClient(
        onLanInfo: () async => '{"isDevelopment":false}',
        onCreateRoom: (_) async {
          attempts++;
          if (attempts == 1) {
            throw StateError('network down');
          }
          return _snapshotForCode('ZX9P');
        },
      );

      await tester.binding.setSurfaceSize(const Size(1280, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            airbrawlClientProvider.overrideWith((ref) async => fakeClient),
            playerSessionProvider.overrideWith((ref) async => _fakeSession()),
          ],
          child: MaterialApp(
            theme: AppTheme.darkNeon,
            home: ArenaHostScreen(
              pageUri: Uri.parse('https://airbrawl.serverpod.space/#/arena'),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(QrImageView), findsNothing);
      expect(find.textContaining('http://localhost'), findsNothing);
      expect(find.textContaining('LAN tip:'), findsNothing);
      expect(find.text('Retry'), findsOneWidget);

      final copyBtn = tester.widget<OutlinedButton>(
        find.ancestor(
          of: find.text('Copy Link'),
          matching: find.byType(OutlinedButton),
        ),
      );
      expect(copyBtn.onPressed, isNull);

      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();

      expect(attempts, 2);
      expect(find.byType(QrImageView), findsOneWidget);
      final qr = tester.widget<QrImageView>(find.byType(QrImageView));
      expect(
        qr.semanticsLabel,
        'https://airbrawl.serverpod.space/#/join?code=ZX9P',
      );
    },
  );

  testWidgets(
    'hides QR and disables Copy Link when server returns empty or placeholder room code',
    (tester) async {
      for (final badCode in <String>['', '----']) {
        final fakeClient = _FakeClient(
          onLanInfo: () async => '{"isDevelopment":false}',
          onCreateRoom: (_) async => _snapshotForCode(badCode),
        );

        await tester.binding.setSurfaceSize(const Size(1280, 800));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              airbrawlClientProvider.overrideWith((ref) async => fakeClient),
              playerSessionProvider.overrideWith((ref) async => _fakeSession()),
            ],
            child: MaterialApp(
              theme: AppTheme.darkNeon,
              home: ArenaHostScreen(
                key: ValueKey('bad-$badCode'),
                pageUri: Uri.parse('https://airbrawl.serverpod.space/#/arena'),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(QrImageView), findsNothing);
        expect(find.textContaining('http://localhost'), findsNothing);
        expect(find.text('Retry'), findsOneWidget);

        final copyBtn = tester.widget<OutlinedButton>(
          find.ancestor(
            of: find.text('Copy Link'),
            matching: find.byType(OutlinedButton),
          ),
        );
        expect(copyBtn.onPressed, isNull);
      }
    },
  );

  testWidgets(
    'development LAN mode calls lanInfo and generates QR with detected LAN IP',
    (tester) async {
      bool lanInfoCalled = false;
      final fakeClient = _FakeClient(
        onLanInfo: () async {
          lanInfoCalled = true;
          return '{"lanIp":"192.168.1.42","apiScheme":"http","apiPort":8080,"webScheme":"http","webPort":8082,"apiUrl":"http://192.168.1.42:8080","isDevelopment":true}';
        },
        onCreateRoom: (_) async => _snapshotForCode('LAN7'),
      );

      await tester.binding.setSurfaceSize(const Size(1280, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            airbrawlClientProvider.overrideWith((ref) async => fakeClient),
            playerSessionProvider.overrideWith((ref) async => _fakeSession()),
          ],
          child: MaterialApp(
            theme: AppTheme.darkNeon,
            home: ArenaHostScreen(
              pageUri: Uri.parse('http://localhost:8082/#/arena'),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(lanInfoCalled, isTrue);
      final qr = tester.widget<QrImageView>(find.byType(QrImageView));
      expect(qr.semanticsLabel, 'http://192.168.1.42:8082/#/join?code=LAN7');
      expect(find.text('LAN7'), findsOneWidget);
      expect(find.textContaining('LAN IP not detected'), findsNothing);
    },
  );

  testWidgets(
    'roomChannel error followed by Retry reconnects to existing room without creating a duplicate',
    (tester) async {
      int createCalls = 0;
      final channelRooms = <String>[];
      final firstStream = StreamController<RoomMessage>();
      addTearDown(firstStream.close);

      final fakeClient = _FakeClient(
        onLanInfo: () async => '{"isDevelopment":false}',
        onCreateRoom: (_) async {
          createCalls++;
          return _snapshotForCode('K7P2');
        },
        onRoomChannel: (roomCode) {
          channelRooms.add(roomCode);
          if (channelRooms.length == 1) {
            return firstStream.stream;
          }
          return const Stream<RoomMessage>.empty();
        },
      );

      await tester.binding.setSurfaceSize(const Size(1280, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            airbrawlClientProvider.overrideWith((ref) async => fakeClient),
            playerSessionProvider.overrideWith((ref) async => _fakeSession()),
          ],
          child: MaterialApp(
            theme: AppTheme.darkNeon,
            home: ArenaHostScreen(
              pageUri: Uri.parse('https://airbrawl.serverpod.space/#/arena'),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(createCalls, 1);
      expect(channelRooms, <String>['K7P2']);

      firstStream.addError(StateError('socket dropped'));
      await tester.pumpAndSettle();

      // Existing valid room code & QR remain visible during stream error.
      expect(find.text('K7P2'), findsOneWidget);
      expect(find.byType(QrImageView), findsOneWidget);
      expect(find.textContaining('Live stream error'), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);

      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();

      expect(createCalls, 1);
      expect(find.textContaining('Could not reconnect'), findsNothing);
      expect(channelRooms, <String>['K7P2', 'K7P2']);
      expect(find.text('K7P2'), findsOneWidget);
      expect(find.byType(QrImageView), findsOneWidget);
    },
  );

  testWidgets(
    'Android APK host with file:/// pageUri uses server webOrigin for QR and Copy Link',
    (tester) async {
      String? copiedText;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'Clipboard.setData') {
            copiedText = (call.arguments as Map<Object?, Object?>)['text']
                ?.toString();
          }
          return null;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );

      final fakeClient = _FakeClient(
        onLanInfo: () async =>
            '{"lanIp":null,"webScheme":"https","webPort":443,"webOrigin":"https://airbrawl.serverpod.space","apiUrl":"https://airbrawl.api.serverpod.space/","isDevelopment":false}',
        onCreateRoom: (_) async => _snapshotForCode('APK9'),
      );

      await tester.binding.setSurfaceSize(const Size(1280, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            airbrawlClientProvider.overrideWith((ref) async => fakeClient),
            playerSessionProvider.overrideWith((ref) async => _fakeSession()),
          ],
          child: MaterialApp(
            theme: AppTheme.darkNeon,
            home: ArenaHostScreen(
              pageUri: Uri.parse('file:///'),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      const expectedUrl = 'https://airbrawl.serverpod.space/#/join?code=APK9';
      expect(find.text('APK9'), findsOneWidget);
      final qr = tester.widget<QrImageView>(find.byType(QrImageView));
      expect(qr.semanticsLabel, expectedUrl);
      expect(qr.semanticsLabel.contains('localhost'), isFalse);
      expect(qr.semanticsLabel.contains('file:'), isFalse);

      await tester.tap(find.text('Copy Link'));
      await tester.pump();
      expect(copiedText, expectedUrl);
    },
  );

  testWidgets(
    'Android APK host with invalid production webOrigin hides QR and disables Copy Link',
    (tester) async {
      final fakeClient = _FakeClient(
        host: 'https://api.customarena.gg/',
        onLanInfo: () async =>
            '{"lanIp":null,"webScheme":"https","webPort":443,"webOrigin":"https://app.examplepod.com","apiUrl":"https://api.customarena.gg/","isDevelopment":false}',
        onCreateRoom: (_) async => _snapshotForCode('M4R8'),
      );

      await tester.binding.setSurfaceSize(const Size(1280, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            airbrawlClientProvider.overrideWith((ref) async => fakeClient),
            playerSessionProvider.overrideWith((ref) async => _fakeSession()),
          ],
          child: MaterialApp(
            theme: AppTheme.darkNeon,
            home: ArenaHostScreen(
              pageUri: Uri.parse('file:///'),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('M4R8'), findsOneWidget);
      expect(find.byType(QrImageView), findsNothing);
      expect(find.textContaining('Join URL unavailable'), findsOneWidget);
      expect(find.textContaining('http://localhost'), findsNothing);
      expect(find.text('Retry'), findsOneWidget);

      final copyBtn = tester.widget<OutlinedButton>(
        find.ancestor(
          of: find.text('Copy Link'),
          matching: find.byType(OutlinedButton),
        ),
      );
      expect(copyBtn.onPressed, isNull);
    },
  );
}
