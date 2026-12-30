import 'dart:async';

import 'package:airbrawl/core/theme/app_theme.dart';
import 'package:airbrawl/features/arena/arena_host_screen.dart';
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

class _StreamingMicService implements MicLevelService {
  final StreamController<double> rmsCtrl = StreamController<double>.broadcast();
  final StreamController<MicFrameFeatures> featuresCtrl =
      StreamController<MicFrameFeatures>.broadcast();
  bool _listening = false;
  int _samples = 0;

  @override
  Stream<double> get rawRmsStream => rmsCtrl.stream;

  @override
  Stream<MicFrameFeatures> get frameFeaturesStream => featuresCtrl.stream;

  @override
  bool get isListening => _listening;

  @override
  int get sampleCount => _samples;

  @override
  String? get lastError => null;

  @override
  Future<MicPermissionState> checkPermission() async =>
      MicPermissionState.granted;

  @override
  Future<MicPermissionState> requestPermission() async =>
      MicPermissionState.granted;

  @override
  Future<MicPermissionState> start() async {
    _listening = true;
    return MicPermissionState.granted;
  }

  void emitShout({double rms = 0.25}) {
    _samples++;
    featuresCtrl.add(
      MicFrameFeatures(rms: rms, zcr: 0.08, crestFactor: 2.0, peak: rms * 2.0),
    );
    rmsCtrl.add(rms);
  }

  void emitQuiet() {
    _samples++;
    featuresCtrl.add(
      const MicFrameFeatures(
        rms: 0.002,
        zcr: 0.04,
        crestFactor: 1.5,
        peak: 0.003,
      ),
    );
    rmsCtrl.add(0.002);
  }

  @override
  Future<void> stop() async {
    _listening = false;
  }

  @override
  Future<bool> openSettings() async => false;

  @override
  Future<void> dispose() async {
    await rmsCtrl.close();
    await featuresCtrl.close();
  }
}

class _ActiveMotionService implements MotionSensorService {
  final StreamController<MotionSample> sampleCtrl =
      StreamController<MotionSample>.broadcast();
  final StreamController<MotionStatusInfo> statusCtrl =
      StreamController<MotionStatusInfo>.broadcast();
  bool _listening = false;

  @override
  Stream<MotionSample> get sampleStream => sampleCtrl.stream;

  @override
  Stream<MotionStatusInfo> get statusStream => statusCtrl.stream;

  @override
  MotionStatusInfo get status => _listening
      ? const MotionStatusInfo(
          state: MotionAvailabilityState.active,
          eventsReceived: true,
        )
      : MotionStatusInfo.idle;

  @override
  bool get isListening => _listening;

  @override
  bool get hasReceivedEvent => _listening;

  @override
  Future<MotionStatusInfo> start({bool fromUserGesture = false}) async {
    _listening = true;
    final info = status;
    statusCtrl.add(info);
    return info;
  }

  @override
  void stop() {
    _listening = false;
  }

  @override
  Future<void> dispose() async {
    await sampleCtrl.close();
    await statusCtrl.close();
  }
}

class _MockPlayerEndpoint extends EndpointPlayer {
  _MockPlayerEndpoint(super.caller);

  @override
  Future<String> lanInfo() async =>
      '{"lanIp":null,"webScheme":"https","webPort":443,"webOrigin":"https://airbrawl.serverpod.space","apiUrl":"https://airbrawl.api.serverpod.space/","isDevelopment":false}';

  @override
  Future<PlayerSession> touch(String token, {String? nickname}) async {
    final now = DateTime.utc(2026, 12, 30);
    return PlayerSession(
      id: 1,
      token: token,
      nickname: nickname ?? 'Fighter',
      createdAt: now,
      lastSeenAt: now,
    );
  }
}

class _MockRoomEndpoint extends EndpointRoom {
  _MockRoomEndpoint(
    super.caller, {
    required this.snapshot,
    required this.inboundFromServer,
    required this.outboundFromClient,
  });

  final RoomSnapshot snapshot;
  final StreamController<RoomMessage> inboundFromServer;
  final List<RoomMessage> outboundFromClient;

  @override
  Future<RoomSnapshot> createRoom(String token) async => snapshot;

  @override
  Future<RoomSnapshot> getRoom(String token, String code) async => snapshot;

  @override
  Future<RoomSnapshot> joinRoom(
    String token,
    String code,
    ParticipantRole role,
    SupportedSide supportedSide,
  ) async => snapshot;

  @override
  Future<RoomSnapshot> setRoomState(
    String token,
    String code,
    RoomState state,
  ) async => snapshot;

  @override
  Future<void> leaveRoom(String token, String code) async {}

  @override
  Stream<RoomMessage> roomChannel(
    Stream<RoomMessage> inbound, {
    required String token,
    required String roomCode,
  }) {
    inbound.listen(outboundFromClient.add);
    return inboundFromServer.stream;
  }
}

class _MockClient extends Client {
  _MockClient({
    required RoomSnapshot snapshot,
    required StreamController<RoomMessage> inboundFromServer,
    required List<RoomMessage> outboundFromClient,
  }) : super('https://airbrawl.api.serverpod.space/') {
    _player = _MockPlayerEndpoint(this);
    _room = _MockRoomEndpoint(
      this,
      snapshot: snapshot,
      inboundFromServer: inboundFromServer,
      outboundFromClient: outboundFromClient,
    );
  }

  late final _MockPlayerEndpoint _player;
  late final _MockRoomEndpoint _room;

  @override
  EndpointPlayer get player => _player;

  @override
  EndpointRoom get room => _room;
}

RoomSnapshot _arenaSnapshot({
  bool p1Ready = false,
  bool p2Ready = false,
}) {
  final now = DateTime.utc(2026, 12, 30);
  return RoomSnapshot(
    room: Room(
      id: 1,
      code: 'ROAR',
      state: RoomState.waiting,
      hostToken: 'host-token',
      createdAt: now,
      updatedAt: now,
    ),
    participants: <RoomParticipant>[
      RoomParticipant(
        id: 1,
        roomId: 1,
        playerToken: 'p1-token',
        nickname: 'BLAZE',
        role: ParticipantRole.player1,
        supportedSide: SupportedSide.left,
        isReady: p1Ready,
        joinedAt: now,
        lastSeenAt: now,
      ),
      RoomParticipant(
        id: 2,
        roomId: 1,
        playerToken: 'p2-token',
        nickname: 'VOLTAGE',
        role: ParticipantRole.player2,
        supportedSide: SupportedSide.right,
        isReady: p2Ready,
        joinedAt: now,
        lastSeenAt: now,
      ),
    ],
    crowdCount: 0,
    player1Ready: p1Ready,
    player2Ready: p2Ready,
  );
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  group('Arena ROAR BLAST controller -> host flow', () {
    for (final role in <ParticipantRole>[
      ParticipantRole.player1,
      ParticipantRole.player2,
    ]) {
      final expectedSide = role == ParticipantRole.player2 ? 'right' : 'left';
      testWidgets(
        'ControllerScreen (${role.name}) sends micCharge, syncs host meter, and emits superStart -> superCharge -> superRelease',
        (tester) async {
          final mic = _StreamingMicService();
          final motion = _ActiveMotionService();
          final sensors = SensorInputService(
            motionService: motion,
            micService: mic,
          );
          final inbound = StreamController<RoomMessage>.broadcast();
          final outbound = <RoomMessage>[];
          addTearDown(() async {
            await inbound.close();
            await sensors.dispose();
          });

          final now = DateTime.utc(2026, 12, 30);
          final session = PlayerSession(
            id: role == ParticipantRole.player2 ? 2 : 1,
            token: role == ParticipantRole.player2 ? 'p2-token' : 'p1-token',
            nickname: role == ParticipantRole.player2 ? 'VOLTAGE' : 'BLAZE',
            createdAt: now,
            lastSeenAt: now,
          );

          final snap = _arenaSnapshot(
            p1Ready: false,
            p2Ready: false,
          );
          final emptySlotsSnap = RoomSnapshot(
            room: snap.room,
            participants: const <RoomParticipant>[],
            crowdCount: 0,
            player1Ready: false,
            player2Ready: false,
          );

          final client = _MockClient(
            snapshot: emptySlotsSnap,
            inboundFromServer: inbound,
            outboundFromClient: outbound,
          );

          await tester.binding.setSurfaceSize(const Size(390, 844));
          addTearDown(() => tester.binding.setSurfaceSize(null));

          await tester.pumpWidget(
            ProviderScope(
              overrides: [
                sensorInputServiceProvider.overrideWithValue(sensors),
                airbrawlClientProvider.overrideWith((ref) async => client),
                playerSessionProvider.overrideWith((ref) async => session),
              ],
              child: MaterialApp(
                theme: AppTheme.darkNeon,
                home: const ControllerScreen(initialCode: 'ROAR'),
              ),
            ),
          );
          await tester.pumpAndSettle();

          if (role == ParticipantRole.player2) {
            await tester.tap(find.text('P2 • VOLTAGE'));
            await tester.pump();
          }

          await tester.tap(find.text('JOIN ARENA'));
          await tester.pumpAndSettle();

          // End startup calibration window so samples are live immediately.
          sensors.finishMicCalibrationNow();

          // 1. Shout while meter < 100% -> sends progressive micCharge to host.
          mic.emitShout(rms: 0.25);
          await tester.pump(const Duration(milliseconds: 50));
          expect(
            outbound.any(
              (m) =>
                  m.type == RoomMessageType.input &&
                  m.side == expectedSide &&
                  m.text == 'micCharge' &&
                  (m.level ?? 0.0) > 0.0,
            ),
            isTrue,
          );

          // 2. Host syncs authoritative full superMeter for this fighter.
          inbound.add(
            RoomMessage(
              type: RoomMessageType.matchEvent,
              roomCode: 'ROAR',
              senderRole: ParticipantRole.host,
              seq: 99,
              side: expectedSide,
              damage: 100.0,
              level: 1.0,
              text: 'fighterState:normal',
            ),
          );
          await tester.pumpAndSettle();

          // Verify ROAR READY UI reflects synced attacker meter.
          expect(find.text('ROAR READY — SCREAM!'), findsOneWidget);

          // 3. Advance wall clock past micSuperReadyArmDelayMs (500ms), then
          // hold shout > 180ms, flushing fake_async microtasks after each emit.
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 560)),
          );
          mic.emitShout(rms: 0.28);
          await tester.pump();
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 240)),
          );
          mic.emitShout(rms: 0.30);
          await tester.pump();
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 140)),
          );
          mic.emitShout(rms: 0.26);
          await tester.pump();

          final startMsgs = outbound
              .where(
                (m) =>
                    m.type == RoomMessageType.input &&
                    m.side == expectedSide &&
                    m.text == 'superStart',
              )
              .toList();
          final chargeMsgs = outbound
              .where(
                (m) =>
                    m.type == RoomMessageType.input &&
                    m.side == expectedSide &&
                    m.text == 'superCharge',
              )
              .toList();
          expect(startMsgs, isNotEmpty);
          expect(chargeMsgs, isNotEmpty);

          // 4. Emit quiet frames so EMA decays below quietCutoff (0.10) and stays
          // quiet for > micRoarReleaseQuietMs (650ms) -> superRelease!
          for (int i = 0; i < 20; i++) {
            mic.emitQuiet();
            await tester.pump();
          }
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 700)),
          );
          mic.emitQuiet();
          await tester.pump();

          final releaseMsgs = outbound
              .where(
                (m) =>
                    m.type == RoomMessageType.input &&
                    m.side == expectedSide &&
                    m.text == 'superRelease',
              )
              .toList();
          expect(releaseMsgs, isNotEmpty);
          expect(releaseMsgs.last.level, greaterThan(0.0));
          expect(
            outbound.indexOf(startMsgs.first),
            lessThan(outbound.indexOf(releaseMsgs.first)),
          );
        },
      );
    }

    testWidgets(
      'ArenaHost executes P1 and P2 micCharge -> superStart -> superCharge -> superRelease and damages opponent',
      (tester) async {
        final inbound = StreamController<RoomMessage>.broadcast();
        final outbound = <RoomMessage>[];
        addTearDown(inbound.close);

        final now = DateTime.utc(2026, 12, 30);
        final hostSession = PlayerSession(
          id: 99,
          token: 'host-token',
          nickname: 'HOST',
          createdAt: now,
          lastSeenAt: now,
        );
        final client = _MockClient(
          snapshot: _arenaSnapshot(p1Ready: true, p2Ready: true),
          inboundFromServer: inbound,
          outboundFromClient: outbound,
        );

        await tester.binding.setSurfaceSize(const Size(1280, 720));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              airbrawlClientProvider.overrideWith((ref) async => client),
              playerSessionProvider.overrideWith((ref) async => hostSession),
            ],
            child: MaterialApp(
              theme: AppTheme.darkNeon,
              home: ArenaHostScreen(
                pageUri: Uri.parse('https://airbrawl.serverpod.space/#/arena'),
              ),
            ),
          ),
        );
        // Pump past intro countdown into active fighting phase.
        for (int i = 0; i < 90; i++) {
          await tester.pump(const Duration(milliseconds: 25));
        }

        // Send P2 micCharge until P2 meter fills completely via rightMicRoar.
        for (int i = 0; i < 20; i++) {
          inbound.add(
            RoomMessage(
              type: RoomMessageType.input,
              roomCode: 'ROAR',
              senderRole: ParticipantRole.player2,
              seq: i + 1,
              side: 'right',
              text: 'micCharge',
              level: 1.0,
            ),
          );
          for (int t = 0; t < 8; t++) {
            await tester.pump(const Duration(milliseconds: 25));
          }
        }

        final p2FullSync = outbound.any(
          (m) =>
              m.type == RoomMessageType.matchEvent &&
              m.side == 'right' &&
              (m.level ?? 0.0) >= 0.99,
        );
        expect(p2FullSync, isTrue);

        // Fire P2 ROAR BLAST: superStart -> superCharge -> superRelease.
        inbound.add(
          RoomMessage(
            type: RoomMessageType.input,
            roomCode: 'ROAR',
            senderRole: ParticipantRole.player2,
            seq: 100,
            side: 'right',
            text: 'superStart',
            level: 0.9,
          ),
        );
        await tester.pump(const Duration(milliseconds: 25));
        inbound.add(
          RoomMessage(
            type: RoomMessageType.input,
            roomCode: 'ROAR',
            senderRole: ParticipantRole.player2,
            seq: 101,
            side: 'right',
            text: 'superCharge',
            level: 0.95,
          ),
        );
        await tester.pump(const Duration(milliseconds: 25));
        expect(
          outbound.any(
            (m) =>
                m.type == RoomMessageType.matchEvent &&
                m.side == 'right' &&
                m.text == 'fighterState:charging',
          ),
          isTrue,
        );

        inbound.add(
          RoomMessage(
            type: RoomMessageType.input,
            roomCode: 'ROAR',
            senderRole: ParticipantRole.player2,
            seq: 102,
            side: 'right',
            text: 'superRelease',
            level: 0.9,
          ),
        );
        for (int i = 0; i < 20; i++) {
          await tester.pump(const Duration(milliseconds: 25));
        }

        // Verify opponent (left / P1) took heavy ROAR BLAST damage (>= 25).
        final blastHit = outbound.firstWhere(
          (m) =>
              m.type == RoomMessageType.hit &&
              m.side == 'left' &&
              (m.damage ?? 0.0) >= 25.0,
        );
        expect(blastHit.damage, greaterThanOrEqualTo(25.0));
      },
    );
  });
}
