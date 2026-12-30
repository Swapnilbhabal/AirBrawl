import 'dart:async';

import 'package:airbrawl/core/api/lan_url_helper.dart';
import 'package:airbrawl/core/config/combat_config.dart';
import 'package:airbrawl/core/config/roar_blast_config.dart';
import 'package:airbrawl/core/config/sensor_config.dart';
import 'package:airbrawl/core/platform/haptics_service.dart';
import 'package:airbrawl/features/audio/audio_service.dart';
import 'package:airbrawl/features/audio/sfx_synth.dart';
import 'package:airbrawl/features/engine/core/engine_models.dart'
    show FighterSide;
import 'package:airbrawl/features/sensors/mic_level_interface.dart';
import 'package:airbrawl/features/sensors/mic_level_processor.dart';
import 'package:airbrawl/features/sensors/motion_sensor_service.dart';
import 'package:airbrawl/features/sensors/permission_rationale_dialog.dart';
import 'package:airbrawl/features/sensors/sensor_input_service.dart';
import 'package:airbrawl/features/sensors/sensor_models.dart';
import 'package:airbrawl/providers/audio_providers.dart';
import 'package:airbrawl/providers/backend_providers.dart';
import 'package:airbrawl/providers/sensor_providers.dart';
import 'package:airbrawl_client/airbrawl_client.dart';
import 'package:flutter/foundation.dart';
// Serverpod's Flutter packages still build on package:flutter/material.dart.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Wireless phone controller screen (`/fight`, portrait).
/// Sends discrete input/guard events only (never raw sensor streams).
/// Strictly ONE control scheme active at a time (`MOTION` or `TOUCH PAD`).
class ControllerScreen extends ConsumerStatefulWidget {
  const ControllerScreen({super.key, this.initialCode});

  final String? initialCode;

  @override
  ConsumerState<ControllerScreen> createState() => _ControllerScreenState();
}

class _ControllerScreenState extends ConsumerState<ControllerScreen> {
  final TextEditingController _codeCtrl = TextEditingController();
  final TextEditingController _nameCtrl = TextEditingController();

  late final AudioService _audio;
  late final SensorInputService _sensors;
  late final HapticsService _haptics;
  bool _matchResultPlayed = false;

  ParticipantRole _role = ParticipantRole.player1;
  bool _joined = false;
  bool _joining = false;
  bool _ready = false;
  bool _connected = false;
  bool _useMotion = true;
  String? _controlModeNote;
  int _latencyMs = 0;
  double _myHealth = 100.0;
  double _mySuper = 0.0;
  double _roarLevel = 0.0;
  String? _error;
  String _roomCode = '';
  int _seq = 0;
  int _reconnectAttempts = 0;
  bool _checkingSlots = false;
  String? _checkedCode;
  String? _p1Occupant;
  String? _p2Occupant;
  bool _p1TakenByOther = false;
  bool _p2TakenByOther = false;
  String? _slotStatusNote;
  String? _activeServerUrl;
  MicPermissionState _micPermission = MicPermissionState.unknown;
  bool _micRequestInFlight = false;
  bool _micSkippedByUser = false;
  String? _micErrorText;
  String? _micLiveStatus;
  final RoarMicTrigger _roarMicTrigger = RoarMicTrigger();
  bool _isChargingSuper = false;
  int? _superMeterFullSinceMs;
  int _lastMicChargeSentMs = 0;
  int _lastSuperChargeSentMs = 0;
  int _superStartSentAtMs = 0;
  double _lastMicChargeSentLevel = 0.0;
  int _diagHandleCalls = 0;
  int _diagHandleDropped = 0;
  int _diagFighterStateCount = 0;
  String _diagLastPoseTag = '';
  double _diagLastSuperSynced = -1.0;
  Timer? _calibSafetyTimer;

  StreamController<RoomMessage>? _outbound;
  StreamSubscription<RoomMessage>? _inboundSub;
  StreamSubscription<PunchEvent>? _punchSub;
  StreamSubscription<GuardChanged>? _guardSub;
  StreamSubscription<double>? _micSub;
  StreamSubscription<MotionStatusInfo>? _motionStatusSub;
  int _motionRequestSeq = 0;
  Timer? _pingTimer;
  Timer? _reconnectTimer;

  String get _mySide => _role == ParticipantRole.player2 ? 'right' : 'left';

  @override
  void initState() {
    super.initState();
    _audio = ref.read(audioServiceProvider);
    _sensors = ref.read(sensorInputServiceProvider);
    _haptics = _sensors.haptics;
    if (widget.initialCode != null) {
      _codeCtrl.text = widget.initialCode!.trim().toUpperCase();
    }
    final savedName = ref.read(calibrationProvider).asData?.value.nickname;
    _nameCtrl.text = (savedName == null || savedName.trim().isEmpty)
        ? 'Player'
        : savedName;
    _codeCtrl.addListener(_onCodeChanged);
    unawaited(_loadServerUrlLabel());
    if (_codeCtrl.text.trim().length == 4) {
      unawaited(_refreshSlots(_codeCtrl.text.trim()));
    }
  }

  Future<void> _loadServerUrlLabel() async {
    try {
      final client = await ref.read(airbrawlClientProvider.future);
      if (mounted) setState(() => _activeServerUrl = client.host);
    } catch (_) {}
  }

  void _onCodeChanged() {
    final code = _codeCtrl.text.trim().toUpperCase();
    if (code.length == 4 && code != _checkedCode && !_joined) {
      unawaited(_refreshSlots(code));
    } else if (code.length < 4 && _checkedCode != null) {
      setState(() {
        _checkedCode = null;
        _p1Occupant = null;
        _p2Occupant = null;
        _p1TakenByOther = false;
        _p2TakenByOther = false;
        _slotStatusNote = null;
      });
    }
  }

  Future<void> _refreshSlots(String rawCode) async {
    final code = rawCode.trim().toUpperCase();
    if (code.length != 4 || _checkingSlots) return;
    setState(() {
      _checkingSlots = true;
      _slotStatusNote = null;
    });
    try {
      final client = await ref.read(airbrawlClientProvider.future);
      final session = await ref.read(playerSessionProvider.future);
      final snap = await client.room.getRoom(session.token, code);
      String? p1Name;
      String? p2Name;
      bool p1Other = false;
      bool p2Other = false;
      for (final p in snap.participants) {
        if (p.role == ParticipantRole.player1) {
          p1Name = p.nickname;
          p1Other = p.playerToken != session.token;
        } else if (p.role == ParticipantRole.player2) {
          p2Name = p.nickname;
          p2Other = p.playerToken != session.token;
        }
      }
      if (!mounted) return;
      setState(() {
        _activeServerUrl = client.host;
        _checkedCode = code;
        _checkingSlots = false;
        _p1Occupant = p1Name;
        _p2Occupant = p2Name;
        _p1TakenByOther = p1Other;
        _p2TakenByOther = p2Other;
        if (p1Other && !p2Other) {
          _role = ParticipantRole.player2;
          _slotStatusNote = 'P1 taken by $p1Name — selected P2 for you.';
        } else if (p2Other && !p1Other) {
          _role = ParticipantRole.player1;
          _slotStatusNote = 'P2 taken by $p2Name — selected P1 for you.';
        } else if (p1Other && p2Other) {
          _slotStatusNote = 'Room $code is full (P1: $p1Name, P2: $p2Name).';
        } else {
          _slotStatusNote = 'Both P1 and P2 slots are open.';
        }
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _checkingSlots = false;
        _checkedCode = code;
        _slotStatusNote = null;
      });
    }
  }

  Future<void> _join() async {
    final code = _codeCtrl.text.trim().toUpperCase();
    if (code.length != 4) {
      setState(() => _error = 'Enter a 4-character room code.');
      return;
    }
    setState(() {
      _joining = true;
      _error = null;
    });
    try {
      final client = await ref.read(airbrawlClientProvider.future);
      final session = await ref.read(playerSessionProvider.future);
      final name = _nameCtrl.text.trim().isEmpty
          ? 'Player'
          : _nameCtrl.text.trim();
      await client.player.touch(session.token, nickname: name);
      await client.room.joinRoom(
        session.token,
        code,
        _role,
        _role == ParticipantRole.player2
            ? SupportedSide.right
            : SupportedSide.left,
      );
      _roomCode = code;
      await _openChannel(client, session.token, code);
      if (mounted) {
        setState(() {
          _joined = true;
          _joining = false;
        });
      }
      if (_useMotion) {
        unawaited(_enableMotion(fromUserTap: false));
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _joining = false;
          _error = 'Join failed: $e';
        });
        unawaited(_refreshSlots(code));
      }
    }
  }

  Future<void> _openChannel(Client client, String token, String code) async {
    await _inboundSub?.cancel();
    await _outbound?.close();
    final outbound = StreamController<RoomMessage>();
    _outbound = outbound;
    final inbound = client.room.roomChannel(
      outbound.stream,
      token: token,
      roomCode: code,
    );
    if (mounted) {
      setState(() {
        _connected = true;
        _reconnectAttempts = 0;
      });
    }

    _inboundSub = inbound.listen(
      _onMessage,
      onError: (_) => _scheduleReconnect(),
      onDone: _scheduleReconnect,
    );

    _pingTimer?.cancel();
    _pingTimer = Timer.periodic(const Duration(seconds: 2), (_) {
      _send(
        RoomMessage(
          type: RoomMessageType.ping,
          roomCode: _roomCode,
          senderRole: _role,
          seq: ++_seq,
          sentAtMs: DateTime.now().millisecondsSinceEpoch,
        ),
      );
    });
  }

  void _scheduleReconnect() {
    if (!mounted || !_joined) return;
    setState(() => _connected = false);
    if (_reconnectAttempts >= RoarBlastConfig.controllerReconnectSeconds) {
      return;
    }
    _reconnectAttempts++;
    _reconnectTimer?.cancel();
    _reconnectTimer = Timer(const Duration(seconds: 1), () async {
      if (!mounted || !_joined) return;
      try {
        final client = await ref.read(airbrawlClientProvider.future);
        final session = await ref.read(playerSessionProvider.future);
        await _openChannel(client, session.token, _roomCode);
      } catch (_) {
        _scheduleReconnect();
      }
    });
  }

  void _onMessage(RoomMessage msg) {
    if (!mounted) return;
    if (msg.type == RoomMessageType.ping &&
        msg.senderRole == _role &&
        msg.sentAtMs != null) {
      final rtt = DateTime.now().millisecondsSinceEpoch - msg.sentAtMs!;
      setState(() => _latencyMs = rtt.clamp(0, 999));
      return;
    }
    if (msg.type == RoomMessageType.hit && msg.side == _mySide) {
      final dmg = msg.damage ?? 0.0;
      setState(() {
        _myHealth = (_myHealth - dmg).clamp(0.0, 100.0);
        if (msg.level != null) _mySuper = (msg.level! * 100).clamp(0.0, 100.0);
      });
      unawaited(_haptics.hitReceived(heavy: dmg >= 10));
      return;
    }
    if (msg.type == RoomMessageType.roarUpdate) {
      final lvl = _mySide == 'left' ? msg.leftRoar : msg.rightRoar;
      if (lvl != null) {
        setState(() => _roarLevel = lvl.clamp(0.0, 1.0));
      }
      return;
    }
    if (msg.type == RoomMessageType.matchEvent && msg.text == 'reset') {
      debugPrint('[AirBrawlMicDiag][ctrl] matchEvent reset side=$_mySide');
      _matchResultPlayed = false;
      unawaited(_audio.stopResultTheme());
      _roarMicTrigger.reset();
      _superMeterFullSinceMs = null;
      _diagLastPoseTag = '';
      _diagLastSuperSynced = 0.0;
      setState(() {
        _myHealth = 100.0;
        _mySuper = 0.0;
        _isChargingSuper = false;
      });
      return;
    }
    if (msg.type == RoomMessageType.matchEvent &&
        msg.text != null &&
        msg.text!.startsWith('matchEnd:')) {
      if (_matchResultPlayed) return;
      final suffix = msg.text!.substring('matchEnd:'.length).trim();
      final winnerRaw = (msg.side == 'left' || msg.side == 'right')
          ? msg.side!
          : suffix;
      if (winnerRaw != 'left' && winnerRaw != 'right') return;
      _matchResultPlayed = true;
      final winnerSide = winnerRaw == 'right'
          ? FighterSide.right
          : FighterSide.left;
      final viewerSide = _mySide == 'right'
          ? FighterSide.right
          : FighterSide.left;
      final resultTheme = AudioService.resultThemeForMatch(
        winnerSide: winnerSide,
        viewerSide: viewerSide,
      );
      unawaited(_audio.playResultTheme(won: resultTheme == SfxId.victoryTheme));
      return;
    }
    if (msg.type == RoomMessageType.matchEvent &&
        msg.side == _mySide &&
        msg.text != null &&
        msg.text!.startsWith('fighterState:')) {
      final poseTag = msg.text!.substring('fighterState:'.length);
      final isChargingNow = poseTag == 'charging';
      final nowMs = DateTime.now().millisecondsSinceEpoch;
      // Ignore stale in-flight non-charging state briefly after sending superStart
      // so a slower mobile link never cancels the local charging window.
      if (_isChargingSuper &&
          !isChargingNow &&
          poseTag != 'blasting' &&
          (nowMs - _superStartSentAtMs) < 350) {
        return;
      }
      final nextSuper = msg.level != null
          ? (msg.level! * 100.0).clamp(0.0, CombatConfig.maxSuperMeter)
          : _mySuper;
      final nextHealth = msg.damage != null
          ? msg.damage!.clamp(0.0, 100.0)
          : _myHealth;
      _diagFighterStateCount++;
      if (_diagFighterStateCount == 1 ||
          poseTag != _diagLastPoseTag ||
          (nextSuper - _diagLastSuperSynced).abs() >= 5.0) {
        _diagLastPoseTag = poseTag;
        _diagLastSuperSynced = nextSuper;
        debugPrint(
          '[AirBrawlMicDiag][ctrl] fighterState #$_diagFighterStateCount '
          'side=$_mySide pose=$poseTag hp=${nextHealth.toStringAsFixed(1)} '
          'super=${nextSuper.toStringAsFixed(1)}%',
        );
      }
      if (nextSuper >= CombatConfig.maxSuperMeter) {
        _superMeterFullSinceMs ??= nowMs;
      } else if (!isChargingNow) {
        _superMeterFullSinceMs = null;
        _roarMicTrigger.reset();
      }
      setState(() {
        _myHealth = nextHealth;
        _mySuper = nextSuper;
        _isChargingSuper = isChargingNow;
      });
    }
  }

  Future<void> _enableMotion({bool fromUserTap = false}) async {
    final requestSeq = ++_motionRequestSeq;
    _disableMotion();

    final status = await _sensors.startMotionAsync(
      fromUserGesture: fromUserTap,
    );
    if (!mounted || requestSeq != _motionRequestSeq) return;

    if (_isDefinitiveMotionUnavailable(status.state)) {
      _sensors.stopMotion();
      final reason = (status.message != null && status.message!.isNotEmpty)
          ? status.message!
          : motionMessageForState(
              status.state,
              isSecureContext: status.isSecureContext,
              hasDeviceOrientation: status.hasDeviceOrientation,
            );
      setState(() {
        _useMotion = false;
        _controlModeNote = reason;
      });
      if (fromUserTap) {
        final messenger = ScaffoldMessenger.maybeOf(context);
        messenger?.hideCurrentSnackBar();
        messenger?.showSnackBar(
          SnackBar(
            content: Text(reason),
            duration: const Duration(seconds: 4),
          ),
        );
      }
      return;
    }

    setState(() {
      _useMotion = true;
      _controlModeNote = status.state == MotionAvailabilityState.active
          ? null
          : ((status.message != null && status.message!.isNotEmpty)
                ? status.message
                : motionMessageForState(
                    status.state,
                    isSecureContext: status.isSecureContext,
                    hasDeviceOrientation: status.hasDeviceOrientation,
                  ));
    });

    _motionStatusSub = _sensors.motionStatusStream.listen((next) {
      if (!mounted || requestSeq != _motionRequestSeq) return;
      if (_isDefinitiveMotionUnavailable(next.state)) {
        final reason = (next.message != null && next.message!.isNotEmpty)
            ? next.message!
            : motionMessageForState(
                next.state,
                isSecureContext: next.isSecureContext,
                hasDeviceOrientation: next.hasDeviceOrientation,
              );
        _disableMotion();
        setState(() {
          _useMotion = false;
          _controlModeNote = reason;
        });
        return;
      }
      setState(() {
        _controlModeNote = next.state == MotionAvailabilityState.active
            ? null
            : ((next.message != null && next.message!.isNotEmpty)
                  ? next.message
                  : motionMessageForState(
                      next.state,
                      isSecureContext: next.isSecureContext,
                      hasDeviceOrientation: next.hasDeviceOrientation,
                    ));
      });
    });

    _punchSub = _sensors.punchStream.listen((punch) {
      if (punch.isManual) return;
      _sendPunch(punch.kind, punch.tier);
    });
    _guardSub = _sensors.guardStream.listen((guard) {
      _sendGuard(guard.on);
    });
    _micSub = _sensors.chargeStream.listen(_handleMicChargeLevel);
    debugPrint(
      '[AirBrawlMicDiag][ctrl] _enableMotion(seq=$requestSeq, fromUserTap=$fromUserTap) '
      'kIsWeb=$kIsWeb motionState=${status.state.name} micSubAttached=true',
    );
    if (!kIsWeb) {
      unawaited(
        _sensors.checkMicPermission().then((perm) async {
          if (!mounted || requestSeq != _motionRequestSeq) return;
          debugPrint(
            '[AirBrawlMicDiag][ctrl] auto checkMicPermission(seq=$requestSeq) -> '
            '$perm useMotion=$_useMotion',
          );
          setState(() => _micPermission = perm);
          if (perm == MicPermissionState.granted && _useMotion) {
            final started = await _sensors.startMic(autoCalibrate: true);
            if (!mounted || requestSeq != _motionRequestSeq) return;
            debugPrint(
              '[AirBrawlMicDiag][ctrl] auto startMic(seq=$requestSeq) -> '
              '$started isListening=${_sensors.isMicListening} err=${_sensors.lastMicError}',
            );
            setState(() {
              _micPermission = started;
              _micErrorText = started == MicPermissionState.granted
                  ? null
                  : (_sensors.lastMicError ?? 'Mic unavailable ($started)');
              _micLiveStatus = started == MicPermissionState.granted
                  ? 'CALIBRATING MIC...'
                  : null;
            });
            if (started == MicPermissionState.granted) {
              _startCalibrationSafetyTimer();
            }
          }
        }),
      );
    }
  }

  void _startCalibrationSafetyTimer() {
    _calibSafetyTimer?.cancel();
    _calibSafetyTimer = Timer(
      const Duration(milliseconds: SensorConfig.micCalibrationMaxMs),
      () {
        if (!mounted) return;
        debugPrint(
          '[AirBrawlMicDiag][ctrl] calibrationSafetyTimer fired '
          'samples=${_sensors.micDiagnostics.sampleCount}',
        );
        _sensors.finishMicCalibrationNow();
        if (mounted && _micPermission == MicPermissionState.granted) {
          setState(() => _micLiveStatus = 'MIC READY');
        }
      },
    );
  }

  void _handleMicChargeLevel(double lvl) {
    if (!mounted || !_joined || !_useMotion) {
      _diagHandleDropped++;
      if (_diagHandleDropped == 1 || _diagHandleDropped % 25 == 0) {
        debugPrint(
          '[AirBrawlMicDiag][ctrl] handleMic DROPPED #$_diagHandleDropped '
          'mounted=$mounted joined=$_joined useMotion=$_useMotion lvl=$lvl',
        );
      }
      return;
    }
    _diagHandleCalls++;
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final diag = _sensors.micDiagnostics;
    final clampedLevel = lvl.isFinite ? lvl.clamp(0.0, 1.0) : 0.0;

    if (!diag.isCalibrating) {
      _calibSafetyTimer?.cancel();
    }

    final nextStatus = diag.isCalibrating
        ? 'CALIBRATING MIC...'
        : (_isChargingSuper
              ? 'ROAR ${(clampedLevel * 100).round()}%'
              : (diag.detectedKind == MicInputKind.blow
                    ? 'BLOW +ROAR (${(clampedLevel * 100).round()}%)'
                    : (diag.detectedKind == MicInputKind.voice
                          ? 'VOICE +ROAR (${(clampedLevel * 100).round()}%)'
                          : 'MIC READY (samples: ${diag.sampleCount})')));
    if (nextStatus != _micLiveStatus) {
      setState(() => _micLiveStatus = nextStatus);
    }

    final meterFull = _mySuper >= CombatConfig.maxSuperMeter;
    if (meterFull) {
      _superMeterFullSinceMs ??= nowMs;
    } else if (!_isChargingSuper) {
      _superMeterFullSinceMs = null;
    }

    if (_diagHandleCalls == 1 ||
        _diagHandleCalls == 5 ||
        _diagHandleCalls % 25 == 0 ||
        diag.detectedKind != MicInputKind.none ||
        meterFull ||
        _isChargingSuper) {
      debugPrint(
        '[AirBrawlMicDiag][ctrl] handle #$_diagHandleCalls side=$_mySide '
        'samples=${diag.sampleCount} kind=${diag.detectedKind.name} '
        'rms=${diag.rawRms.toStringAsFixed(4)} db=${diag.dbfs.toStringAsFixed(1)} '
        'lvl=${clampedLevel.toStringAsFixed(3)} cal=${diag.isCalibrating} '
        'super=${_mySuper.toStringAsFixed(1)}% meterFull=$meterFull '
        'charging=$_isChargingSuper',
      );
    }

    // 1. Progressive microphone charging into the authoritative host meter
    // (mirrors SoloFightScreen's leftMicRoar path, throttled to ~10 Hz).
    final shouldCharge =
        !diag.isCalibrating &&
        !meterFull &&
        !_isChargingSuper &&
        diag.detectedKind != MicInputKind.none;
    final micCharge = shouldCharge ? clampedLevel : 0.0;
    final droppedToZero = micCharge == 0.0 && _lastMicChargeSentLevel > 0.0;
    if (droppedToZero ||
        (micCharge > 0.0 &&
            nowMs - _lastMicChargeSentMs >=
                RoarBlastConfig.roarSendIntervalMs)) {
      _lastMicChargeSentMs = nowMs;
      _lastMicChargeSentLevel = micCharge;
      debugPrint(
        '[AirBrawlMicDiag][ctrl] TX micCharge side=$_mySide '
        'level=${micCharge.toStringAsFixed(3)} outClosed=${_outbound?.isClosed}',
      );
      _send(
        RoomMessage(
          type: RoomMessageType.input,
          roomCode: _roomCode,
          senderRole: _role,
          seq: ++_seq,
          side: _mySide,
          text: 'micCharge',
          level: micCharge,
        ),
      );
    }

    // 2. Debounced dual-gate ROAR BLAST start / charge / release state machine
    // (mirrors SoloFightScreen's RoarMicTrigger flow).
    final meterFullForMs = _superMeterFullSinceMs == null
        ? 0
        : (nowMs - _superMeterFullSinceMs!);
    final canAutoArm =
        !diag.isCalibrating &&
        meterFullForMs >= SensorConfig.micSuperReadyArmDelayMs;

    final event = _roarMicTrigger.update(
      level: clampedLevel,
      rawRms: diag.rawRms,
      minTriggerRms: _sensors.micMinTriggerRms,
      isSuperReady: meterFull,
      isCharging: _isChargingSuper,
      timestampMs: nowMs,
      canAutoArm: canAutoArm,
    );

    if (event == RoarMicEvent.start && meterFull) {
      debugPrint(
        '[AirBrawlMicDiag][ctrl] TX superStart+superCharge side=$_mySide '
        'level=${clampedLevel.toStringAsFixed(3)} rms=${diag.rawRms.toStringAsFixed(4)}',
      );
      _superMeterFullSinceMs = null;
      _lastMicChargeSentLevel = 0.0;
      _lastSuperChargeSentMs = nowMs;
      _superStartSentAtMs = nowMs;
      _sensors.startChargeWindow();
      setState(() {
        _isChargingSuper = true;
        _mySuper = 0.0;
      });
      _send(
        RoomMessage(
          type: RoomMessageType.input,
          roomCode: _roomCode,
          senderRole: _role,
          seq: ++_seq,
          side: _mySide,
          text: 'superStart',
          level: clampedLevel,
        ),
      );
      _send(
        RoomMessage(
          type: RoomMessageType.input,
          roomCode: _roomCode,
          senderRole: _role,
          seq: ++_seq,
          side: _mySide,
          text: 'superCharge',
          level: clampedLevel,
        ),
      );
      return;
    }

    if (_isChargingSuper) {
      if (nowMs - _lastSuperChargeSentMs >=
          RoarBlastConfig.roarSendIntervalMs) {
        _lastSuperChargeSentMs = nowMs;
        _send(
          RoomMessage(
            type: RoomMessageType.input,
            roomCode: _roomCode,
            senderRole: _role,
            seq: ++_seq,
            side: _mySide,
            text: 'superCharge',
            level: clampedLevel,
          ),
        );
      }
      if (clampedLevel > 0.15) {
        unawaited(_haptics.chargeRising(clampedLevel));
      }
      if (event == RoarMicEvent.release) {
        final computed = _sensors.endChargeWindow();
        final power = computed > 0.0 ? computed : clampedLevel;
        debugPrint(
          '[AirBrawlMicDiag][ctrl] TX superRelease side=$_mySide '
          'power=${power.toStringAsFixed(3)}',
        );
        setState(() => _isChargingSuper = false);
        _send(
          RoomMessage(
            type: RoomMessageType.input,
            roomCode: _roomCode,
            senderRole: _role,
            seq: ++_seq,
            side: _mySide,
            text: 'superRelease',
            level: power.clamp(0.0, 1.0),
          ),
        );
      }
    } else if (!meterFull) {
      _roarMicTrigger.reset();
    }
  }

  Future<void> _requestMicWithRationale() async {
    if (_micRequestInFlight) return;
    _micRequestInFlight = true;
    debugPrint(
      '[AirBrawlMicDiag][ctrl] _requestMicWithRationale tapped kIsWeb=$kIsWeb '
      'useMotion=$_useMotion micPerm=$_micPermission',
    );
    try {
      final agreed = await showMicPermissionRationaleDialog(context);
      debugPrint('[AirBrawlMicDiag][ctrl] rationale dialog agreed=$agreed');
      if (!mounted) return;
      if (!agreed) {
        setState(() => _micSkippedByUser = true);
        return;
      }
      final requested = await _sensors.requestMicPermission();
      debugPrint(
        '[AirBrawlMicDiag][ctrl] requestMicPermission -> $requested '
        'err=${_sensors.lastMicError}',
      );
      if (!mounted) return;
      setState(() {
        _micPermission = requested;
        _micSkippedByUser = false;
        _micErrorText = requested == MicPermissionState.granted
            ? null
            : (_sensors.lastMicError ?? 'Mic permission: $requested');
      });
      if (requested == MicPermissionState.granted && _useMotion) {
        final started = await _sensors.startMic(autoCalibrate: true);
        debugPrint(
          '[AirBrawlMicDiag][ctrl] manual startMic -> $started '
          'isListening=${_sensors.isMicListening} err=${_sensors.lastMicError}',
        );
        if (!mounted) return;
        setState(() {
          _micPermission = started;
          _micErrorText = started == MicPermissionState.granted
              ? null
              : (_sensors.lastMicError ?? 'Mic unavailable ($started)');
          _micLiveStatus = started == MicPermissionState.granted
              ? 'CALIBRATING MIC...'
              : null;
        });
        if (started == MicPermissionState.granted) {
          _startCalibrationSafetyTimer();
        }
      }
    } finally {
      _micRequestInFlight = false;
    }
  }

  static bool _isDefinitiveMotionUnavailable(MotionAvailabilityState state) {
    return state == MotionAvailabilityState.insecureContext ||
        state == MotionAvailabilityState.permissionRequired ||
        state == MotionAvailabilityState.permissionDenied ||
        state == MotionAvailabilityState.unsupported;
  }

  void _disableMotion() {
    if (_micSub != null || _sensors.isMicListening) {
      debugPrint(
        '[AirBrawlMicDiag][ctrl] _disableMotion hadMicSub=${_micSub != null} '
        'isMicListening=${_sensors.isMicListening}',
      );
    }
    _calibSafetyTimer?.cancel();
    _calibSafetyTimer = null;
    _punchSub?.cancel();
    _guardSub?.cancel();
    _micSub?.cancel();
    _motionStatusSub?.cancel();
    _punchSub = null;
    _guardSub = null;
    _micSub = null;
    _motionStatusSub = null;
    _isChargingSuper = false;
    _lastMicChargeSentLevel = 0.0;
    _micLiveStatus = null;
    _roarMicTrigger.reset();
    _sensors.stopMotion();
    if (!kIsWeb || _sensors.isMicListening) {
      unawaited(_sensors.stopMic());
    }
  }

  Future<void> _toggleReady() async {
    final next = !_ready;
    try {
      final client = await ref.read(airbrawlClientProvider.future);
      final session = await ref.read(playerSessionProvider.future);
      await client.room.setReady(session.token, _roomCode, next);
      if (mounted) setState(() => _ready = next);
    } catch (e) {
      if (mounted) setState(() => _error = 'Ready failed: $e');
    }
  }

  void _sendPunch(PunchKind kind, PunchTier tier) {
    _send(
      RoomMessage(
        type: RoomMessageType.input,
        roomCode: _roomCode,
        senderRole: _role,
        seq: ++_seq,
        side: _mySide,
        punchKind: kind.name,
        tier: tier.name,
      ),
    );
    unawaited(_haptics.punchSent(tier));
  }

  void _sendGuard(bool on) {
    _send(
      RoomMessage(
        type: RoomMessageType.guard,
        roomCode: _roomCode,
        senderRole: _role,
        seq: ++_seq,
        side: _mySide,
        text: on ? 'on' : 'off',
      ),
    );
  }

  void _send(RoomMessage msg) {
    final out = _outbound;
    if (out != null && !out.isClosed) {
      out.add(msg);
    }
  }

  @override
  void dispose() {
    _pingTimer?.cancel();
    _reconnectTimer?.cancel();
    _disableMotion();
    unawaited(_audio.stopResultTheme());
    _inboundSub?.cancel();
    _outbound?.close();
    _codeCtrl.removeListener(_onCodeChanged);
    _codeCtrl.dispose();
    _nameCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('JOIN AS FIGHTER')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: !_joined ? _buildJoinForm() : _buildControllerView(),
          ),
        ),
      ),
    );
  }

  Widget _buildJoinForm() {
    final bothTaken = _p1TakenByOther && _p2TakenByOther;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        TextField(
          controller: _codeCtrl,
          textCapitalization: TextCapitalization.characters,
          maxLength: 4,
          decoration: InputDecoration(
            labelText: 'Room Code',
            border: const OutlineInputBorder(),
            hintText: 'ABCD',
            suffixIcon: _checkingSlots
                ? const Padding(
                    padding: EdgeInsets.all(12),
                    child: SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  )
                : IconButton(
                    tooltip: 'Check available slots',
                    onPressed: () => _refreshSlots(_codeCtrl.text),
                    icon: const Icon(Icons.refresh_rounded),
                  ),
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _nameCtrl,
          maxLength: 20,
          decoration: const InputDecoration(
            labelText: 'Fighter Nickname',
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 12),
        SegmentedButton<ParticipantRole>(
          segments: <ButtonSegment<ParticipantRole>>[
            ButtonSegment(
              value: ParticipantRole.player1,
              enabled: !_p1TakenByOther,
              label: Text(
                _p1TakenByOther
                    ? 'P1 • Taken (${_p1Occupant ?? ''})'
                    : 'P1 • BLAZE',
                overflow: TextOverflow.ellipsis,
              ),
            ),
            ButtonSegment(
              value: ParticipantRole.player2,
              enabled: !_p2TakenByOther,
              label: Text(
                _p2TakenByOther
                    ? 'P2 • Taken (${_p2Occupant ?? ''})'
                    : 'P2 • VOLTAGE',
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
          selected: <ParticipantRole>{_role},
          onSelectionChanged: (sel) {
            final next = sel.first;
            if (next == ParticipantRole.player1 && _p1TakenByOther) return;
            if (next == ParticipantRole.player2 && _p2TakenByOther) return;
            setState(() => _role = next);
          },
        ),
        if (_slotStatusNote != null) ...<Widget>[
          const SizedBox(height: 6),
          Text(
            _slotStatusNote!,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: bothTaken ? Colors.orangeAccent : Colors.greenAccent,
            ),
          ),
        ],
        const SizedBox(height: 10),
        TextButton.icon(
          onPressed: () => context.push('/lab'),
          icon: const Icon(Icons.tune_rounded),
          label: const Text('Calibration Shortcut (Training Lab)'),
        ),
        TextButton.icon(
          onPressed: () => context.push('/settings'),
          icon: const Icon(Icons.dns_rounded, size: 16),
          label: Text(
            _activeServerUrl != null
                ? 'Server: $_activeServerUrl'
                : 'Configure Server URL in Settings',
            style: const TextStyle(fontSize: 12),
            overflow: TextOverflow.ellipsis,
          ),
        ),
        if (_error != null) ...<Widget>[
          const SizedBox(height: 8),
          Text(_error!, style: const TextStyle(color: Colors.redAccent)),
          if (!LanUrlHelper.isDeployedOrigin(Uri.base)) ...<Widget>[
            const SizedBox(height: 4),
            const Text(
              'Tip: Check that your phone and laptop are on the same Wi-Fi, Windows Firewall allows inbound TCP on the Serverpod API port, and Settings → Advanced — Server URL matches the API URL shown on the Arena Host.',
              style: TextStyle(fontSize: 11, color: Colors.white70),
            ),
          ],
        ],
        const SizedBox(height: 16),
        ElevatedButton.icon(
          onPressed: (_joining || bothTaken) ? null : _join,
          icon: const Icon(Icons.sports_mma_rounded),
          label: Text(
            bothTaken ? 'ROOM FULL' : (_joining ? 'Joining...' : 'JOIN ARENA'),
          ),
        ),
      ],
    );
  }

  Widget _buildControllerView() {
    final roarReady = _mySuper >= 100;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Card(
          child: ListTile(
            leading: Icon(
              _connected ? Icons.wifi_rounded : Icons.wifi_off_rounded,
              color: _connected ? Colors.greenAccent : Colors.orangeAccent,
            ),
            title: Text(
              _connected
                  ? 'ROOM $_roomCode • ${_mySide.toUpperCase()} (${_latencyMs}ms)'
                  : 'Reconnecting (${_reconnectAttempts}s)... guarding!',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            subtitle: Text(
              'HP: ${_myHealth.round()}% • SUPER: ${_mySuper.round()}% • CROWD: ${(_roarLevel * 100).round()}%',
            ),
          ),
        ),
        const SizedBox(height: 10),
        SegmentedButton<bool>(
          segments: const <ButtonSegment<bool>>[
            ButtonSegment(
              value: true,
              label: Text('MOTION'),
              icon: Icon(Icons.sensors_rounded, size: 16),
            ),
            ButtonSegment(
              value: false,
              label: Text('TOUCH PAD'),
              icon: Icon(Icons.touch_app_rounded, size: 16),
            ),
          ],
          selected: <bool>{_useMotion},
          onSelectionChanged: (sel) {
            final wantMotion = sel.first;
            if (wantMotion) {
              unawaited(_enableMotion(fromUserTap: true));
            } else {
              _motionRequestSeq++;
              _disableMotion();
              setState(() {
                _useMotion = false;
                _controlModeNote = null;
              });
            }
          },
        ),
        if (_controlModeNote != null) ...<Widget>[
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: Colors.orangeAccent.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: Colors.orangeAccent.withValues(alpha: 0.55),
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                const Icon(
                  Icons.info_outline_rounded,
                  size: 16,
                  color: Colors.orangeAccent,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    _controlModeNote!,
                    style: const TextStyle(
                      fontSize: 12,
                      color: Colors.orangeAccent,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 12),
        ElevatedButton(
          onPressed: _toggleReady,
          child: Text(_ready ? 'READY ✓ (tap to unready)' : 'TAP WHEN READY'),
        ),
        const SizedBox(height: 16),
        if (roarReady)
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.cyanAccent.withValues(alpha: 0.2),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Colors.cyanAccent, width: 2),
            ),
            child: const Text(
              'ROAR READY — SCREAM!',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w900,
                color: Colors.cyanAccent,
              ),
            ),
          ),
        const SizedBox(height: 16),
        if (_useMotion) ...<Widget>[
          const Card(
            child: Padding(
              padding: EdgeInsets.all(20),
              child: Text(
                'MOTION ACTIVE\n\nFlick to punch • Hold still to guard.\nTouch pad is hidden so only one control scheme runs.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
              ),
            ),
          ),
          if (_micPermission == MicPermissionState.granted &&
              _micLiveStatus != null) ...<Widget>[
            const SizedBox(height: 8),
            Text(
              _micLiveStatus!,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: Colors.cyanAccent,
              ),
            ),
          ],
          if (!_micSkippedByUser &&
              _micPermission != MicPermissionState.granted) ...<Widget>[
            const SizedBox(height: 10),
            if (_micErrorText != null &&
                _micPermission == MicPermissionState.unavailable) ...<Widget>[
              Text(
                _micErrorText!,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 12,
                  color: Colors.orangeAccent,
                ),
              ),
              const SizedBox(height: 6),
            ],
            if (_micPermission == MicPermissionState.denied ||
                _micPermission == MicPermissionState.permanentlyDenied)
              MicPermissionDeniedBanner(
                permanentlyDenied:
                    _micPermission == MicPermissionState.permanentlyDenied,
                onOpenSettings: () => unawaited(_sensors.openMicSettings()),
                onUseHoldFallback: () =>
                    setState(() => _micSkippedByUser = true),
              )
            else
              OutlinedButton.icon(
                onPressed: _micRequestInFlight
                    ? null
                    : () => unawaited(_requestMicWithRationale()),
                icon: const Icon(Icons.mic_rounded, size: 18),
                label: const Text('Enable Mic for ROAR BLAST'),
              ),
          ],
        ] else ...<Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: ElevatedButton(
                  onPressed: () =>
                      _sendPunch(PunchKind.straight, PunchTier.medium),
                  child: const Text('STRAIGHT'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: ElevatedButton(
                  onPressed: () => _sendPunch(PunchKind.hook, PunchTier.medium),
                  child: const Text('HOOK'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: <Widget>[
              Expanded(
                child: ElevatedButton(
                  onPressed: () =>
                      _sendPunch(PunchKind.uppercut, PunchTier.heavy),
                  child: const Text('UPPERCUT'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: GestureDetector(
                  onTapDown: (_) => _sendGuard(true),
                  onTapUp: (_) => _sendGuard(false),
                  onTapCancel: () => _sendGuard(false),
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: Colors.greenAccent.withValues(alpha: 0.25),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.greenAccent),
                    ),
                    child: const Text(
                      'HOLD GUARD',
                      style: TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ElevatedButton(
            onPressed: () {
              _send(
                RoomMessage(
                  type: RoomMessageType.input,
                  roomCode: _roomCode,
                  senderRole: _role,
                  seq: ++_seq,
                  side: _mySide,
                  text: 'superStart',
                  level: 0.85,
                ),
              );
              _send(
                RoomMessage(
                  type: RoomMessageType.input,
                  roomCode: _roomCode,
                  senderRole: _role,
                  seq: ++_seq,
                  side: _mySide,
                  text: 'superRelease',
                  level: 0.85,
                ),
              );
            },
            child: const Text('ROAR BLAST!'),
          ),
        ],
      ],
    );
  }
}
