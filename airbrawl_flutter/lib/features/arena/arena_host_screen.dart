import 'dart:async';

import 'package:airbrawl/core/api/lan_url_helper.dart';
import 'package:airbrawl/core/config/combat_config.dart';
import 'package:airbrawl/core/config/demo_config.dart';
import 'package:airbrawl/core/theme/app_theme.dart';
import 'package:airbrawl/features/audio/audio_service.dart';
import 'package:airbrawl/features/audio/sfx_synth.dart';
import 'package:airbrawl/features/engine/core/combat_layout.dart';
import 'package:airbrawl/features/engine/core/engine_models.dart';
import 'package:airbrawl/features/engine/core/fight_engine.dart';
import 'package:airbrawl/features/engine/core/input_source.dart';
import 'package:airbrawl/features/engine/core/sparring_bot.dart';
import 'package:airbrawl/features/engine/render/arena_painter.dart';
import 'package:airbrawl/features/engine/render/sprite_fighter_skin.dart';
import 'package:airbrawl/providers/audio_providers.dart';
import 'package:airbrawl/providers/backend_providers.dart';
import 'package:airbrawl/widgets/keycap_hint.dart';
import 'package:airbrawl_client/airbrawl_client.dart';
import 'package:flutter/foundation.dart';
// Serverpod's Flutter packages still build on package:flutter/material.dart.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:qr_flutter/qr_flutter.dart';

enum _HostPhase { lobby, fighting, results }

/// Authoritative Big-Screen Arena Host (`/arena`).
/// Runs the 60 Hz fight engine, plays all SFX/music, displays QR code + room
/// code + fighter slots + Crowd Roar meters, relays hit haptics back to
/// controllers, supports `SIMULATE PLAYERS` + dual keyboard (`P1: W/A/D S SPACE`
/// & `P2: ↑/←/→ ↓ ENTER`), and saves Arena matches to PostgreSQL.
class ArenaHostScreen extends ConsumerStatefulWidget {
  const ArenaHostScreen({super.key, this.pageUri});

  /// Optional page URI override used in tests; defaults to `Uri.base`.
  final Uri? pageUri;

  @override
  ConsumerState<ArenaHostScreen> createState() => _ArenaHostScreenState();
}

class _ArenaHostScreenState extends ConsumerState<ArenaHostScreen>
    with SingleTickerProviderStateMixin {
  final FocusNode _focusNode = FocusNode();
  final KeyboardInput _p1Input = KeyboardInput();
  final KeyboardInput _p2Input = KeyboardInput();
  final ArenaParticlePool _particles = ArenaParticlePool(capacity: 150);
  final ArenaBackdropCache _backdropCache = ArenaBackdropCache();
  final SpriteFighterSkin _skin = SpriteFighterSkin.shared;
  final ValueNotifier<int> _repaintTick = ValueNotifier<int>(0);

  late final AudioService _audio;
  Ticker? _ticker;
  Duration? _lastElapsed;
  double _accumulator = 0.0;

  _HostPhase _phase = _HostPhase.lobby;
  bool _creatingRoom = false;
  bool _reconnectingChannel = false;
  int _roomGeneration = 0;
  bool _simulatingPlayers = false;
  String? _error;
  String? _roomCode;
  String _p1Name = 'WAITING...';
  String _p2Name = 'WAITING...';
  bool _p1Ready = false;
  bool _p2Ready = false;
  static const int _micRoarStaleMs = 600;
  static const int _fighterStateSyncIntervalMs = 120;

  int _crowdCount = 0;
  double _leftRoar = 0.0;
  double _rightRoar = 0.0;
  double _leftMicRoar = 0.0;
  double _rightMicRoar = 0.0;
  int _leftMicRoarAtMs = 0;
  int _rightMicRoarAtMs = 0;
  int _lastStateSyncMs = 0;
  int _diagMicChargeCount = 0;
  int _diagStateSyncCount = 0;
  int _seq = 0;

  FightEngine? _engine;
  FighterPose _prevLeftPose = FighterPose.idle;
  FighterPose _prevRightPose = FighterPose.idle;
  MatchSummary? _lastSummary;
  int? _savedScore;
  Size _canvasSize = const Size(1280, 720);
  ServerLanInfo? _lanInfo;

  StreamController<RoomMessage>? _outbound;
  StreamSubscription<RoomMessage>? _inboundSub;
  Client? _client;
  String? _token;

  @override
  void initState() {
    super.initState();
    _audio = ref.read(audioServiceProvider);
    unawaited(_audio.playMusic(SfxId.menuMusic));
    unawaited(_createRoom());
  }

  Uri get _effectivePageUri => widget.pageUri ?? Uri.base;

  bool get _isDeployedSession =>
      LanUrlHelper.isDeployedOrigin(_effectivePageUri) ||
      _lanInfo?.isDevelopment == false;

  bool get _hasValidRoom => LanUrlHelper.isValidRoomCode(_roomCode);

  void _closeChannel() {
    final sub = _inboundSub;
    final out = _outbound;
    _inboundSub = null;
    _outbound = null;
    // Do not await cancel()/close(): a dropped WebSocket or unlistened
    // single-subscription outbound stream can stall teardown indefinitely,
    // while _roomGeneration guarantees stale callbacks are ignored.
    if (sub != null) unawaited(sub.cancel());
    if (out != null && !out.isClosed) unawaited(out.close());
  }

  Future<void> _safeLeaveRoom(Client client, String token, String code) async {
    try {
      await client.room.leaveRoom(token, code);
    } catch (_) {}
  }

  void _openChannelForRoom({
    required Client client,
    required String token,
    required String code,
    required int generation,
  }) {
    final outbound = StreamController<RoomMessage>();
    _outbound = outbound;
    final inbound = client.room.roomChannel(
      outbound.stream,
      token: token,
      roomCode: code,
    );
    _inboundSub = inbound.listen(
      _handleRoomMessage,
      onError: (e) {
        if (!mounted || generation != _roomGeneration) return;
        setState(() => _error = 'Live stream error: $e');
      },
      onDone: () {
        if (!mounted || generation != _roomGeneration) return;
        if (_hasValidRoom && _error == null && _phase != _HostPhase.results) {
          setState(
            () => _error = 'Live stream disconnected — tap Retry to reconnect.',
          );
        }
      },
    );
  }

  Future<void> _retry() async {
    if (_creatingRoom || _reconnectingChannel) return;
    if (_hasValidRoom && _client != null && _token != null) {
      await _reconnectRoomChannel();
      return;
    }
    await _createRoom(forceNew: false);
  }

  Future<void> _reconnectRoomChannel() async {
    if (_reconnectingChannel || _creatingRoom) return;
    final client = _client;
    final token = _token;
    final code = _roomCode;
    if (client == null ||
        token == null ||
        !LanUrlHelper.isValidRoomCode(code)) {
      await _createRoom(forceNew: false);
      return;
    }

    final gen = ++_roomGeneration;
    if (mounted) {
      setState(() {
        _reconnectingChannel = true;
        _error = null;
      });
    }

    try {
      _closeChannel();
      if (!mounted || gen != _roomGeneration) return;

      _openChannelForRoom(
        client: client,
        token: token,
        code: code!,
        generation: gen,
      );

      if (mounted && gen == _roomGeneration) {
        setState(() {
          _reconnectingChannel = false;
          _error = null;
        });
      }
      await _refreshSnapshot();
    } catch (e) {
      if (mounted && gen == _roomGeneration) {
        setState(() {
          _reconnectingChannel = false;
          _error = 'Could not reconnect live stream — tap Retry.\n$e';
        });
      }
    }
  }

  Future<void> _createRoom({bool forceNew = false}) async {
    if (_creatingRoom) return;
    if (!forceNew && _hasValidRoom) {
      await _reconnectRoomChannel();
      return;
    }

    final prevClient = _client;
    final prevToken = _token;
    final prevCode = _roomCode;
    final gen = ++_roomGeneration;

    if (mounted) {
      setState(() {
        _creatingRoom = true;
        _reconnectingChannel = false;
        _error = null;
        if (forceNew) {
          _roomCode = null;
        }
      });
    }

    try {
      _closeChannel();
      if (!mounted || gen != _roomGeneration) return;

      if (forceNew &&
          prevClient != null &&
          prevToken != null &&
          LanUrlHelper.isValidRoomCode(prevCode)) {
        unawaited(_safeLeaveRoom(prevClient, prevToken, prevCode!));
      }

      final client = await ref.read(airbrawlClientProvider.future);
      if (!mounted || gen != _roomGeneration) return;
      final session = await ref.read(playerSessionProvider.future);
      if (!mounted || gen != _roomGeneration) return;
      _client = client;
      _token = session.token;

      ServerLanInfo? detectedLan;
      if (!LanUrlHelper.isDeployedOrigin(_effectivePageUri)) {
        try {
          detectedLan = ServerLanInfo.tryParseJson(
            await client.player.lanInfo(),
          );
        } catch (_) {}
        if (!mounted || gen != _roomGeneration) return;
      }

      final snapshot = await client.room.createRoom(session.token);
      if (!mounted || gen != _roomGeneration) return;
      final code = snapshot.room.code.trim().toUpperCase();
      if (!LanUrlHelper.isValidRoomCode(code)) {
        throw StateError('Server returned an invalid room code: "$code"');
      }

      // Persist the valid room code before opening the live stream so a
      // transient channel failure can reconnect instead of creating a duplicate.
      setState(() {
        _roomCode = code;
        _lanInfo = detectedLan;
        _applySnapshot(snapshot);
      });

      try {
        _openChannelForRoom(
          client: client,
          token: session.token,
          code: code,
          generation: gen,
        );
      } catch (streamErr) {
        if (mounted && gen == _roomGeneration) {
          setState(() {
            _creatingRoom = false;
            _error =
                'Room created, but live stream failed — tap Retry to reconnect.\n$streamErr';
          });
        }
        return;
      }

      if (mounted && gen == _roomGeneration) {
        setState(() {
          _creatingRoom = false;
        });
      }
    } catch (e) {
      if (mounted && gen == _roomGeneration) {
        setState(() {
          _roomCode = null;
          _creatingRoom = false;
          _error = _isDeployedSession
              ? 'Could not create an arena room. Check your connection and tap Retry.\n$e'
              : 'Server unreachable — you can still click SIMULATE PLAYERS!\n$e';
        });
      }
    }
  }

  void _applySnapshot(RoomSnapshot snap) {
    String p1 = 'WAITING...';
    String p2 = 'WAITING...';
    for (final p in snap.participants) {
      if (p.role == ParticipantRole.player1) p1 = p.nickname;
      if (p.role == ParticipantRole.player2) p2 = p.nickname;
    }
    _p1Name = p1;
    _p2Name = p2;
    _p1Ready = snap.player1Ready;
    _p2Ready = snap.player2Ready;
    _crowdCount = snap.crowdCount;

    if (_phase == _HostPhase.lobby && _p1Ready && _p2Ready) {
      _startFight(simulated: false);
    }
  }

  void _handleRoomMessage(RoomMessage msg) {
    if (!mounted) return;
    if (msg.type == RoomMessageType.roomState) {
      unawaited(_refreshSnapshot());
      return;
    }
    if (msg.type == RoomMessageType.roarUpdate) {
      setState(() {
        _leftRoar = (msg.leftRoar ?? 0.0).clamp(0.0, 1.0);
        _rightRoar = (msg.rightRoar ?? 0.0).clamp(0.0, 1.0);
        if (msg.crowdCount != null) _crowdCount = msg.crowdCount!;
      });
      return;
    }
    if (_phase != _HostPhase.fighting) {
      if (msg.type == RoomMessageType.input &&
          (msg.text == 'micCharge' ||
              msg.text == 'superStart' ||
              msg.text == 'superCharge' ||
              msg.text == 'superRelease')) {
        debugPrint(
          '[AirBrawlMicDiag][host] IGNORED ${msg.text} role=${msg.senderRole.name} '
          'phase=${_phase.name}',
        );
      }
      return;
    }

    final isPlayer2 = msg.senderRole == ParticipantRole.player2;
    final target = isPlayer2 ? _p2Input : _p1Input;
    if (msg.type == RoomMessageType.guard) {
      target.push(
        msg.text == 'on' ? FighterAction.guardOn() : FighterAction.guardOff(),
      );
      return;
    }
    if (msg.type == RoomMessageType.input) {
      if (msg.text == 'superStart') {
        debugPrint(
          '[AirBrawlMicDiag][host] RX superStart role=${msg.senderRole.name} '
          'level=${msg.level?.toStringAsFixed(3)}',
        );
        if (isPlayer2) {
          _rightMicRoar = 0.0;
          _rightMicRoarAtMs = 0;
        } else {
          _leftMicRoar = 0.0;
          _leftMicRoarAtMs = 0;
        }
        target.push(FighterAction.superStart());
      } else if (msg.text == 'superCharge') {
        target.push(
          FighterAction.superCharge((msg.level ?? 0.0).clamp(0.0, 1.0)),
        );
      } else if (msg.text == 'superRelease') {
        debugPrint(
          '[AirBrawlMicDiag][host] RX superRelease role=${msg.senderRole.name} '
          'level=${msg.level?.toStringAsFixed(3)}',
        );
        if (isPlayer2) {
          _rightMicRoar = 0.0;
          _rightMicRoarAtMs = 0;
        } else {
          _leftMicRoar = 0.0;
          _leftMicRoarAtMs = 0;
        }
        target.push(FighterAction.superRelease(msg.level ?? 0.75));
      } else if (msg.text == 'micCharge') {
        final level = (msg.level ?? 0.0).isFinite
            ? (msg.level ?? 0.0).clamp(0.0, 1.0)
            : 0.0;
        final nowMs = DateTime.now().millisecondsSinceEpoch;
        _diagMicChargeCount++;
        if (_diagMicChargeCount == 1 ||
            _diagMicChargeCount % 10 == 0 ||
            level > 0.0) {
          debugPrint(
            '[AirBrawlMicDiag][host] RX micCharge #$_diagMicChargeCount '
            'role=${msg.senderRole.name} level=${level.toStringAsFixed(3)}',
          );
        }
        if (isPlayer2) {
          _rightMicRoar = level;
          _rightMicRoarAtMs = nowMs;
        } else {
          _leftMicRoar = level;
          _leftMicRoarAtMs = nowMs;
        }
      } else if (msg.punchKind != null) {
        final kind = PunchKind.values.firstWhere(
          (k) => k.name == msg.punchKind,
          orElse: () => PunchKind.straight,
        );
        final tier = PunchTier.values.firstWhere(
          (t) => t.name == msg.tier,
          orElse: () => PunchTier.medium,
        );
        target.push(FighterAction.punch(kind, tier));
      }
    }
  }

  Future<void> _safeSetRoomState(
    Client client,
    String token,
    String code,
    RoomState state,
  ) async {
    try {
      await client.room.setRoomState(token, code, state);
    } catch (_) {}
  }

  Future<void> _refreshSnapshot() async {
    final client = _client;
    final token = _token;
    final code = _roomCode;
    if (client == null || token == null || code == null) return;
    try {
      final snap = await client.room.getRoom(token, code);
      if (mounted) setState(() => _applySnapshot(snap));
    } catch (_) {}
  }

  void _startFight({required bool simulated}) {
    _simulatingPlayers = simulated;
    _p1Input.clear();
    _p2Input.clear();
    _leftMicRoar = 0.0;
    _rightMicRoar = 0.0;
    _leftMicRoarAtMs = 0;
    _rightMicRoarAtMs = 0;
    _lastStateSyncMs = 0;

    final leftSource = simulated
        ? BotInput(SparringBot(difficulty: BotDifficulty.medium, seed: 42))
        : _p1Input;
    final rightSource = simulated
        ? BotInput(SparringBot(difficulty: BotDifficulty.hard, seed: 84))
        : _p2Input;

    _engine = FightEngine(
      leftInput: leftSource,
      rightInput: rightSource,
      leftName: simulated
          ? 'BLAZE (BOT)'
          : (_p1Name == 'WAITING...' ? 'BLAZE' : _p1Name),
      rightName: simulated
          ? 'VOLTAGE (BOT)'
          : (_p2Name == 'WAITING...' ? 'VOLTAGE' : _p2Name),
      quickMatch: DemoConfig.quickMatch,
    );

    if (_client != null && _token != null && _roomCode != null) {
      unawaited(
        _safeSetRoomState(_client!, _token!, _roomCode!, RoomState.live),
      );
      _sendHostEvent(
        RoomMessage(
          type: RoomMessageType.matchEvent,
          roomCode: _roomCode!,
          senderRole: ParticipantRole.host,
          seq: ++_seq,
          text: 'reset',
        ),
      );
    }

    unawaited(_audio.stopResultTheme());
    unawaited(_audio.playSfx(SfxId.fightBellHorn, jitterPitch: false));
    unawaited(_audio.playMusic(SfxId.battleMusic));
    unawaited(_audio.startCrowdAmbience());

    _ticker?.stop();
    _lastElapsed = null;
    _accumulator = 0.0;
    (_ticker ??= createTicker(_onTick)).start();

    setState(() {
      _phase = _HostPhase.fighting;
      _savedScore = null;
    });
    _focusNode.requestFocus();
  }

  void _onTick(Duration elapsed) {
    final prev = _lastElapsed;
    _lastElapsed = elapsed;
    final engine = _engine;
    if (prev == null || engine == null || _phase != _HostPhase.fighting) return;

    final rawDt = (elapsed - prev).inMicroseconds / 1000000.0;
    _accumulator += rawDt.clamp(0.0, 0.05);

    while (_accumulator >= CombatConfig.fixedDtSeconds) {
      final nowMs = DateTime.now().millisecondsSinceEpoch;
      if (_leftMicRoar > 0.0 && nowMs - _leftMicRoarAtMs > _micRoarStaleMs) {
        _leftMicRoar = 0.0;
      }
      if (_rightMicRoar > 0.0 && nowMs - _rightMicRoarAtMs > _micRoarStaleMs) {
        _rightMicRoar = 0.0;
      }
      engine.step(
        leftCrowdRoar: _leftRoar,
        rightCrowdRoar: _rightRoar,
        leftMicRoar: _leftMicRoar,
        rightMicRoar: _rightMicRoar,
      );
      if (_audio.isChargeLoopActive &&
          engine.state.left.pose != FighterPose.charging &&
          engine.state.right.pose != FighterPose.charging) {
        unawaited(_audio.stopRoarChargeLoop());
      }
      if (engine.state.left.pose == FighterPose.punchActive &&
          _prevLeftPose != FighterPose.punchActive) {
        unawaited(_audio.playWhoosh(pan: -0.45));
      }
      if (engine.state.right.pose == FighterPose.punchActive &&
          _prevRightPose != FighterPose.punchActive) {
        unawaited(_audio.playWhoosh(pan: 0.45));
      }
      _prevLeftPose = engine.state.left.pose;
      _prevRightPose = engine.state.right.pose;
      _handleFightEvents(engine);
      if (nowMs - _lastStateSyncMs >= _fighterStateSyncIntervalMs) {
        _broadcastFighterStates(engine, nowMs: nowMs);
      }
      _particles.update(CombatConfig.fixedDtSeconds);
      _accumulator -= CombatConfig.fixedDtSeconds;

      if (engine.isMatchOver) {
        _finishMatch(engine);
        break;
      }
    }
    _repaintTick.value++;
  }

  void _broadcastFighterStates(FightEngine engine, {int? nowMs}) {
    final code = _roomCode;
    if (code == null || _outbound == null || _outbound!.isClosed) return;
    _lastStateSyncMs = nowMs ?? DateTime.now().millisecondsSinceEpoch;
    _diagStateSyncCount++;
    if (_diagStateSyncCount == 1 || _diagStateSyncCount % 10 == 0) {
      debugPrint(
        '[AirBrawlMicDiag][host] TX fighterState #$_diagStateSyncCount '
        'L=${engine.state.left.superMeter.toStringAsFixed(1)}% '
        'R=${engine.state.right.superMeter.toStringAsFixed(1)}% '
        'micL=${_leftMicRoar.toStringAsFixed(2)} micR=${_rightMicRoar.toStringAsFixed(2)}',
      );
    }
    for (final fighter in <FighterState>[
      engine.state.left,
      engine.state.right,
    ]) {
      final side = fighter.side == FighterSide.right ? 'right' : 'left';
      final poseTag = fighter.pose == FighterPose.charging
          ? 'charging'
          : (fighter.pose == FighterPose.blasting ? 'blasting' : 'normal');
      _sendHostEvent(
        RoomMessage(
          type: RoomMessageType.matchEvent,
          roomCode: code,
          senderRole: ParticipantRole.host,
          seq: ++_seq,
          side: side,
          damage: fighter.health.clamp(0.0, 100.0),
          level: (fighter.superMeter / CombatConfig.maxSuperMeter).clamp(
            0.0,
            1.0,
          ),
          text: 'fighterState:$poseTag',
        ),
      );
    }
  }

  void _handleFightEvents(FightEngine engine) {
    final layout = CombatLayout.forViewport(
      width: _canvasSize.width,
      height: _canvasSize.height,
    );
    final leftX = layout.screenX(engine.state.left.posX);
    final rightX = layout.screenX(engine.state.right.posX);
    final defaultHitY = layout.screenY(CombatConfig.straightContactHeight);

    for (final e in engine.state.lastTickEvents) {
      final isLeft = e.side == FighterSide.left;
      final defenderSide = isLeft ? 'right' : 'left';
      final targetX = e.contactX != null
          ? layout.screenX(e.contactX!)
          : (isLeft ? rightX : leftX);
      final hitY = e.contactY != null
          ? layout.screenY(e.contactY!)
          : defaultHitY;

      if (e.type == FightEventType.hit ||
          e.type == FightEventType.counterHit ||
          e.type == FightEventType.superImpact) {
        final pan = isLeft ? 0.35 : -0.35;
        _particles.spawnBurst(
          x: targetX,
          y: hitY,
          color: isLeft ? Colors.orangeAccent : Colors.purpleAccent,
          count: e.type == FightEventType.superImpact ? 38 : 18,
        );
        if (e.type == FightEventType.superImpact) {
          unawaited(_audio.playSfx(SfxId.impactRumble, jitterPitch: false));
          unawaited(_audio.playSfx(SfxId.crowdOoh));
        } else if (e.type == FightEventType.counterHit) {
          unawaited(_audio.playSfx(SfxId.counterSting, pan: pan));
          unawaited(_audio.playSfx(SfxId.crowdOoh, volumeScale: 0.85));
        } else {
          unawaited(
            _audio.playSfx(
              AudioService.sfxForPunchHit(e.punchKind, e.amount),
              pan: pan,
            ),
          );
          if (e.amount >= 10.5) {
            unawaited(_audio.playSfx(SfxId.crowdOoh, volumeScale: 0.72));
          }
        }
        if (_roomCode != null) {
          _sendHostEvent(
            RoomMessage(
              type: RoomMessageType.hit,
              roomCode: _roomCode!,
              senderRole: ParticipantRole.host,
              seq: ++_seq,
              side: defenderSide,
              damage: e.amount,
              level: engine.state.fighter(e.side.opposite).superMeter / 100.0,
            ),
          );
          _broadcastFighterStates(engine);
        }
      } else if (e.type == FightEventType.blocked) {
        unawaited(_audio.playSfx(SfxId.guardBlock, pan: isLeft ? 0.35 : -0.35));
        _broadcastFighterStates(engine);
      } else if (e.type == FightEventType.superStart) {
        unawaited(_audio.startRoarChargeLoop());
        _broadcastFighterStates(engine);
      } else if (e.type == FightEventType.superRelease) {
        unawaited(_audio.stopRoarChargeLoop(keepDucked: true));
        unawaited(_audio.playSfx(SfxId.roarRelease, jitterPitch: false));
        _broadcastFighterStates(engine);
      } else if (e.type == FightEventType.roundEnd) {
        unawaited(_audio.stopRoarChargeLoop(keepDucked: true));
        unawaited(_audio.playSfx(SfxId.koBoom, jitterPitch: false));
        _broadcastFighterStates(engine);
      }
    }
  }

  void _finishMatch(FightEngine engine) {
    if (_phase == _HostPhase.results) return;
    _ticker?.stop();
    unawaited(_audio.stopAllFightLoops());
    final summary = engine.buildSummary();
    final winnerSide = summary.winnerSide == FighterSide.right
        ? 'right'
        : 'left';
    if (_roomCode != null) {
      _sendHostEvent(
        RoomMessage(
          type: RoomMessageType.matchEvent,
          roomCode: _roomCode!,
          senderRole: ParticipantRole.host,
          seq: ++_seq,
          side: winnerSide,
          text: 'matchEnd:$winnerSide',
        ),
      );
    }
    final resultTheme = AudioService.resultThemeForMatch(
      winnerSide: summary.winnerSide,
    );
    unawaited(_audio.playResultTheme(won: resultTheme == SfxId.victoryTheme));

    setState(() {
      _lastSummary = summary;
      _phase = _HostPhase.results;
    });

    final client = _client;
    final token = _token;
    if (client != null && token != null && !_simulatingPlayers) {
      unawaited(
        saveMatchSummaryToServer(
          client: client,
          token: token,
          summary: summary,
          mode: MatchMode.arena,
          roomCode: _roomCode,
        ).then((rec) {
          if (mounted && rec != null) {
            setState(() => _savedScore = rec.score);
          }
        }),
      );
    }
  }

  void _sendHostEvent(RoomMessage msg) {
    final out = _outbound;
    if (out != null && !out.isClosed) {
      out.add(msg);
    }
  }

  KeyEventResult _onKeyEvent(FocusNode node, KeyEvent event) {
    if (_phase != _HostPhase.fighting || _engine == null) {
      return KeyEventResult.ignored;
    }
    final label = event.logicalKey.keyLabel;
    if (label.isEmpty) return KeyEventResult.ignored;
    if (event is KeyDownEvent ||
        event is KeyUpEvent ||
        event is KeyRepeatEvent) {
      final isDown = event is KeyDownEvent || event is KeyRepeatEvent;
      final isRepeat = event is KeyRepeatEvent;
      final st = _engine!.state;
      _p1Input.handleKeyLabel(
        label: label,
        isDown: isDown,
        isRepeat: isRepeat,
        side: FighterSide.left,
        isSuperReady: st.left.isSuperReady,
        isCharging: st.left.pose == FighterPose.charging,
      );
      _p2Input.handleKeyLabel(
        label: label,
        isDown: isDown,
        isRepeat: isRepeat,
        side: FighterSide.right,
        isSuperReady: st.right.isSuperReady,
        isCharging: st.right.pose == FighterPose.charging,
      );
      if (KeyboardInput.isControlKeyLabel(label)) {
        return KeyEventResult.handled;
      }
      return KeyEventResult.ignored;
    }
    return KeyEventResult.ignored;
  }

  ({String url, bool usesLocalhostFallback, bool isValid}) _joinUrlInfo() {
    String? fallbackWebOrigin;
    if (_isDeployedSession) {
      final serverWebOrigin = _lanInfo?.webOrigin?.trim();
      final parsedServerOrigin =
          (serverWebOrigin != null && serverWebOrigin.isNotEmpty)
          ? Uri.tryParse(serverWebOrigin)
          : null;
      final serverOriginValid =
          parsedServerOrigin != null &&
          (parsedServerOrigin.scheme == 'https' ||
              parsedServerOrigin.scheme == 'http') &&
          parsedServerOrigin.host.isNotEmpty &&
          !LanUrlHelper.isLocalhostHost(parsedServerOrigin.host) &&
          !LanUrlHelper.isPlaceholderHost(parsedServerOrigin.host) &&
          !LanUrlHelper.isPrivateLanIpv4(parsedServerOrigin.host);

      fallbackWebOrigin = serverOriginValid
          ? parsedServerOrigin.origin
          : LanUrlHelper.deriveServerpodCloudWebOrigin(_client?.host);
    }
    return LanUrlHelper.buildArenaJoinUrl(
      pageUri: _effectivePageUri,
      roomCode: _roomCode,
      detectedLanIp: _lanInfo?.lanIp,
      fallbackWebPort: _lanInfo?.webPort,
      fallbackWebScheme: _lanInfo?.webScheme,
      isDevelopment: _isDeployedSession ? false : _lanInfo?.isDevelopment,
      fallbackWebOrigin: fallbackWebOrigin,
    );
  }

  Future<void> _copyJoinUrl(String url) async {
    await Clipboard.setData(ClipboardData(text: url));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Join link copied: $url')),
    );
  }

  @override
  void dispose() {
    _roomGeneration++;
    _ticker?.dispose();
    _repaintTick.dispose();
    _focusNode.dispose();
    _backdropCache.dispose();
    _closeChannel();
    unawaited(_audio.stopRoarChargeLoop());
    unawaited(_audio.stopCrowdAmbience());
    unawaited(_audio.stopResultTheme());
    unawaited(_audio.playMusic(SfxId.menuMusic));
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Focus(
      focusNode: _focusNode,
      autofocus: true,
      onFocusChange: (focused) {
        if (!focused) {
          final st = _engine?.state;
          _p1Input.releaseHeldKeys(
            isCharging: st?.left.pose == FighterPose.charging,
          );
          _p2Input.releaseHeldKeys(
            isCharging: st?.right.pose == FighterPose.charging,
          );
        }
      },
      onKeyEvent: _onKeyEvent,
      child: Scaffold(
        appBar: _phase == _HostPhase.fighting
            ? null
            : AppBar(title: const Text('ARENA HOST')),
        body: switch (_phase) {
          _HostPhase.lobby => _buildLobby(),
          _HostPhase.fighting => _buildFight(),
          _HostPhase.results => _buildResults(),
        },
      ),
    );
  }

  Widget _buildLobby() {
    final hasValidCode = LanUrlHelper.isValidRoomCode(_roomCode);
    final code = hasValidCode ? _roomCode!.trim().toUpperCase() : '----';
    final joinInfo = _joinUrlInfo();
    final canShowQr =
        hasValidCode && joinInfo.isValid && joinInfo.url.isNotEmpty;
    final url = joinInfo.url;
    final showLanWarning =
        !_isDeployedSession &&
        canShowQr &&
        joinInfo.usesLocalhostFallback &&
        _error == null;
    final apiHint = (!_isDeployedSession && _lanInfo?.isDevelopment == true)
        ? _lanInfo?.apiUrl
        : null;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 920),
          child: Column(
            children: <Widget>[
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Card(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            _error!,
                            style: const TextStyle(color: Colors.orangeAccent),
                          ),
                          if (!_isDeployedSession) ...<Widget>[
                            const SizedBox(height: 6),
                            const Text(
                              'LAN tip: make sure the laptop and phone are on the same Wi-Fi, Serverpod is running, and Windows Firewall allows inbound TCP on the API & web ports.',
                              style: TextStyle(
                                fontSize: 12,
                                color: Colors.white70,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              if (showLanWarning)
                const Padding(
                  padding: EdgeInsets.only(bottom: 12),
                  child: Card(
                    child: Padding(
                      padding: EdgeInsets.all(12),
                      child: Text(
                        'LAN IP not detected — this QR code uses localhost and will only work on this laptop. Connect both devices to the same Wi-Fi or restart the server, then press Retry.',
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.orangeAccent,
                        ),
                      ),
                    ),
                  ),
                ),
              Wrap(
                spacing: 24,
                runSpacing: 20,
                alignment: WrapAlignment.center,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: <Widget>[
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(18),
                      child: Column(
                        children: <Widget>[
                          const Text(
                            'ROOM CODE',
                            style: TextStyle(letterSpacing: 2),
                          ),
                          Text(
                            code,
                            style: const TextStyle(
                              fontSize: 56,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 8,
                            ),
                          ),
                          const SizedBox(height: 8),
                          if (canShowQr)
                            Container(
                              color: Colors.white,
                              padding: const EdgeInsets.all(10),
                              child: QrImageView(
                                data: url,
                                size: 170,
                                semanticsLabel: url,
                              ),
                            )
                          else
                            Container(
                              width: 190,
                              height: 190,
                              padding: const EdgeInsets.all(16),
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: Colors.white10,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: Colors.white24),
                              ),
                              child: _creatingRoom
                                  ? const Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: <Widget>[
                                        CircularProgressIndicator(),
                                        SizedBox(height: 12),
                                        Text(
                                          'Creating room...',
                                          textAlign: TextAlign.center,
                                          style: TextStyle(
                                            fontSize: 12,
                                            color: Colors.white70,
                                          ),
                                        ),
                                      ],
                                    )
                                  : Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: <Widget>[
                                        const Icon(
                                          Icons.qr_code_2_rounded,
                                          size: 40,
                                          color: Colors.orangeAccent,
                                        ),
                                        const SizedBox(height: 8),
                                        Text(
                                          hasValidCode && _isDeployedSession
                                              ? 'Join URL unavailable.\nShare code $code manually or tap Retry.'
                                              : 'Room unavailable.\nTap Retry to generate a valid QR code.',
                                          textAlign: TextAlign.center,
                                          style: const TextStyle(
                                            fontSize: 12,
                                            color: Colors.white70,
                                          ),
                                        ),
                                      ],
                                    ),
                            ),
                          const SizedBox(height: 6),
                          const Text(
                            'Scan to choose Fighter or Crowd',
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.white70,
                            ),
                          ),
                          const SizedBox(height: 6),
                          if (canShowQr)
                            ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 320),
                              child: SelectableText(
                                url,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: joinInfo.usesLocalhostFallback
                                      ? Colors.orangeAccent
                                      : Colors.cyanAccent,
                                ),
                              ),
                            ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8,
                            runSpacing: 6,
                            alignment: WrapAlignment.center,
                            children: <Widget>[
                              OutlinedButton.icon(
                                onPressed: canShowQr
                                    ? () => _copyJoinUrl(url)
                                    : null,
                                icon: const Icon(Icons.copy_rounded, size: 16),
                                label: const Text('Copy Link'),
                              ),
                              if (!canShowQr ||
                                  joinInfo.usesLocalhostFallback ||
                                  _error != null)
                                OutlinedButton.icon(
                                  onPressed:
                                      (_creatingRoom || _reconnectingChannel)
                                      ? null
                                      : _retry,
                                  icon: const Icon(
                                    Icons.refresh_rounded,
                                    size: 16,
                                  ),
                                  label: const Text('Retry'),
                                ),
                            ],
                          ),
                          if (apiHint != null &&
                              apiHint.isNotEmpty) ...<Widget>[
                            const SizedBox(height: 8),
                            SelectableText(
                              'Phone App Server URL: $apiHint',
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontSize: 11,
                                color: Colors.white60,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  SizedBox(
                    width: 340,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        Card(
                          child: ListTile(
                            leading: const Icon(Icons.sports_mma_rounded),
                            title: Text('P1 • $_p1Name'),
                            trailing: Text(_p1Ready ? 'READY ✓' : 'Waiting'),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Card(
                          child: ListTile(
                            leading: const Icon(Icons.sports_mma_rounded),
                            title: Text('P2 • $_p2Name'),
                            trailing: Text(_p2Ready ? 'READY ✓' : 'Waiting'),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Card(
                          child: ListTile(
                            leading: const Icon(Icons.campaign_rounded),
                            title: const Text('Crowd Connected'),
                            trailing: Text(
                              '$_crowdCount',
                              style: const TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        ElevatedButton.icon(
                          onPressed: () => _startFight(simulated: false),
                          icon: const Icon(Icons.play_arrow_rounded),
                          label: const Text('START BATTLE'),
                        ),
                        const SizedBox(height: 10),
                        OutlinedButton.icon(
                          onPressed: () => _startFight(simulated: true),
                          icon: const Icon(Icons.smart_toy_rounded),
                          label: const Text('SIMULATE PLAYERS'),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFight() {
    final engine = _engine;
    if (engine == null) return const SizedBox.shrink();
    final crowdPower = _leftRoar > 0.45 || _rightRoar > 0.45;
    final crowdEnergy = (_leftRoar > _rightRoar ? _leftRoar : _rightRoar).clamp(
      0.2,
      1.0,
    );

    return SafeArea(
      child: LayoutBuilder(
        builder: (context, constraints) {
          _canvasSize = Size(constraints.maxWidth, constraints.maxHeight);
          return Stack(
            fit: StackFit.expand,
            children: <Widget>[
              Positioned.fill(
                child: ValueListenableBuilder<int>(
                  valueListenable: _repaintTick,
                  builder: (context, _, _) => CustomPaint(
                    painter: ArenaPainter(
                      state: engine.state,
                      particles: _particles,
                      backdropCache: _backdropCache,
                      skin: _skin,
                      reduceEffects: false,
                      crowdEnergy: crowdEnergy,
                      showCrowdRoarMeters: true,
                      leftCrowdRoar: _leftRoar,
                      rightCrowdRoar: _rightRoar,
                      repaint: _repaintTick,
                    ),
                  ),
                ),
              ),
              if (crowdPower)
                const Positioned(
                  top: 76,
                  left: 0,
                  right: 0,
                  child: Center(
                    child: Chip(label: Text('CROWD POWER!')),
                  ),
                ),
              if (kIsWeb)
                Positioned(
                  bottom: 8,
                  left: 12,
                  right: 12,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      const ControlsLegendStrip(
                        showPlayer2: true,
                        compact: true,
                      ),
                      const SizedBox(height: 3),
                      Text(
                        'ROOM ${_roomCode ?? ''} • CROWD: $_crowdCount',
                        style: const TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          color: Colors.white60,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildResults() {
    final s = _lastSummary;
    if (s == null) return const SizedBox.shrink();
    return Container(
      width: double.infinity,
      height: double.infinity,
      decoration: const BoxDecoration(gradient: AppTheme.backgroundGradient),
      child: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text(
                      '${s.leftWon ? s.leftName : s.rightName} WINS!',
                      style: const TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text('Rounds: ${s.roundsWon} – ${s.roundsLost}'),
                    if (_savedScore != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(
                          'Saved to Hall of Fame: $_savedScore PTS',
                          style: const TextStyle(color: Colors.greenAccent),
                        ),
                      ),
                    const SizedBox(height: 18),
                    ElevatedButton.icon(
                      onPressed: () =>
                          _startFight(simulated: _simulatingPlayers),
                      icon: const Icon(Icons.replay_rounded),
                      label: const Text('REMATCH'),
                    ),
                    const SizedBox(height: 10),
                    OutlinedButton.icon(
                      onPressed: () {
                        unawaited(_audio.stopResultTheme());
                        unawaited(_audio.playMusic(SfxId.menuMusic));
                        setState(() {
                          _phase = _HostPhase.lobby;
                          _p1Ready = false;
                          _p2Ready = false;
                        });
                        unawaited(_createRoom(forceNew: true));
                      },
                      icon: const Icon(Icons.group_add_rounded),
                      label: const Text('NEW PLAYERS'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
