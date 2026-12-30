import 'dart:async';

import 'package:airbrawl/core/theme/app_theme.dart';
import 'package:airbrawl/features/arena/controller_screen.dart';
import 'package:airbrawl/features/sensors/mic_level_interface.dart';
import 'package:airbrawl/features/sensors/motion_sensor_interface.dart';
import 'package:airbrawl/features/sensors/sensor_input_service.dart';
import 'package:airbrawl/providers/backend_providers.dart';
import 'package:airbrawl/providers/sensor_providers.dart';
import 'package:airbrawl_client/airbrawl_client.dart';
// Serverpod's Flutter packages still build on package:flutter/material.dart.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeMicService implements MicLevelService {
  _FakeMicService({
    this.initialStatus = MicPermissionState.unavailable,
    this.requestResult = MicPermissionState.denied,
  });

  final MicPermissionState initialStatus;
  final MicPermissionState requestResult;
  int requestCalls = 0;
  int startCalls = 0;
  bool _listening = false;

  @override
  Stream<double> get rawRmsStream => const Stream<double>.empty();

  @override
  Stream<MicFrameFeatures> get frameFeaturesStream =>
      const Stream<MicFrameFeatures>.empty();

  @override
  bool get isListening => _listening;

  @override
  int get sampleCount => 0;

  @override
  String? get lastError => null;

  @override
  Future<MicPermissionState> checkPermission() async => initialStatus;

  @override
  Future<MicPermissionState> requestPermission() async {
    requestCalls++;
    return requestResult;
  }

  @override
  Future<MicPermissionState> start() async {
    startCalls++;
    if (requestResult == MicPermissionState.granted ||
        initialStatus == MicPermissionState.granted) {
      _listening = true;
      return MicPermissionState.granted;
    }
    return MicPermissionState.denied;
  }

  @override
  Future<void> stop() async {
    _listening = false;
  }

  @override
  Future<bool> openSettings() async => false;

  @override
  Future<void> dispose() async {}
}

class _ControlledMotionService implements MotionSensorService {
  final StreamController<MotionSample> sampleCtrl =
      StreamController<MotionSample>.broadcast();
  final StreamController<MotionStatusInfo> statusCtrl =
      StreamController<MotionStatusInfo>.broadcast();

  MotionStatusInfo nextStartStatus = MotionStatusInfo(
    state: MotionAvailabilityState.waitingForEvents,
    message: motionMessageForState(MotionAvailabilityState.waitingForEvents),
  );
  MotionStatusInfo _status = MotionStatusInfo.idle;
  bool? lastFromUserGesture;
  bool _listening = false;
  bool _received = false;

  @override
  Stream<MotionSample> get sampleStream => sampleCtrl.stream;

  @override
  Stream<MotionStatusInfo> get statusStream => statusCtrl.stream;

  @override
  MotionStatusInfo get status => _status;

  @override
  bool get isListening => _listening;

  @override
  bool get hasReceivedEvent => _received;

  @override
  Future<MotionStatusInfo> start({bool fromUserGesture = false}) async {
    lastFromUserGesture = fromUserGesture;
    _status = nextStartStatus;
    _listening = nextStartStatus.isUsable;
    statusCtrl.add(_status);
    return _status;
  }

  void emitStatus(MotionStatusInfo info) {
    _status = info;
    if (info.eventsReceived) _received = true;
    statusCtrl.add(info);
  }

  @override
  void stop() {
    _listening = false;
    _status = MotionStatusInfo.idle;
  }

  @override
  Future<void> dispose() async {
    await sampleCtrl.close();
    await statusCtrl.close();
  }
}

class _FakePlayerEndpoint extends EndpointPlayer {
  _FakePlayerEndpoint(super.caller);

  @override
  Future<PlayerSession> touch(String token, {String? nickname}) async {
    final now = DateTime.utc(2026, 12, 27);
    return PlayerSession(
      id: 2,
      token: token,
      nickname: nickname ?? 'Fighter',
      createdAt: now,
      lastSeenAt: now,
    );
  }
}

class _FakeRoomEndpoint extends EndpointRoom {
  _FakeRoomEndpoint(super.caller);

  RoomSnapshot _snap() {
    final now = DateTime.utc(2026, 12, 27);
    return RoomSnapshot(
      room: Room(
        id: 1,
        code: 'ABCD',
        state: RoomState.waiting,
        hostToken: 'host',
        createdAt: now,
        updatedAt: now,
      ),
      participants: <RoomParticipant>[],
      crowdCount: 0,
      player1Ready: false,
      player2Ready: false,
    );
  }

  @override
  Future<RoomSnapshot> getRoom(String token, String code) async => _snap();

  @override
  Future<RoomSnapshot> joinRoom(
    String token,
    String code,
    ParticipantRole role,
    SupportedSide supportedSide,
  ) async => _snap();

  @override
  Stream<RoomMessage> roomChannel(
    Stream<RoomMessage> inbound, {
    required String token,
    required String roomCode,
  }) => const Stream<RoomMessage>.empty();
}

class _FakeClient extends Client {
  _FakeClient() : super('https://airbrawl.api.serverpod.space/') {
    _player = _FakePlayerEndpoint(this);
    _room = _FakeRoomEndpoint(this);
  }

  late final _FakePlayerEndpoint _player;
  late final _FakeRoomEndpoint _room;

  @override
  EndpointPlayer get player => _player;

  @override
  EndpointRoom get room => _room;
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  Future<void> pumpJoinedController(
    WidgetTester tester,
    _ControlledMotionService motion, {
    _FakeMicService? mic,
  }) async {
    final service = SensorInputService(
      motionService: motion,
      micService: mic ?? _FakeMicService(),
    );
    addTearDown(service.dispose);
    final now = DateTime.utc(2026, 12, 27);
    final session = PlayerSession(
      id: 2,
      token: 'p1-token',
      nickname: 'BLAZE',
      createdAt: now,
      lastSeenAt: now,
    );

    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sensorInputServiceProvider.overrideWithValue(service),
          airbrawlClientProvider.overrideWith((ref) async => _FakeClient()),
          playerSessionProvider.overrideWith((ref) async => session),
        ],
        child: MaterialApp(
          theme: AppTheme.darkNeon,
          home: const ControllerScreen(initialCode: 'ABCD'),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('JOIN ARENA'));
    await tester.pumpAndSettle();
  }

  testWidgets(
    'HTTPS Android Chrome keeps MOTION selected and clears note once events arrive',
    (tester) async {
      final motion = _ControlledMotionService();
      await pumpJoinedController(tester, motion);

      expect(motion.lastFromUserGesture, isFalse);
      expect(find.textContaining('MOTION ACTIVE'), findsOneWidget);
      expect(find.textContaining('HTTP LAN'), findsNothing);

      motion.emitStatus(
        const MotionStatusInfo(
          state: MotionAvailabilityState.active,
          eventsReceived: true,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.textContaining('MOTION ACTIVE'), findsOneWidget);
      expect(find.textContaining('Waiting for motion'), findsNothing);
      expect(find.textContaining('HTTP LAN'), findsNothing);
    },
  );

  testWidgets(
    'temporarilyUnavailable on HTTPS shows accurate message without HTTP LAN blame',
    (tester) async {
      final motion = _ControlledMotionService()
        ..nextStartStatus = MotionStatusInfo(
          state: MotionAvailabilityState.temporarilyUnavailable,
          isSecureContext: true,
          message: motionMessageForState(
            MotionAvailabilityState.temporarilyUnavailable,
            isSecureContext: true,
          ),
        );
      await pumpJoinedController(tester, motion);

      expect(find.textContaining('temporarily unavailable'), findsOneWidget);
      expect(find.textContaining('HTTP LAN'), findsNothing);
      await tester.tap(find.text('TOUCH PAD'));
      await tester.pumpAndSettle();
      expect(find.text('STRAIGHT'), findsOneWidget);
    },
  );

  testWidgets(
    'permission denied falls back to Touch Pad with accurate message',
    (tester) async {
      final motion = _ControlledMotionService()
        ..nextStartStatus = MotionStatusInfo(
          state: MotionAvailabilityState.permissionDenied,
          message: motionMessageForState(
            MotionAvailabilityState.permissionDenied,
          ),
        );
      await pumpJoinedController(tester, motion);

      expect(find.text('STRAIGHT'), findsOneWidget);
      expect(find.textContaining('permission was denied'), findsOneWidget);
      expect(find.textContaining('HTTP LAN'), findsNothing);
    },
  );

  testWidgets(
    'unsupported device falls back to Touch Pad with accurate message',
    (tester) async {
      final motion = _ControlledMotionService()
        ..nextStartStatus = MotionStatusInfo(
          state: MotionAvailabilityState.unsupported,
          message: motionMessageForState(MotionAvailabilityState.unsupported),
        );
      await pumpJoinedController(tester, motion);

      expect(find.text('STRAIGHT'), findsOneWidget);
      expect(find.textContaining('not supported'), findsOneWidget);
      expect(find.textContaining('HTTP LAN'), findsNothing);
    },
  );

  testWidgets(
    'permissionRequired waits for user gesture and enables MOTION when tapped',
    (tester) async {
      final motion = _ControlledMotionService()
        ..nextStartStatus = MotionStatusInfo(
          state: MotionAvailabilityState.permissionRequired,
          message: motionMessageForState(
            MotionAvailabilityState.permissionRequired,
          ),
        );
      await pumpJoinedController(tester, motion);

      expect(motion.lastFromUserGesture, isFalse);
      expect(find.text('STRAIGHT'), findsOneWidget);
      expect(find.textContaining('Tap MOTION'), findsOneWidget);

      motion.nextStartStatus = const MotionStatusInfo(
        state: MotionAvailabilityState.active,
        eventsReceived: true,
      );
      await tester.tap(find.text('MOTION'));
      await tester.pumpAndSettle();

      expect(motion.lastFromUserGesture, isTrue);
      expect(find.textContaining('MOTION ACTIVE'), findsOneWidget);
    },
  );

  testWidgets(
    'Android mic permission is requested only after user rationale tap and starts mic when granted',
    (tester) async {
      final motion = _ControlledMotionService()
        ..nextStartStatus = const MotionStatusInfo(
          state: MotionAvailabilityState.active,
          eventsReceived: true,
        );
      final mic = _FakeMicService(
        initialStatus: MicPermissionState.unknown,
        requestResult: MicPermissionState.granted,
      );
      await pumpJoinedController(tester, motion, mic: mic);

      // Must NOT prompt silently on join.
      expect(mic.requestCalls, 0);
      expect(mic.startCalls, 0);
      expect(find.text('Enable Mic for ROAR BLAST'), findsOneWidget);

      await tester.tap(find.text('Enable Mic for ROAR BLAST'));
      await tester.pumpAndSettle();
      expect(find.text('Microphone Access'), findsOneWidget);

      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();

      expect(mic.requestCalls, 1);
      expect(mic.startCalls, 1);
      expect(find.text('Enable Mic for ROAR BLAST'), findsNothing);
      expect(find.textContaining('MOTION ACTIVE'), findsOneWidget);
    },
  );

  testWidgets(
    'Android mic permission denied shows banner and keeps motion and Touch Pad functional',
    (tester) async {
      final motion = _ControlledMotionService()
        ..nextStartStatus = const MotionStatusInfo(
          state: MotionAvailabilityState.active,
          eventsReceived: true,
        );
      final mic = _FakeMicService(
        initialStatus: MicPermissionState.denied,
        requestResult: MicPermissionState.denied,
      );
      await pumpJoinedController(tester, motion, mic: mic);

      expect(mic.requestCalls, 0);
      expect(
        find.text('Microphone disabled — fallback active'),
        findsOneWidget,
      );
      expect(find.textContaining('MOTION ACTIVE'), findsOneWidget);

      await tester.tap(find.text('TOUCH PAD'));
      await tester.pumpAndSettle();
      expect(find.text('STRAIGHT'), findsOneWidget);
    },
  );
}
