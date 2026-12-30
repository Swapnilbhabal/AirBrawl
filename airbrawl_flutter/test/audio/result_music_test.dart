import 'dart:async';

import 'package:airbrawl/core/theme/app_theme.dart';
import 'package:airbrawl/features/arena/arena_host_screen.dart';
import 'package:airbrawl/features/arena/controller_screen.dart';
import 'package:airbrawl/features/audio/audio_service.dart';
import 'package:airbrawl/features/audio/sfx_synth.dart';
import 'package:airbrawl/features/engine/core/engine_models.dart';
import 'package:airbrawl/features/sensors/mic_level_interface.dart';
import 'package:airbrawl/features/sensors/motion_sensor_interface.dart';
import 'package:airbrawl/features/sensors/sensor_input_service.dart';
import 'package:airbrawl/features/solo/solo_result_screen.dart';
import 'package:airbrawl/providers/audio_providers.dart';
import 'package:airbrawl/providers/backend_providers.dart';
import 'package:airbrawl/providers/sensor_providers.dart';
import 'package:airbrawl_client/airbrawl_client.dart';
// Serverpod's Flutter packages still build on package:flutter/material.dart.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _RecordingAudioService extends AudioService {
  final List<bool> resultThemeCalls = <bool>[];
  int stopResultThemeCalls = 0;

  @override
  Future<void> playResultTheme({required bool won}) async {
    resultThemeCalls.add(won);
  }

  @override
  Future<void> stopResultTheme() async {
    stopResultThemeCalls++;
  }

  @override
  Future<void> playMusic(SfxId track) async {}

  @override
  Future<void> playSfx(
    SfxId id, {
    double volumeScale = 1.0,
    bool jitterPitch = true,
    double pan = 0.0,
  }) async {}

  @override
  Future<void> startCrowdAmbience() async {}

  @override
  Future<void> stopCrowdAmbience() async {}

  @override
  Future<void> stopRoarChargeLoop({bool keepDucked = false}) async {}

  @override
  Future<void> stopAllFightLoops() async {}

  @override
  Future<void> playWhoosh({double pan = 0.0}) async {}

  @override
  Future<void> dispose() async {}
}

class _FakeMicService implements MicLevelService {
  final StreamController<double> _rms = StreamController<double>.broadcast();
  final StreamController<MicFrameFeatures> _features =
      StreamController<MicFrameFeatures>.broadcast();

  @override
  Stream<double> get rawRmsStream => _rms.stream;

  @override
  Stream<MicFrameFeatures> get frameFeaturesStream => _features.stream;

  @override
  bool get isListening => false;

  @override
  int get sampleCount => 0;

  @override
  String? get lastError => null;

  @override
  Future<MicPermissionState> checkPermission() async =>
      MicPermissionState.unavailable;

  @override
  Future<MicPermissionState> requestPermission() async =>
      MicPermissionState.denied;

  @override
  Future<MicPermissionState> start() async => MicPermissionState.unavailable;

  @override
  Future<void> stop() async {}

  @override
  Future<bool> openSettings() async => false;

  @override
  Future<void> dispose() async {
    await _rms.close();
    await _features.close();
  }
}

class _FakeMotionService implements MotionSensorService {
  final StreamController<MotionSample> _samples =
      StreamController<MotionSample>.broadcast();
  final StreamController<MotionStatusInfo> _status =
      StreamController<MotionStatusInfo>.broadcast();

  @override
  Stream<MotionSample> get sampleStream => _samples.stream;

  @override
  Stream<MotionStatusInfo> get statusStream => _status.stream;

  @override
  MotionStatusInfo get status =>
      const MotionStatusInfo(state: MotionAvailabilityState.active);

  @override
  bool get isListening => true;

  @override
  bool get hasReceivedEvent => true;

  @override
  Future<MotionStatusInfo> start({bool fromUserGesture = false}) async =>
      status;

  @override
  void stop() {}

  @override
  Future<void> dispose() async {
    await _samples.close();
    await _status.close();
  }
}

class _MockPlayerEndpoint extends EndpointPlayer {
  _MockPlayerEndpoint(super.caller);

  @override
  Future<String> lanInfo() async =>
      '{"lanIp":"","apiUrl":"https://airbrawl.api.serverpod.space/","webOrigin":"https://airbrawl.serverpod.space","isDevelopment":false}';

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

class _MockMatchEndpoint extends EndpointMatch {
  _MockMatchEndpoint(super.caller);

  @override
  Future<MatchRecord> saveMatch(String token, MatchDraft draft) async {
    return MatchRecord(
      id: 1,
      mode: draft.mode,
      roomCode: draft.roomCode,
      leftName: draft.leftName,
      rightName: draft.rightName,
      winnerSide: draft.winnerSide,
      damageDealt: draft.damageDealt,
      damageTaken: draft.damageTaken,
      maxChargeLevel: draft.maxChargeLevel,
      superMovesLanded: draft.superMovesLanded,
      roundsWon: draft.roundsWon,
      roundsLost: draft.roundsLost,
      durationSeconds: draft.durationSeconds,
      score: 1000,
      playerToken: token,
      createdAt: DateTime.utc(2026, 12, 30),
    );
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
    _match = _MockMatchEndpoint(this);
  }

  late final _MockPlayerEndpoint _player;
  late final _MockRoomEndpoint _room;
  late final _MockMatchEndpoint _match;

  @override
  EndpointPlayer get player => _player;

  @override
  EndpointRoom get room => _room;

  @override
  EndpointMatch get match => _match;
}

MatchSummary _summaryForWinner(FighterSide winnerSide) => MatchSummary(
  leftName: 'BLAZE',
  rightName: 'VOLTAGE',
  winnerSide: winnerSide,
  damageDealt: winnerSide == FighterSide.left ? 200 : 80,
  damageTaken: winnerSide == FighterSide.left ? 80 : 200,
  maxChargeLevel: 0.5,
  superMovesLanded: 1,
  roundsWon: winnerSide == FighterSide.left ? 2 : 0,
  roundsLost: winnerSide == FighterSide.left ? 0 : 2,
  durationSeconds: 30,
  durationTicks: 1800,
  inputRecords: const <InputRecord>[],
  isQuickMatch: false,
  opponentLabel: 'VOLTAGE',
);

RoomSnapshot _arenaSnapshot({
  bool p1Ready = true,
  bool p2Ready = true,
  bool includeParticipants = true,
}) {
  final now = DateTime.utc(2026, 12, 30);
  return RoomSnapshot(
    room: Room(
      id: 1,
      code: 'WINR',
      state: RoomState.waiting,
      hostToken: 'host-token',
      createdAt: now,
      updatedAt: now,
    ),
    participants: includeParticipants
        ? <RoomParticipant>[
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
          ]
        : const <RoomParticipant>[],
    crowdCount: 0,
    player1Ready: p1Ready,
    player2Ready: p2Ready,
  );
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  group('AudioService.resultThemeForMatch', () {
    test(
      'Practice Match (viewer=left) plays victory for Blaze and defeat for Voltage NPC',
      () {
        expect(
          AudioService.resultThemeForMatch(
            winnerSide: FighterSide.left,
            viewerSide: FighterSide.left,
          ),
          SfxId.victoryTheme,
        );
        expect(
          AudioService.resultThemeForMatch(
            winnerSide: FighterSide.right,
            viewerSide: FighterSide.left,
          ),
          SfxId.defeatTheme,
        );
      },
    );

    test(
      'Arena Host (viewer=null) plays victory theme for either Blaze or Voltage win',
      () {
        expect(
          AudioService.resultThemeForMatch(winnerSide: FighterSide.left),
          SfxId.victoryTheme,
        );
        expect(
          AudioService.resultThemeForMatch(winnerSide: FighterSide.right),
          SfxId.victoryTheme,
        );
      },
    );

    test(
      'Arena Controllers play victory for winner and defeat for loser regardless of P1/P2',
      () {
        expect(
          AudioService.resultThemeForMatch(
            winnerSide: FighterSide.left,
            viewerSide: FighterSide.left,
          ),
          SfxId.victoryTheme,
        );
        expect(
          AudioService.resultThemeForMatch(
            winnerSide: FighterSide.left,
            viewerSide: FighterSide.right,
          ),
          SfxId.defeatTheme,
        );
        expect(
          AudioService.resultThemeForMatch(
            winnerSide: FighterSide.right,
            viewerSide: FighterSide.right,
          ),
          SfxId.victoryTheme,
        );
        expect(
          AudioService.resultThemeForMatch(
            winnerSide: FighterSide.right,
            viewerSide: FighterSide.left,
          ),
          SfxId.defeatTheme,
        );
      },
    );
  });

  group('Practice Match result music', () {
    for (final winner in <FighterSide>[FighterSide.left, FighterSide.right]) {
      testWidgets(
        'SoloResultScreen plays ${winner == FighterSide.left ? 'victory' : 'defeat'} when ${winner.name} wins',
        (tester) async {
          final audio = _RecordingAudioService();
          final inbound = StreamController<RoomMessage>.broadcast();
          addTearDown(inbound.close);
          final client = _MockClient(
            snapshot: _arenaSnapshot(),
            inboundFromServer: inbound,
            outboundFromClient: <RoomMessage>[],
          );
          final now = DateTime.utc(2026, 12, 30);
          final session = PlayerSession(
            id: 1,
            token: 'solo-token',
            nickname: 'BLAZE',
            createdAt: now,
            lastSeenAt: now,
          );

          await tester.pumpWidget(
            ProviderScope(
              overrides: [
                audioServiceProvider.overrideWithValue(audio),
                airbrawlClientProvider.overrideWith((ref) async => client),
                playerSessionProvider.overrideWith((ref) async => session),
              ],
              child: MaterialApp(
                theme: AppTheme.darkNeon,
                home: SoloResultScreen(summary: _summaryForWinner(winner)),
              ),
            ),
          );
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 100));

          expect(audio.resultThemeCalls, <bool>[winner == FighterSide.left]);
        },
      );
    }
  });

  group('Arena Host result music & matchEnd broadcast', () {
    for (final winningRole in <ParticipantRole>[
      ParticipantRole.player1,
      ParticipantRole.player2,
    ]) {
      final expectedSide = winningRole == ParticipantRole.player2
          ? 'right'
          : 'left';
      final expectedWinnerName = winningRole == ParticipantRole.player2
          ? 'VOLTAGE'
          : 'BLAZE';

      testWidgets(
        'ArenaHost plays victory theme and broadcasts matchEnd:$expectedSide when $expectedWinnerName wins',
        (tester) async {
          final audio = _RecordingAudioService();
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
                audioServiceProvider.overrideWithValue(audio),
                airbrawlClientProvider.overrideWith((ref) async => client),
                playerSessionProvider.overrideWith((ref) async => hostSession),
              ],
              child: MaterialApp(
                theme: AppTheme.darkNeon,
                home: ArenaHostScreen(
                  pageUri: Uri.parse(
                    'https://airbrawl.serverpod.space/#/arena',
                  ),
                ),
              ),
            ),
          );

          // Advance past intro countdown into fighting phase.
          for (int i = 0; i < 90; i++) {
            await tester.pump(const Duration(milliseconds: 25));
          }

          // Drive the winning player with heavy uppercuts (spaced for stamina)
          // until best-of-3 ends (includes roundOver slow-mo + round 2 intro).
          int seq = 0;
          for (int step = 0; step < 900; step++) {
            if (find.text('REMATCH').evaluate().isNotEmpty) break;
            if (step % 18 == 0) {
              inbound.add(
                RoomMessage(
                  type: RoomMessageType.input,
                  roomCode: 'WINR',
                  senderRole: winningRole,
                  seq: ++seq,
                  side: expectedSide,
                  punchKind: 'uppercut',
                  tier: 'heavy',
                ),
              );
            }
            await tester.pump(const Duration(milliseconds: 35));
          }

          expect(find.text('$expectedWinnerName WINS!'), findsOneWidget);
          expect(audio.resultThemeCalls, <bool>[true]);

          final matchEndMsgs = outbound
              .where(
                (m) =>
                    m.type == RoomMessageType.matchEvent &&
                    m.text == 'matchEnd:$expectedSide' &&
                    m.side == expectedSide,
              )
              .toList();
          expect(matchEndMsgs, hasLength(1));

          final stopsBeforeRematch = audio.stopResultThemeCalls;
          await tester.tap(find.text('REMATCH'));
          await tester.pump();
          expect(audio.stopResultThemeCalls, greaterThan(stopsBeforeRematch));
        },
      );
    }
  });

  group('Arena Controller result music', () {
    for (final role in <ParticipantRole>[
      ParticipantRole.player1,
      ParticipantRole.player2,
    ]) {
      final mySide = role == ParticipantRole.player2 ? 'right' : 'left';
      final oppSide = mySide == 'left' ? 'right' : 'left';

      testWidgets(
        'ControllerScreen (${role.name}) plays victory when self wins, defeat when opponent wins, and dedupes',
        (tester) async {
          final audio = _RecordingAudioService();
          final sensors = SensorInputService(
            motionService: _FakeMotionService(),
            micService: _FakeMicService(),
          );
          final inbound = StreamController<RoomMessage>.broadcast();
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
          final client = _MockClient(
            snapshot: _arenaSnapshot(includeParticipants: false),
            inboundFromServer: inbound,
            outboundFromClient: <RoomMessage>[],
          );

          await tester.binding.setSurfaceSize(const Size(390, 844));
          addTearDown(() => tester.binding.setSurfaceSize(null));

          await tester.pumpWidget(
            ProviderScope(
              overrides: [
                audioServiceProvider.overrideWithValue(audio),
                sensorInputServiceProvider.overrideWithValue(sensors),
                airbrawlClientProvider.overrideWith((ref) async => client),
                playerSessionProvider.overrideWith((ref) async => session),
              ],
              child: MaterialApp(
                theme: AppTheme.darkNeon,
                home: const ControllerScreen(initialCode: 'WINR'),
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

          // 1. Self wins + duplicate packet -> only ONE victory playback.
          inbound.add(
            RoomMessage(
              type: RoomMessageType.matchEvent,
              roomCode: 'WINR',
              senderRole: ParticipantRole.host,
              seq: 1,
              side: mySide,
              text: 'matchEnd:$mySide',
            ),
          );
          inbound.add(
            RoomMessage(
              type: RoomMessageType.matchEvent,
              roomCode: 'WINR',
              senderRole: ParticipantRole.host,
              seq: 2,
              side: mySide,
              text: 'matchEnd:$mySide',
            ),
          );
          await tester.pump();
          expect(audio.resultThemeCalls, <bool>[true]);

          // 2. Rematch reset stops result theme and re-arms for the next match.
          final stopsBeforeReset = audio.stopResultThemeCalls;
          inbound.add(
            RoomMessage(
              type: RoomMessageType.matchEvent,
              roomCode: 'WINR',
              senderRole: ParticipantRole.host,
              seq: 3,
              text: 'reset',
            ),
          );
          await tester.pump();
          expect(audio.stopResultThemeCalls, greaterThan(stopsBeforeReset));

          // 3. Opponent wins -> defeat playback once.
          inbound.add(
            RoomMessage(
              type: RoomMessageType.matchEvent,
              roomCode: 'WINR',
              senderRole: ParticipantRole.host,
              seq: 4,
              side: oppSide,
              text: 'matchEnd:$oppSide',
            ),
          );
          await tester.pump();
          expect(audio.resultThemeCalls, <bool>[true, false]);
        },
      );
    }
  });
}
