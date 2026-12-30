import 'dart:async';

import 'package:airbrawl/core/config/sensor_config.dart';
import 'package:airbrawl/core/platform/haptics_service.dart';
import 'package:airbrawl/features/sensors/mic_level_processor.dart';
import 'package:airbrawl/features/sensors/mic_level_service.dart';
import 'package:airbrawl/features/sensors/motion_sensor_service.dart';
import 'package:airbrawl/features/sensors/sensor_models.dart';
import 'package:airbrawl/features/sensors/sensor_processor.dart';
import 'package:flutter/foundation.dart' show debugPrint;

/// Status of the hardware motion sensor stream.
enum MotionSensorStatus { idle, active, unavailable }

/// Live microphone diagnostic snapshot (surfaced only in separate dev tools).
class MicDiagnostics {
  const MicDiagnostics({
    required this.permissionState,
    required this.streamActive,
    required this.sampleCount,
    required this.rawRms,
    required this.dbfs,
    required this.zcr,
    required this.crestFactor,
    required this.voiceLevel,
    required this.blowLevel,
    required this.detectedKind,
    required this.noiseFloorDbfs,
    required this.thresholdDbfs,
    required this.chargeLevel,
    required this.isCalibrating,
    required this.isLoudPlayback,
    this.lastError,
  });

  final MicPermissionState permissionState;
  final bool streamActive;
  final int sampleCount;
  final double rawRms;
  final double dbfs;
  final double zcr;
  final double crestFactor;
  final double voiceLevel;
  final double blowLevel;
  final MicInputKind detectedKind;
  final double noiseFloorDbfs;
  final double thresholdDbfs;
  final double chargeLevel;
  final bool isCalibrating;
  final bool isLoudPlayback;
  final String? lastError;
}

/// Isolated, testable coordinator combining `userAccelerometer`, microphone
/// loudness, calibration routines, haptics, and manual fallback inputs.
class SensorInputService {
  SensorInputService({
    SensorProcessor? processor,
    MicLevelProcessor? micProcessor,
    MicLevelService? micService,
    MotionSensorService? motionService,
    HapticsService? haptics,
  }) : _processor = processor ?? SensorProcessor(),
       _micProcessor = micProcessor ?? MicLevelProcessor(),
       _micService = micService ?? createMicLevelService(),
       _motionService = motionService ?? createMotionSensorService(),
       _haptics = haptics ?? HapticsService();

  final SensorProcessor _processor;
  final MicLevelProcessor _micProcessor;
  final MicLevelService _micService;
  final MotionSensorService _motionService;
  final HapticsService _haptics;

  final StreamController<PunchEvent> _punchController =
      StreamController<PunchEvent>.broadcast();
  final StreamController<GuardChanged> _guardController =
      StreamController<GuardChanged>.broadcast();
  final StreamController<double> _chargeController =
      StreamController<double>.broadcast();
  final StreamController<SensorDebugSample> _debugController =
      StreamController<SensorDebugSample>.broadcast();
  final StreamController<MotionStatusInfo> _motionStatusController =
      StreamController<MotionStatusInfo>.broadcast();

  StreamSubscription<MotionSample>? _motionSampleSub;
  StreamSubscription<MotionStatusInfo>? _motionStatusSub;
  StreamSubscription<MicFrameFeatures>? _micSub;

  MotionSensorStatus _motionStatus = MotionSensorStatus.idle;
  MotionStatusInfo _motionStatusInfo = MotionStatusInfo.idle;
  MicPermissionState _micStatus = MicPermissionState.unknown;
  Future<MicPermissionState>? _permissionRequestInFlight;
  int _micOpGen = 0;
  int _micDiagFrames = 0;
  bool _isLoudPlayback = false;
  double _lastChargeLevel = 0.0;
  bool _manualGuardOn = false;
  bool _disposed = false;

  // Calibration capture buffers (temporary in memory, cleared right after use)
  bool _capturingNoise = false;
  final List<double> _noiseSamples = <double>[];
  bool _capturingMicAmbient = false;
  bool _capturingMicBlow = false;
  final List<double> _micCalibrationSamples = <double>[];

  Stream<PunchEvent> get punchStream => _punchController.stream;
  Stream<GuardChanged> get guardStream => _guardController.stream;
  Stream<double> get chargeStream => _chargeController.stream;
  Stream<SensorDebugSample> get debugStream => _debugController.stream;
  Stream<MotionStatusInfo> get motionStatusStream =>
      _motionStatusController.stream;

  MotionSensorStatus get motionStatus => _motionStatus;
  MotionStatusInfo get motionStatusInfo => _motionStatusInfo;
  String? get motionUnavailableMessage => _motionStatusInfo.message;
  bool get hasReceivedMotionEvent => _motionService.hasReceivedEvent;
  MicPermissionState get micStatus => _micStatus;
  double get lastChargeLevel => _lastChargeLevel;
  double get chargePeak => _micProcessor.chargePeak;
  double get chargeAverage => _micProcessor.chargeAverage;
  double get chargePower => _micProcessor.chargePower;
  bool get isGuardOn => _processor.isGuardOn || _manualGuardOn;
  bool get isMicListening => _micService.isListening;
  bool get isPlaybackLoud => _isLoudPlayback;
  MicInputKind get lastMicKind => _micProcessor.detectedKind;
  double get micMinTriggerRms => _micProcessor.detectedKind == MicInputKind.blow
      ? SensorConfig.micMinTriggerRmsBlow
      : _micProcessor.minTriggerRms;
  String? get lastMicError => _micService.lastError;
  MicDiagnostics get micDiagnostics => MicDiagnostics(
    permissionState: _micStatus,
    streamActive: _micService.isListening,
    sampleCount: _micService.sampleCount,
    rawRms: _micProcessor.lastRawRms,
    dbfs: _micProcessor.lastDbfs,
    zcr: _micProcessor.lastZcr,
    crestFactor: _micProcessor.lastCrestFactor,
    voiceLevel: _micProcessor.lastVoiceLevel,
    blowLevel: _micProcessor.lastBlowLevel,
    detectedKind: _micProcessor.detectedKind,
    noiseFloorDbfs: _micProcessor.noiseFloorDbfs,
    thresholdDbfs: _micProcessor.detectionThresholdDbfs,
    chargeLevel: _lastChargeLevel,
    isCalibrating: _micProcessor.isAutoCalibrating,
    isLoudPlayback: _isLoudPlayback,
    lastError: _micService.lastError,
  );
  CalibrationData get calibration => _processor.calibration;
  HapticsService get haptics => _haptics;

  /// Marks whether loud speaker SFX/ROAR playback is active so the mic gate
  /// raises its rejection margin temporarily.
  void setPlaybackLoud(bool loud) {
    _isLoudPlayback = loud;
  }

  /// Starts a short room-noise auto-calibration window on the active mic stream.
  void beginMicNoiseCalibration({
    int durationMs = SensorConfig.micStartupCalibrationMs,
  }) {
    _micProcessor.beginAutoCalibration(durationMs: durationMs);
  }

  /// Forces startup calibration to complete immediately (safety timeout guard).
  void finishMicCalibrationNow() {
    _micProcessor.finishCalibrationNow();
  }

  void applyCalibration(CalibrationData data) {
    _processor.updateCalibration(data);
    _micProcessor.configure(
      ambient: data.micAmbient,
      blowMax: data.micBlowMax,
      chargeMethod: data.chargeMethod,
    );
  }

  void _applyMotionStatusInfo(MotionStatusInfo info) {
    if (_motionStatusInfo == info) return;
    _motionStatusInfo = info;
    if (info.isUsable) {
      _motionStatus = MotionSensorStatus.active;
    } else if (info.isUnavailable) {
      _motionStatus = MotionSensorStatus.unavailable;
    } else {
      _motionStatus = MotionSensorStatus.idle;
    }
    if (!_motionStatusController.isClosed) {
      _motionStatusController.add(info);
    }
  }

  void _ensureMotionSubscriptions() {
    _motionStatusSub ??= _motionService.statusStream.listen(
      _applyMotionStatusInfo,
    );
    _motionSampleSub ??= _motionService.sampleStream.listen((event) {
      final ts = DateTime.now().millisecondsSinceEpoch;
      if (_capturingNoise) {
        _noiseSamples.add(Vec3(event.x, event.y, event.z).magnitude);
      }

      final result = _processor.processSample(
        x: event.x,
        y: event.y,
        z: event.z,
        timestampMs: ts,
        micLevel: _lastChargeLevel,
      );

      if (!_debugController.isClosed) {
        _debugController.add(result.debugSample);
      }
      if (result.punch != null && !_punchController.isClosed) {
        _punchController.add(result.punch!);
        unawaited(_haptics.punchSent(result.punch!.tier));
      }
      if (result.guardChanged != null && !_guardController.isClosed) {
        _guardController.add(result.guardChanged!);
      }
    });
  }

  /// Starts listening to device motion asynchronously, checking secure context,
  /// browser `DeviceMotionEvent` availability, and `requestPermission()` when
  /// [fromUserGesture] is `true`.
  Future<MotionStatusInfo> startMotionAsync({
    bool fromUserGesture = false,
  }) async {
    if (_disposed) {
      return const MotionStatusInfo(
        state: MotionAvailabilityState.temporarilyUnavailable,
      );
    }
    _ensureMotionSubscriptions();
    final info = await _motionService.start(fromUserGesture: fromUserGesture);
    _applyMotionStatusInfo(info);
    return info;
  }

  /// Starts listening to device motion without prompting for browser permission.
  /// Prefer [startMotionAsync] from user gestures so permission prompts succeed.
  void startMotion() {
    if (_disposed || _motionService.isListening) return;
    unawaited(startMotionAsync(fromUserGesture: false));
  }

  void stopMotion() {
    _motionService.stop();
    if (_motionStatus == MotionSensorStatus.active ||
        _motionStatusInfo.state == MotionAvailabilityState.waitingForEvents ||
        _motionStatusInfo.state ==
            MotionAvailabilityState.temporarilyUnavailable) {
      _applyMotionStatusInfo(MotionStatusInfo.idle);
    }
  }

  /// Checks current microphone permission without prompting the user.
  Future<MicPermissionState> checkMicPermission() async {
    _micStatus = await _micService.checkPermission();
    return _micStatus;
  }

  /// Requests microphone permission (ONLY call after showing rationale UI).
  /// Deduplicated so simultaneous screens never trigger duplicate OS prompts.
  Future<MicPermissionState> requestMicPermission() {
    final active = _permissionRequestInFlight;
    if (active != null) return active;
    final future = _micService.requestPermission().then((state) {
      _micStatus = state;
      return state;
    });
    _permissionRequestInFlight = future.whenComplete(() {
      _permissionRequestInFlight = null;
    });
    return _permissionRequestInFlight!;
  }

  /// Starts streaming normalized mic loudness levels (0..1).
  Future<MicPermissionState> startMic({bool autoCalibrate = false}) async {
    final opGen = ++_micOpGen;
    if (_disposed) {
      debugPrint(
        '[AirBrawlMicDiag][svc] startMic(op=$opGen) aborted: disposed',
      );
      return MicPermissionState.unavailable;
    }
    debugPrint(
      '[AirBrawlMicDiag][svc] startMic(op=$opGen) begin '
      'isListening=${_micService.isListening} autoCalibrate=$autoCalibrate',
    );
    if (!_micService.isListening) {
      final state = await _micService.start();
      if (opGen != _micOpGen || _disposed) {
        debugPrint(
          '[AirBrawlMicDiag][svc] startMic(op=$opGen) superseded by '
          'op=$_micOpGen after _micService.start() -> $state',
        );
        return _micStatus;
      }
      _micStatus = state;
      debugPrint(
        '[AirBrawlMicDiag][svc] startMic(op=$opGen) _micService.start() -> '
        '$state err=${_micService.lastError}',
      );
      if (state != MicPermissionState.granted) {
        return state;
      }
    } else {
      _micStatus = MicPermissionState.granted;
    }

    if (autoCalibrate) {
      _micProcessor.beginAutoCalibration();
      debugPrint('[AirBrawlMicDiag][svc] beginAutoCalibration()');
    }

    _micDiagFrames = 0;
    if (_micSub == null) {
      debugPrint(
        '[AirBrawlMicDiag][svc] attaching frameFeaturesStream listener',
      );
      _micSub = _micService.frameFeaturesStream.listen(
        (features) {
          if (_capturingMicAmbient || _capturingMicBlow) {
            _micCalibrationSamples.add(features.rms);
          }
          final level = _micProcessor.processFrameFeatures(
            rms: features.rms,
            zcr: features.zcr,
            crestFactor: features.crestFactor,
            isLoudPlayback: _isLoudPlayback,
          );
          _lastChargeLevel = level;
          _micDiagFrames++;
          if (_micDiagFrames == 1 ||
              _micDiagFrames == 5 ||
              _micDiagFrames % 25 == 0 ||
              _micProcessor.detectedKind != MicInputKind.none) {
            debugPrint(
              '[AirBrawlMicDiag][svc] frame #$_micDiagFrames '
              'rms=${features.rms.toStringAsFixed(4)} '
              'db=${_micProcessor.lastDbfs.toStringAsFixed(1)} '
              'zcr=${features.zcr.toStringAsFixed(3)} '
              'crest=${features.crestFactor.toStringAsFixed(2)} '
              'voice=${_micProcessor.lastVoiceLevel.toStringAsFixed(2)} '
              'blow=${_micProcessor.lastBlowLevel.toStringAsFixed(2)} '
              'kind=${_micProcessor.detectedKind.name} '
              'floor=${_micProcessor.noiseFloorDbfs.toStringAsFixed(1)} '
              'thr=${_micProcessor.detectionThresholdDbfs.toStringAsFixed(1)} '
              'cal=${_micProcessor.isAutoCalibrating} '
              'loudPb=$_isLoudPlayback '
              'outLvl=${level.toStringAsFixed(3)} '
              'hasListeners=${_chargeController.hasListener}',
            );
          }
          if (!_chargeController.isClosed) {
            _chargeController.add(level);
          }
        },
        onError: (Object err) {
          debugPrint('[AirBrawlMicDiag][svc] frameFeaturesStream error: $err');
        },
        onDone: () {
          debugPrint('[AirBrawlMicDiag][svc] frameFeaturesStream onDone');
        },
      );
    }
    return _micStatus;
  }

  Future<void> stopMic() async {
    final opGen = ++_micOpGen;
    final sub = _micSub;
    _micSub = null;
    _lastChargeLevel = 0.0;
    debugPrint(
      '[AirBrawlMicDiag][svc] stopMic(op=$opGen) stopping '
      'wasListening=${_micService.isListening} hadSub=${sub != null}',
    );
    if (sub != null) {
      unawaited(sub.cancel());
    }
    await _micService.stop();
  }

  Future<bool> openMicSettings() => _micService.openSettings();

  /// Measures 2 seconds of ambient vibration noise and returns the RMS value.
  Future<double> measureNoiseBaseline({
    Duration duration = const Duration(
      milliseconds: SensorConfig.noiseCalibrationMs,
    ),
  }) async {
    startMotion();
    _noiseSamples.clear();
    _capturingNoise = true;
    try {
      await Future<void>.delayed(duration);
    } finally {
      _capturingNoise = false;
    }
    final rms = SensorProcessor.computeNoiseRms(_noiseSamples);
    _noiseSamples.clear();
    return rms;
  }

  /// Captures 1 second of ambient mic RMS (requires mic already started).
  Future<double> measureMicAmbient({
    Duration duration = const Duration(
      milliseconds: SensorConfig.micAmbientCalibrationMs,
    ),
  }) async {
    _micCalibrationSamples.clear();
    _capturingMicAmbient = true;
    try {
      await Future<void>.delayed(duration);
    } finally {
      _capturingMicAmbient = false;
    }
    final ambient = MicLevelProcessor.computeAmbient(_micCalibrationSamples);
    _micCalibrationSamples.clear();
    _micProcessor.configure(ambient: ambient);
    return ambient;
  }

  /// Captures 1 second of blowing RMS to calibrate BLOW max level.
  Future<double> measureMicBlowMax({
    Duration duration = const Duration(
      milliseconds: SensorConfig.micBlowCalibrationMs,
    ),
  }) async {
    _micCalibrationSamples.clear();
    _capturingMicBlow = true;
    try {
      await Future<void>.delayed(duration);
    } finally {
      _capturingMicBlow = false;
    }
    final blowMax = MicLevelProcessor.computeBlowMax(_micCalibrationSamples);
    _micCalibrationSamples.clear();
    _micProcessor.configure(blowMax: blowMax);
    return blowMax;
  }

  void startChargeWindow() => _micProcessor.startChargeWindow();

  double endChargeWindow() => _micProcessor.endChargeWindow();

  /// Manual / button / keyboard punch fallback.
  void emitManualPunch(
    PunchKind kind, {
    PunchTier tier = PunchTier.medium,
  }) {
    final ts = DateTime.now().millisecondsSinceEpoch;
    final dir = switch (kind) {
      PunchKind.straight => const Vec3(0, 0, 1),
      PunchKind.hook => const Vec3(1, 0, 0),
      PunchKind.uppercut => const Vec3(0, 1, 0),
    };
    final peak = switch (tier) {
      PunchTier.light => 14.0,
      PunchTier.medium => 21.0,
      PunchTier.heavy => 29.0,
    };
    final event = PunchEvent(
      kind: kind,
      tier: tier,
      peak: peak,
      direction: dir,
      timestampMs: ts,
      isManual: true,
    );
    if (!_punchController.isClosed) {
      _punchController.add(event);
    }
    unawaited(_haptics.punchSent(tier));
  }

  /// Manual / button / keyboard guard fallback.
  void setManualGuard(bool on) {
    if (_manualGuardOn == on) return;
    _manualGuardOn = on;
    if (!_guardController.isClosed) {
      _guardController.add(
        GuardChanged(
          on: on,
          timestampMs: DateTime.now().millisecondsSinceEpoch,
        ),
      );
    }
  }

  /// Manual / HOLD-BUTTON charge fallback (0..1).
  void setManualCharge(double level) {
    final clamped = level.isFinite ? level.clamp(0.0, 1.0) : 0.0;
    _lastChargeLevel = clamped;
    if (!_chargeController.isClosed) {
      _chargeController.add(clamped);
    }
    if (clamped > 0.15) {
      unawaited(_haptics.chargeRising(clamped));
    }
  }

  Future<void> dispose() async {
    _disposed = true;
    stopMotion();
    await _motionSampleSub?.cancel();
    await _motionStatusSub?.cancel();
    _motionSampleSub = null;
    _motionStatusSub = null;
    await _motionService.dispose();
    await stopMic();
    await _micService.dispose();
    await _punchController.close();
    await _guardController.close();
    await _chargeController.close();
    await _debugController.close();
    await _motionStatusController.close();
  }
}
