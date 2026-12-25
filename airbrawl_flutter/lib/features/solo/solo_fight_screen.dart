import 'dart:async';

import 'package:airbrawl/core/config/combat_config.dart';
import 'package:airbrawl/core/config/sensor_config.dart';
import 'package:airbrawl/core/platform/haptics_service.dart';
import 'package:airbrawl/core/platform/wakelock_service.dart';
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
import 'package:airbrawl/features/sensors/mic_level_interface.dart';
import 'package:airbrawl/features/sensors/mic_level_processor.dart';
import 'package:airbrawl/features/sensors/permission_rationale_dialog.dart';
import 'package:airbrawl/features/sensors/sensor_input_service.dart';
import 'package:airbrawl/features/sensors/sensor_models.dart';
import 'package:airbrawl/features/solo/solo_setup_screen.dart';
import 'package:airbrawl/providers/audio_providers.dart';
import 'package:airbrawl/providers/sensor_providers.dart';
import 'package:airbrawl/widgets/keycap_hint.dart';
import 'package:flutter/foundation.dart';
// Serverpod's Flutter packages still build on package:flutter/material.dart.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Landscape Practice fight screen (V3 remediated):
/// - Caches `AudioService`, `SensorInputService`, and `HapticsService` in
///   `initState()` so `ref` is NEVER accessed in `dispose()`, `Timer`, or
///   stream callbacks.
/// - Cancels every timer and subscription on dispose.
/// - Explicit Pause overlay with Resume / Restart / Quit.
/// - Strict audio event ownership & clean handoff to Victory/Defeat Result screen.
/// - Strictly ONE control scheme active at a time (`TOUCH`, `MOTION`, or `KEYS`).
class SoloFightScreen extends ConsumerStatefulWidget {
  const SoloFightScreen({super.key, required this.config});

  final PracticeFightConfig config;

  @override
  ConsumerState<SoloFightScreen> createState() => _SoloFightScreenState();
}

class _SoloFightScreenState extends ConsumerState<SoloFightScreen>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  final FocusNode _focusNode = FocusNode();
  final KeyboardInput _input = KeyboardInput();
  final ArenaParticlePool _particles = ArenaParticlePool(capacity: 150);
  final ArenaBackdropCache _backdropCache = ArenaBackdropCache();
  final SpriteFighterSkin _skin = SpriteFighterSkin.shared;
  final ValueNotifier<int> _repaintTick = ValueNotifier<int>(0);
  final RoarMicTrigger _roarMicTrigger = RoarMicTrigger();

  late final AudioService _audio;
  late final SensorInputService _sensors;
  late final HapticsService _haptics;
  late final FightEngine _engine;
  late final Ticker _ticker;
  late ControlScheme _scheme;

  bool _reduceEffects = false;
  bool _paused = false;
  bool _goingToResult = false;
  bool _navigatedToResult = false;
  bool _holdButtonCharging = false;
  double _holdChargeValue = 0.0;
  Duration? _lastFrameElapsed;
  double _accumulator = 0.0;
  Size _canvasSize = const Size(960, 540);
  double _crowdEnergy = 0.18;
  bool _playedBell = false;
  int _lastCountdownStep = 4;
  FighterPose _prevLeftPose = FighterPose.idle;
  FighterPose _prevRightPose = FighterPose.idle;
  bool _confettiSpawned = false;
  bool _micRequestedInMatch = false;
  bool _micOwnedByScreen = false;
  bool _micInitInProgress = false;
  bool _wasCalibratingMic = false;
  int _micReadyBannerUntilMs = 0;
  String? _micErrorBanner;
  double _micChargeInput = 0.0;
  int? _superMeterFullSinceMs;

  StreamSubscription<PunchEvent>? _punchSub;
  StreamSubscription<GuardChanged>? _guardSub;
  StreamSubscription<double>? _chargeSub;
  Timer? _duckResetTimer;
  Timer? _roundResetTimer;
  Timer? _playbackLoudTimer;
  Timer? _calibSafetyTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // Cache Riverpod dependencies once — never call ref.read in callbacks/dispose!
    _audio = ref.read(audioServiceProvider);
    _sensors = ref.read(sensorInputServiceProvider);
    _haptics = _sensors.haptics;
    _reduceEffects =
        ref.read(calibrationProvider).asData?.value.reduceEffects ?? false;
    _scheme = widget.config.controlScheme;

    unawaited(WakelockService.enable());
    unawaited(
      SystemChrome.setPreferredOrientations(const <DeviceOrientation>[
        DeviceOrientation.landscapeLeft,
        DeviceOrientation.landscapeRight,
      ]),
    );

    final botName = switch (widget.config.difficulty) {
      BotDifficulty.easy => 'ROOKIE',
      BotDifficulty.medium => 'VOLTAGE',
      BotDifficulty.hard => 'ACE VOLT',
    };

    _engine = FightEngine(
      leftInput: _input,
      rightInput: BotInput(
        SparringBot(
          difficulty: widget.config.difficulty,
          seed: CombatConfig.defaultSeed + 1,
        ),
      ),
      leftName: widget.config.playerName,
      rightName: botName,
      opponentLabel: botName,
      quickMatch: widget.config.quickMatch,
    );

    unawaited(_audio.playMusic(SfxId.battleMusic));
    unawaited(_audio.startCrowdAmbience());

    if (_scheme == ControlScheme.motion) {
      _activateMotionSensors();
    }

    _ticker = createTicker(_onTick)..start();
  }

  void _activateMotionSensors() {
    _sensors.startMotion();

    if (kIsWeb || _sensors.motionStatus == MotionSensorStatus.unavailable) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        setState(() => _scheme = ControlScheme.touch);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Motion sensor unavailable — auto-switched to TOUCH controls.',
            ),
          ),
        );
      });
      return;
    }

    _punchSub = _sensors.punchStream.listen((punch) {
      if (!mounted || _paused || punch.isManual) return;
      _input.push(FighterAction.punch(punch.kind, punch.tier));
    });

    _guardSub = _sensors.guardStream.listen((guard) {
      if (!mounted || _paused) return;
      _input.push(
        guard.on ? FighterAction.guardOn() : FighterAction.guardOff(),
      );
    });

    _chargeSub = _sensors.chargeStream.listen((level) {
      if (!mounted || _paused || _navigatedToResult) return;
      final left = _engine.state.left;
      final nowMs = DateTime.now().millisecondsSinceEpoch;
      final diag = _sensors.micDiagnostics;

      // Track transition from calibrating -> ready so banner never gets stuck.
      if (_wasCalibratingMic && !diag.isCalibrating) {
        _wasCalibratingMic = false;
        _micReadyBannerUntilMs = nowMs + 1400;
        _calibSafetyTimer?.cancel();
      } else if (diag.isCalibrating) {
        _wasCalibratingMic = true;
      }

      // Track time since meter reached 100% independently of canAct (punches/hurt).
      final meterFull = left.superMeter >= CombatConfig.maxSuperMeter;
      if (meterFull) {
        _superMeterFullSinceMs ??= nowMs;
      } else {
        _superMeterFullSinceMs = null;
      }

      // Feed progressive voice/air-blow charging directly into the ROAR meter.
      if (!diag.isCalibrating &&
          !meterFull &&
          left.pose != FighterPose.charging &&
          left.pose != FighterPose.blasting &&
          diag.detectedKind != MicInputKind.none) {
        _micChargeInput = level.clamp(0.0, 1.0);
      } else {
        _micChargeInput = 0.0;
      }

      final meterFullForMs = _superMeterFullSinceMs == null
          ? 0
          : (nowMs - _superMeterFullSinceMs!);
      final canAutoArm =
          !diag.isCalibrating &&
          !_sensors.isPlaybackLoud &&
          meterFullForMs >= SensorConfig.micSuperReadyArmDelayMs;

      if (kDebugMode && diag.sampleCount % 12 == 0) {
        debugPrint(
          '[AirBrawlMic] live kind=${diag.detectedKind.name} '
          'rms=${diag.rawRms.toStringAsFixed(4)} db=${diag.dbfs.toStringAsFixed(1)} '
          'zcr=${diag.zcr.toStringAsFixed(3)} crest=${diag.crestFactor.toStringAsFixed(2)} '
          'floor=${diag.noiseFloorDbfs.toStringAsFixed(1)} '
          'thr=${diag.thresholdDbfs.toStringAsFixed(1)} '
          'lvl=${level.toStringAsFixed(2)} meter=${left.superMeter.round()}% '
          'arm=$canAutoArm loudPb=${_sensors.isPlaybackLoud}',
        );
      }

      final event = _roarMicTrigger.update(
        level: level,
        rawRms: diag.rawRms,
        minTriggerRms: _sensors.micMinTriggerRms,
        isSuperReady: left.isSuperReady,
        isCharging: left.pose == FighterPose.charging,
        timestampMs: nowMs,
        canAutoArm: canAutoArm,
      );

      if (event == RoarMicEvent.start && left.isSuperReady) {
        if (kDebugMode) {
          debugPrint(
            '[AirBrawlMic] ROAR START kind=${diag.detectedKind.name} '
            'rms=${diag.rawRms.toStringAsFixed(4)} '
            'db=${diag.dbfs.toStringAsFixed(1)} '
            'floor=${diag.noiseFloorDbfs.toStringAsFixed(1)} '
            'thr=${diag.thresholdDbfs.toStringAsFixed(1)}',
          );
        }
        _superMeterFullSinceMs = null;
        _micChargeInput = 0.0;
        _sensors.startChargeWindow();
        _input.push(FighterAction.superStart());
        _input.push(FighterAction.superCharge(level));
        return;
      }

      if (left.pose == FighterPose.charging) {
        _input.push(FighterAction.superCharge(level));
        unawaited(_audio.updateRoarChargeLevel(level));
        if (level > 0.15) {
          unawaited(_haptics.chargeRising(level));
        }
        if (event == RoarMicEvent.release) {
          final power = _sensors.endChargeWindow();
          if (kDebugMode) {
            debugPrint(
              '[AirBrawlMic] ROAR RELEASE power=${power.toStringAsFixed(2)}',
            );
          }
          _input.push(FighterAction.superRelease(power));
        }
      } else if (!meterFull) {
        _roarMicTrigger.reset();
      }
    });

    unawaited(_ensureMicForMotion());
  }

  void _startCalibrationSafetyTimer() {
    _wasCalibratingMic = true;
    _calibSafetyTimer?.cancel();
    _calibSafetyTimer = Timer(
      const Duration(milliseconds: SensorConfig.micCalibrationMaxMs),
      () {
        if (!mounted) return;
        _sensors.finishMicCalibrationNow();
        _wasCalibratingMic = false;
        _micReadyBannerUntilMs = DateTime.now().millisecondsSinceEpoch + 1400;
      },
    );
  }

  Future<void> _ensureMicForMotion({bool allowPrompt = true}) async {
    if (_micInitInProgress || _navigatedToResult || !mounted) return;
    _micInitInProgress = true;
    try {
      var perm = await _sensors.checkMicPermission();
      if (perm == MicPermissionState.granted) {
        final started = await _sensors.startMic(autoCalibrate: true);
        if (started == MicPermissionState.granted) {
          _micOwnedByScreen = true;
          _micErrorBanner = null;
          _startCalibrationSafetyTimer();
        } else if (mounted) {
          setState(() {
            _micErrorBanner =
                _sensors.lastMicError ?? 'Mic unavailable — check settings';
          });
        }
        return;
      }

      if (!allowPrompt || _micRequestedInMatch || !mounted) return;
      _micRequestedInMatch = true;

      // Pause fight simulation while asking user about microphone permission.
      final wasPaused = _paused;
      if (!wasPaused && mounted) {
        setState(() => _paused = true);
        _lastFrameElapsed = null;
      }
      if (!mounted) return;
      final agreed = await showMicPermissionRationaleDialog(context);
      if (agreed && mounted) {
        perm = await _sensors.requestMicPermission();
        if (perm == MicPermissionState.granted) {
          final started = await _sensors.startMic(autoCalibrate: true);
          if (started == MicPermissionState.granted) {
            _micOwnedByScreen = true;
            _micErrorBanner = null;
            _startCalibrationSafetyTimer();
          } else if (mounted) {
            setState(() {
              _micErrorBanner =
                  _sensors.lastMicError ?? 'Mic unavailable — check settings';
            });
          }
        } else if (mounted) {
          setState(() {
            _micErrorBanner = perm == MicPermissionState.permanentlyDenied
                ? 'Mic denied — enable in Settings'
                : 'Mic permission needed for ROAR';
          });
        }
      } else if (mounted) {
        setState(() => _micErrorBanner = 'Mic disabled for ROAR');
      }
      if (!wasPaused && mounted && !_navigatedToResult) {
        setState(() => _paused = false);
        _lastFrameElapsed = null;
      }
    } finally {
      _micInitInProgress = false;
    }
  }

  void _markPlaybackLoud({int durationMs = 450}) {
    _sensors.setPlaybackLoud(true);
    _playbackLoudTimer?.cancel();
    _playbackLoudTimer = Timer(Duration(milliseconds: durationMs), () {
      if (mounted) {
        _sensors.setPlaybackLoud(false);
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    if (_scheme != ControlScheme.motion) return;
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.inactive ||
        state == AppLifecycleState.detached) {
      if (_micOwnedByScreen) {
        unawaited(_sensors.stopMic());
      }
    } else if (state == AppLifecycleState.resumed &&
        !_paused &&
        !_navigatedToResult) {
      unawaited(_ensureMicForMotion(allowPrompt: false));
    }
  }

  void _togglePause() {
    if (_navigatedToResult) return;
    setState(() => _paused = !_paused);
    _lastFrameElapsed = null;
    if (_paused) {
      _holdButtonCharging = false;
      _micChargeInput = 0.0;
      _roarMicTrigger.reset();
      _superMeterFullSinceMs = null;
      unawaited(_audio.playSfx(SfxId.uiClick));
      unawaited(_audio.pauseFightAudio());
    } else {
      unawaited(_audio.playSfx(SfxId.uiConfirm));
      unawaited(_audio.resumeFightAudio());
      _focusNode.requestFocus();
    }
  }

  void _restartMatch() {
    unawaited(_audio.stopAllFightLoops());
    unawaited(_audio.playSfx(SfxId.uiConfirm));
    context.pushReplacement('/practice/fight', extra: widget.config);
  }

  void _quitToMenu() {
    unawaited(_audio.playSfx(SfxId.uiClick));
    context.go('/home');
  }

  void _onTick(Duration elapsed) {
    final prev = _lastFrameElapsed;
    _lastFrameElapsed = elapsed;
    if (prev == null || _paused || _navigatedToResult) return;

    final rawDt = (elapsed - prev).inMicroseconds / 1000000.0;
    _accumulator += rawDt.clamp(0.0, 0.05);

    while (_accumulator >= CombatConfig.fixedDtSeconds) {
      if (_holdButtonCharging &&
          _engine.state.left.pose == FighterPose.charging) {
        _holdChargeValue = (_holdChargeValue + 0.024).clamp(0.0, 1.0);
        _input.push(FighterAction.superCharge(_holdChargeValue));
        unawaited(_audio.updateRoarChargeLevel(_holdChargeValue));
      }

      // Intro countdown beeps & FIGHT bell/horn (deduped)
      if (_engine.state.phase == MatchPhase.intro) {
        final ticks = _engine.state.phaseTimerTicks;
        final step = (ticks / 22).ceil();
        if (step >= 1 && step <= 3 && step < _lastCountdownStep) {
          _lastCountdownStep = step;
          unawaited(_audio.playSfx(SfxId.countdownBeep, jitterPitch: false));
        }
        if (ticks <= 24 && !_playedBell) {
          _playedBell = true;
          unawaited(_audio.playSfx(SfxId.fightBellHorn, jitterPitch: false));
        }
      } else if (_engine.state.phase == MatchPhase.fighting) {
        _playedBell = false;
        _lastCountdownStep = 4;
      }

      _engine.step(
        leftCrowdRoar: 0.0,
        rightCrowdRoar: 0.0,
        leftMicRoar: _scheme == ControlScheme.motion ? _micChargeInput : 0.0,
      );

      // Ensure charge loop is stopped if neither fighter is charging
      if (_audio.isChargeLoopActive &&
          _engine.state.left.pose != FighterPose.charging &&
          _engine.state.right.pose != FighterPose.charging) {
        unawaited(_audio.stopRoarChargeLoop());
      }

      // Play punch whoosh once on entering punchActive
      if (_engine.state.left.pose == FighterPose.punchActive &&
          _prevLeftPose != FighterPose.punchActive) {
        unawaited(_audio.playWhoosh(pan: -0.45));
      }
      if (_engine.state.right.pose == FighterPose.punchActive &&
          _prevRightPose != FighterPose.punchActive) {
        unawaited(_audio.playWhoosh(pan: 0.45));
      }
      _prevLeftPose = _engine.state.left.pose;
      _prevRightPose = _engine.state.right.pose;

      _processFightEvents();

      _crowdEnergy = (_crowdEnergy - 0.0045).clamp(0.15, 1.0);
      _particles.update(CombatConfig.fixedDtSeconds);
      _accumulator -= CombatConfig.fixedDtSeconds;

      if (_engine.isMatchOver && !_navigatedToResult) {
        _navigatedToResult = true;
        _goingToResult = true;
        _ticker.stop();
        _duckResetTimer?.cancel();
        _roundResetTimer?.cancel();
        unawaited(_audio.stopAllFightLoops());
        final summary = _engine.buildSummary();
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            context.pushReplacement('/practice/result', extra: summary);
          }
        });
        break;
      }
    }

    _repaintTick.value++;
  }

  void _processFightEvents() {
    final layout = CombatLayout.forViewport(
      width: _canvasSize.width,
      height: _canvasSize.height,
    );
    final leftX = layout.screenX(_engine.state.left.posX);
    final rightX = layout.screenX(_engine.state.right.posX);
    final defaultHitY = layout.screenY(CombatConfig.straightContactHeight);

    for (final e in _engine.state.lastTickEvents) {
      final isLeftAttacker = e.side == FighterSide.left;
      final targetX = e.contactX != null
          ? layout.screenX(e.contactX!)
          : (isLeftAttacker ? rightX : leftX);
      final hitY = e.contactY != null
          ? layout.screenY(e.contactY!)
          : defaultHitY;
      final pan = isLeftAttacker ? 0.35 : -0.35;

      switch (e.type) {
        case FightEventType.hit:
          final heavy = e.amount >= 10.5;
          _crowdEnergy = (_crowdEnergy + (heavy ? 0.35 : 0.16)).clamp(0.0, 1.0);
          _particles.spawnBurst(
            x: targetX,
            y: hitY,
            color: isLeftAttacker ? AppTheme.heroGlow : AppTheme.villainGlow,
            count: heavy ? 22 : 14,
            speed: heavy ? 340 : 240,
            reduceEffects: _reduceEffects,
          );
          if (heavy && !_reduceEffects) {
            _particles.spawnShockwave(
              x: targetX,
              y: hitY,
              color: isLeftAttacker ? AppTheme.sunnyYellow : AppTheme.magenta,
              maxRadius: 105,
            );
            _particles.spawnComicBurst(
              x: targetX,
              y: hitY - 48,
              text: isLeftAttacker ? 'BAM!' : 'POW!',
              color: isLeftAttacker ? AppTheme.hotOrange : AppTheme.magenta,
            );
            unawaited(_audio.playSfx(SfxId.crowdOoh, volumeScale: 0.72));
            _markPlaybackLoud(durationMs: 420);
          }
          unawaited(
            _audio.playSfx(
              AudioService.sfxForPunchHit(e.punchKind, e.amount),
              pan: pan,
            ),
          );
          if (!isLeftAttacker && _scheme == ControlScheme.motion) {
            unawaited(_haptics.hitReceived(heavy: heavy));
          }
        case FightEventType.counterHit:
          _crowdEnergy = (_crowdEnergy + 0.45).clamp(0.0, 1.0);
          _particles.spawnBurst(
            x: targetX,
            y: hitY,
            color: Colors.white,
            count: 26,
            speed: 380,
            reduceEffects: _reduceEffects,
          );
          if (!_reduceEffects) {
            _particles.spawnShockwave(
              x: targetX,
              y: hitY,
              color: AppTheme.sunnyYellow,
              maxRadius: 125,
            );
            _particles.spawnComicBurst(
              x: targetX,
              y: hitY - 52,
              text: 'COUNTER!',
              color: AppTheme.sunnyYellow,
            );
          }
          unawaited(_audio.playSfx(SfxId.counterSting, pan: pan));
          unawaited(_audio.playSfx(SfxId.crowdOoh, volumeScale: 0.85));
          _markPlaybackLoud(durationMs: 480);
          if (!isLeftAttacker && _scheme == ControlScheme.motion) {
            unawaited(_haptics.hitReceived(heavy: true));
          }
        case FightEventType.blocked:
          _particles.spawnBurst(
            x: targetX,
            y: hitY,
            color: AppTheme.roarCyan,
            count: 9,
            speed: 170,
            reduceEffects: _reduceEffects,
          );
          unawaited(_audio.playSfx(SfxId.guardBlock, pan: pan));
        case FightEventType.superStart:
          _crowdEnergy = 0.85;
          unawaited(_audio.startRoarChargeLoop());
          _particles.spawnBurst(
            x: isLeftAttacker ? leftX : rightX,
            y: hitY,
            color: AppTheme.roarCyan,
            count: 26,
            inward: true,
            reduceEffects: _reduceEffects,
          );
        case FightEventType.superRelease:
          _crowdEnergy = 1.0;
          _particles.spawnComicBurst(
            x: isLeftAttacker ? leftX : rightX,
            y: hitY - 64,
            text: 'ROAR!',
            color: AppTheme.cyan,
          );
          unawaited(_audio.stopRoarChargeLoop(keepDucked: true));
          unawaited(_audio.playSfx(SfxId.roarRelease, jitterPitch: false));
          _markPlaybackLoud(durationMs: 700);
          if (_scheme == ControlScheme.motion) {
            unawaited(_haptics.blast());
          }
        case FightEventType.superImpact:
          _crowdEnergy = 1.0;
          _particles.spawnBurst(
            x: targetX,
            y: hitY,
            color: AppTheme.roarCyan,
            count: 46,
            speed: 440,
            reduceEffects: _reduceEffects,
          );
          if (!_reduceEffects) {
            _particles.spawnShockwave(
              x: targetX,
              y: hitY,
              color: AppTheme.roarCyan,
              maxRadius: 190,
            );
          }
          unawaited(_audio.playSfx(SfxId.impactRumble, jitterPitch: false));
          unawaited(_audio.playSfx(SfxId.crowdOoh));
          _duckResetTimer?.cancel();
          _duckResetTimer = Timer(const Duration(milliseconds: 550), () {
            if (mounted && !_goingToResult) {
              _audio.setDucking(false);
            }
          });
          if (!isLeftAttacker && _scheme == ControlScheme.motion) {
            unawaited(_haptics.hitReceived(heavy: true));
          }
        case FightEventType.roundEnd:
          _crowdEnergy = 1.0;
          _micChargeInput = 0.0;
          _roarMicTrigger.reset();
          _superMeterFullSinceMs = null;
          _markPlaybackLoud(durationMs: 900);
          _particles.spawnComicBurst(
            x: _canvasSize.width * 0.5,
            y: hitY - 36,
            text: 'K.O.!',
            color: AppTheme.punchRed,
          );
          unawaited(_audio.stopRoarChargeLoop(keepDucked: true));
          unawaited(_audio.playSfx(SfxId.koBoom, jitterPitch: false));
          final isFinalRound =
              _engine.state.left.roundsWon >= _engine.state.roundsToWin ||
              _engine.state.right.roundsWon >= _engine.state.roundsToWin;
          if (!_confettiSpawned && isLeftAttacker) {
            _confettiSpawned = true;
            _particles.spawnConfetti(
              width: _canvasSize.width,
              height: _canvasSize.height,
            );
          }
          if (!isFinalRound && isLeftAttacker) {
            unawaited(_audio.playSfx(SfxId.roundWin, jitterPitch: false));
          }
          _roundResetTimer?.cancel();
          _roundResetTimer = Timer(const Duration(milliseconds: 1200), () {
            if (mounted && !_goingToResult) {
              _audio.setDucking(false);
              _confettiSpawned = false;
            }
          });
        case FightEventType.matchEnd:
          // Result screen plays dedicated non-overlapping victoryTheme or defeatTheme.
          break;
        case FightEventType.fizzle:
          break;
      }
    }
  }

  void _triggerRoarStartOrHold(bool down) {
    if (_paused) return;
    final left = _engine.state.left;
    if (down) {
      if (left.isSuperReady) {
        _holdButtonCharging = true;
        _holdChargeValue = 0.25;
        _input.push(FighterAction.superStart());
      } else if (left.pose == FighterPose.charging) {
        _holdButtonCharging = true;
      }
    } else {
      _holdButtonCharging = false;
      if (left.pose == FighterPose.charging) {
        _input.push(FighterAction.superRelease(_holdChargeValue));
      }
    }
  }

  KeyEventResult _onKeyEvent(FocusNode node, KeyEvent event) {
    if (event is KeyDownEvent &&
        event.logicalKey == LogicalKeyboardKey.escape) {
      _togglePause();
      return KeyEventResult.handled;
    }
    if (_paused || _scheme != ControlScheme.keyboard) {
      return KeyEventResult.ignored;
    }

    final label = event.logicalKey.keyLabel;
    if (label.isEmpty) return KeyEventResult.ignored;
    if (event is KeyDownEvent ||
        event is KeyUpEvent ||
        event is KeyRepeatEvent) {
      final isDown = event is KeyDownEvent || event is KeyRepeatEvent;
      final isRepeat = event is KeyRepeatEvent;
      final left = _engine.state.left;
      _input.handleKeyLabel(
        label: label,
        isDown: isDown,
        isRepeat: isRepeat,
        side: FighterSide.left,
        isSuperReady: left.isSuperReady,
        isCharging: left.pose == FighterPose.charging,
      );
      if (label == ' ' || label.trim().toUpperCase() == 'SPACE') {
        _holdButtonCharging =
            isDown && (left.isSuperReady || left.pose == FighterPose.charging);
        if (isDown && left.isSuperReady) {
          _holdChargeValue = 0.35;
        }
      }
      if (KeyboardInput.isControlKeyLabel(label)) {
        return KeyEventResult.handled;
      }
      return KeyEventResult.ignored;
    }
    return KeyEventResult.ignored;
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _ticker.dispose();
    _repaintTick.dispose();
    _focusNode.dispose();
    _backdropCache.dispose();
    _duckResetTimer?.cancel();
    _roundResetTimer?.cancel();
    _playbackLoudTimer?.cancel();
    _calibSafetyTimer?.cancel();
    _sensors.setPlaybackLoud(false);
    unawaited(_punchSub?.cancel());
    unawaited(_guardSub?.cancel());
    unawaited(_chargeSub?.cancel());
    if (_micOwnedByScreen) {
      unawaited(_sensors.stopMic());
    }
    // Uses cached _audio — ZERO ref.read() calls in dispose!
    unawaited(_audio.stopRoarChargeLoop());
    unawaited(_audio.stopCrowdAmbience());
    if (!_goingToResult) {
      unawaited(_audio.playMusic(SfxId.menuMusic));
    }
    unawaited(WakelockService.disable());
    unawaited(SystemChrome.setPreferredOrientations(DeviceOrientation.values));
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    _reduceEffects =
        ref.watch(calibrationProvider).asData?.value.reduceEffects ?? false;

    return Focus(
      focusNode: _focusNode,
      autofocus: true,
      onFocusChange: (focused) {
        if (!focused) {
          _holdButtonCharging = false;
          _input.releaseHeldKeys(
            isCharging: _engine.state.left.pose == FighterPose.charging,
          );
        }
      },
      onKeyEvent: _onKeyEvent,
      child: Scaffold(
        backgroundColor: AppTheme.bgDeep,
        body: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              _canvasSize = Size(constraints.maxWidth, constraints.maxHeight);
              return Stack(
                fit: StackFit.expand,
                children: <Widget>[
                  Positioned.fill(
                    child: RepaintBoundary(
                      child: ValueListenableBuilder<int>(
                        valueListenable: _repaintTick,
                        builder: (context, _, _) {
                          return CustomPaint(
                            painter: ArenaPainter(
                              state: _engine.state,
                              particles: _particles,
                              backdropCache: _backdropCache,
                              skin: _skin,
                              reduceEffects: _reduceEffects,
                              crowdEnergy: _crowdEnergy,
                              repaint: _repaintTick,
                            ),
                          );
                        },
                      ),
                    ),
                  ),

                  // Pause trigger (available in every scheme)
                  Positioned(
                    top: 6,
                    left: 6,
                    child: IconButton(
                      tooltip: 'Pause (Esc)',
                      onPressed: _togglePause,
                      icon: const Icon(
                        Icons.pause_circle_outline_rounded,
                        color: Colors.white70,
                        size: 28,
                      ),
                    ),
                  ),

                  // TOUCH scheme ONLY
                  if (_scheme == ControlScheme.touch && !_paused)
                    _buildTouchOverlay(),

                  // MOTION scheme cue (clean, compact, non-obstructive — zero buttons)
                  if (_scheme == ControlScheme.motion && !_paused)
                    _buildMotionRoarPrompt(),

                  // KEYBOARD scheme ONLY (desktop/web)
                  if (kIsWeb && _scheme == ControlScheme.keyboard && !_paused)
                    const Positioned(
                      bottom: 8,
                      left: 12,
                      right: 12,
                      child: Center(
                        child: ControlsLegendStrip(
                          showPlayer2: false,
                          compact: true,
                          showPauseHint: true,
                        ),
                      ),
                    ),

                  // Polished Arcade Pause Overlay
                  if (_paused) _buildPauseOverlay(),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildMotionRoarPrompt() {
    return Positioned(
      left: 0,
      right: 0,
      bottom: 10,
      child: IgnorePointer(
        child: Center(
          child: ValueListenableBuilder<int>(
            valueListenable: _repaintTick,
            builder: (context, _, _) {
              final f = _engine.state.left;
              final diag = _sensors.micDiagnostics;
              final nowMs = DateTime.now().millisecondsSinceEpoch;
              final charging = f.pose == FighterPose.charging;
              final meterFull = f.superMeter >= CombatConfig.maxSuperMeter;
              final showReadyBanner =
                  !diag.isCalibrating &&
                  _micErrorBanner == null &&
                  nowMs < _micReadyBannerUntilMs;
              final activeInput =
                  !diag.isCalibrating &&
                  !charging &&
                  !meterFull &&
                  diag.detectedKind != MicInputKind.none &&
                  diag.chargeLevel > 0.08;

              if (_micErrorBanner == null &&
                  !diag.isCalibrating &&
                  !showReadyBanner &&
                  !activeInput &&
                  !meterFull &&
                  !charging) {
                return const SizedBox.shrink();
              }

              final Color color;
              final IconData icon;
              final String label;
              double? barValue;

              if (_micErrorBanner != null) {
                color = AppTheme.dangerRed;
                icon = Icons.mic_off_rounded;
                label = _micErrorBanner!;
              } else if (diag.isCalibrating) {
                color = AppTheme.roarCyan;
                icon = Icons.mic_rounded;
                label = 'CALIBRATING MIC...';
              } else if (charging) {
                color = AppTheme.sunnyYellow;
                icon = Icons.graphic_eq_rounded;
                barValue = diag.chargeLevel.clamp(0.0, 1.0);
                label = 'ROAR ${(barValue * 100).round()}%';
              } else if (meterFull) {
                color = AppTheme.roarCyan;
                icon = Icons.mic_rounded;
                label = 'SHOUT OR BLOW FOR ROAR!';
              } else if (activeInput) {
                final isBlow = diag.detectedKind == MicInputKind.blow;
                color = isBlow ? AppTheme.roarCyan : AppTheme.heroGlow;
                icon = isBlow
                    ? Icons.air_rounded
                    : Icons.record_voice_over_rounded;
                barValue = (f.superMeter / CombatConfig.maxSuperMeter).clamp(
                  0.0,
                  1.0,
                );
                label = isBlow ? 'BLOW +ROAR' : 'VOICE +ROAR';
              } else {
                color = AppTheme.successGreen;
                icon = Icons.check_circle_rounded;
                label = 'MIC READY';
              }

              return Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 13,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xCC0D1028),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: color, width: 1.4),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Icon(icon, size: 15, color: color),
                    const SizedBox(width: 6),
                    Text(
                      label,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 0.5,
                        color: color,
                      ),
                    ),
                    if (barValue != null) ...<Widget>[
                      const SizedBox(width: 8),
                      SizedBox(
                        width: 56,
                        height: 5,
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: LinearProgressIndicator(
                            value: barValue,
                            backgroundColor: Colors.white24,
                            valueColor: AlwaysStoppedAnimation<Color>(color),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildPauseOverlay() {
    return Positioned.fill(
      child: Container(
        color: const Color(0xCC040614),
        alignment: Alignment.center,
        child: Container(
          width: 310,
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: AppTheme.bgCard,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: AppTheme.roarCyan, width: 1.8),
            boxShadow: <BoxShadow>[
              BoxShadow(
                color: AppTheme.roarCyan.withValues(alpha: 0.22),
                blurRadius: 32,
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(
                'PAUSED',
                textAlign: TextAlign.center,
                style: AppTheme.displayTitle(size: 26, color: Colors.white),
              ),
              const SizedBox(height: 18),
              ElevatedButton.icon(
                onPressed: _togglePause,
                icon: const Icon(Icons.play_arrow_rounded),
                label: const Text('RESUME'),
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: _restartMatch,
                icon: const Icon(Icons.replay_rounded),
                label: const Text('RESTART MATCH'),
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: () => context.push('/how-to-play'),
                icon: const Icon(Icons.help_outline_rounded),
                label: const Text('HOW TO PLAY'),
              ),
              const SizedBox(height: 10),
              TextButton.icon(
                onPressed: _quitToMenu,
                icon: const Icon(Icons.home_rounded),
                label: const Text('QUIT TO MENU'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTouchOverlay() {
    return Positioned(
      left: 16,
      right: 16,
      bottom: 12,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: <Widget>[
          GestureDetector(
            onTapDown: (_) => _input.push(FighterAction.guardOn()),
            onTapUp: (_) => _input.push(FighterAction.guardOff()),
            onTapCancel: () => _input.push(FighterAction.guardOff()),
            child: Container(
              width: 112,
              height: 68,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: AppTheme.successGreen.withValues(alpha: 0.24),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppTheme.successGreen, width: 2.0),
              ),
              child: const Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Icon(Icons.shield_rounded, color: AppTheme.successGreen),
                  Text(
                    'GUARD',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w900,
                      color: AppTheme.successGreen,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const Spacer(),
          ValueListenableBuilder<int>(
            valueListenable: _repaintTick,
            builder: (context, _, _) {
              final f = _engine.state.left;
              final ready = f.isSuperReady || f.pose == FighterPose.charging;
              return GestureDetector(
                onTapDown: (_) => _triggerRoarStartOrHold(true),
                onTapUp: (_) => _triggerRoarStartOrHold(false),
                onTapCancel: () => _triggerRoarStartOrHold(false),
                child: Opacity(
                  opacity: ready ? 1.0 : 0.35,
                  child: Container(
                    width: 84,
                    height: 68,
                    margin: const EdgeInsets.only(right: 10),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: AppTheme.roarCyan.withValues(alpha: 0.25),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: AppTheme.roarCyan, width: 2.0),
                    ),
                    child: Text(
                      f.pose == FighterPose.charging ? 'FIRE!' : 'ROAR',
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w900,
                        color: AppTheme.roarCyan,
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
          _TouchPunchBtn(
            label: 'STR',
            color: AppTheme.heroOrange,
            onTap: () => _input.push(
              FighterAction.punch(PunchKind.straight, PunchTier.medium),
            ),
          ),
          const SizedBox(width: 8),
          _TouchPunchBtn(
            label: 'HOOK',
            color: AppTheme.heroGlow,
            onTap: () => _input.push(
              FighterAction.punch(PunchKind.hook, PunchTier.medium),
            ),
          ),
          const SizedBox(width: 8),
          _TouchPunchBtn(
            label: 'UPPER',
            color: AppTheme.dangerRed,
            onTap: () => _input.push(
              FighterAction.punch(PunchKind.uppercut, PunchTier.heavy),
            ),
          ),
        ],
      ),
    );
  }
}

class _TouchPunchBtn extends StatelessWidget {
  const _TouchPunchBtn({
    required this.label,
    required this.color,
    required this.onTap,
  });

  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: color.withValues(alpha: 0.24),
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          width: 72,
          height: 68,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: color, width: 2.0),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w900,
              color: color,
            ),
          ),
        ),
      ),
    );
  }
}
