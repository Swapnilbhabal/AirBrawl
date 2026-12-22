import 'dart:async';

import 'package:airbrawl/core/config/sensor_config.dart';
import 'package:airbrawl/core/platform/haptics_service.dart';
import 'package:airbrawl/features/sensors/mic_level_processor.dart';
import 'package:airbrawl/features/sensors/mic_level_service.dart';
import 'package:airbrawl/features/sensors/sensor_models.dart';
import 'package:airbrawl/features/sensors/sensor_processor.dart';
import 'package:flutter/foundation.dart';
import 'package:sensors_plus/sensors_plus.dart';

/// Status of the hardware motion sensor stream.
enum MotionSensorStatus { idle, active, unavailable }

/// Isolated, testable coordinator combining `userAccelerometer`, microphone
/// loudness, calibration routines, haptics, and manual fallback inputs.
class SensorInputService {
  SensorInputService({
    SensorProcessor? processor,
    MicLevelProcessor? micProcessor,
    MicLevelService? micService,
    HapticsService? haptics,
  }) : _processor = processor ?? SensorProcessor(),
       _micProcessor = micProcessor ?? MicLevelProcessor(),
       _micService = micService ?? createMicLevelService(),
       _haptics = haptics ?? HapticsService();

  final SensorProcessor _processor;
  final MicLevelProcessor _micProcessor;
  final MicLevelService _micService;
  final HapticsService _haptics;

  final StreamController<PunchEvent> _punchController =
      StreamController<PunchEvent>.broadcast();
  final StreamController<GuardChanged> _guardController =
      StreamController<GuardChanged>.broadcast();
  final StreamController<double> _chargeController =
      StreamController<double>.broadcast();
  final StreamController<SensorDebugSample> _debugController =
      StreamController<SensorDebugSample>.broadcast();

  StreamSubscription<UserAccelerometerEvent>? _accelSub;
  StreamSubscription<double>? _micSub;

  MotionSensorStatus _motionStatus = MotionSensorStatus.idle;
  MicPermissionState _micStatus = MicPermissionState.unknown;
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

  MotionSensorStatus get motionStatus => _motionStatus;
  MicPermissionState get micStatus => _micStatus;
  double get lastChargeLevel => _lastChargeLevel;
  double get chargePeak => _micProcessor.chargePeak;
  double get chargeAverage => _micProcessor.chargeAverage;
  double get chargePower => _micProcessor.chargePower;
  bool get isGuardOn => _processor.isGuardOn || _manualGuardOn;
  bool get isMicListening => _micService.isListening;
  CalibrationData get calibration => _processor.calibration;
  HapticsService get haptics => _haptics;

  void applyCalibration(CalibrationData data) {
    _processor.updateCalibration(data);
    _micProcessor.configure(
      ambient: data.micAmbient,
      blowMax: data.micBlowMax,
      chargeMethod: data.chargeMethod,
    );
  }

  /// Starts listening to `userAccelerometer` at game rate.
  /// Never throws if sensors are absent (e.g., desktop/web browsers).
  void startMotion() {
    if (_disposed || _accelSub != null) return;

    if (kIsWeb) {
      // Browsers often restrict or spoof DeviceMotion without HTTPS/gesture.
      _motionStatus = MotionSensorStatus.unavailable;
      return;
    }

    try {
      _accelSub =
          userAccelerometerEventStream(
            samplingPeriod: SensorInterval.gameInterval,
          ).listen(
            (event) {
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
            },
            onError: (_) {
              _motionStatus = MotionSensorStatus.unavailable;
              stopMotion();
            },
            cancelOnError: false,
          );
      _motionStatus = MotionSensorStatus.active;
    } catch (_) {
      _motionStatus = MotionSensorStatus.unavailable;
    }
  }

  void stopMotion() {
    unawaited(_accelSub?.cancel());
    _accelSub = null;
    if (_motionStatus == MotionSensorStatus.active) {
      _motionStatus = MotionSensorStatus.idle;
    }
  }

  /// Checks current microphone permission without prompting the user.
  Future<MicPermissionState> checkMicPermission() async {
    _micStatus = await _micService.checkPermission();
    return _micStatus;
  }

  /// Requests microphone permission (ONLY call after showing rationale UI).
  Future<MicPermissionState> requestMicPermission() async {
    _micStatus = await _micService.requestPermission();
    return _micStatus;
  }

  /// Starts streaming normalized mic loudness levels (0..1).
  Future<MicPermissionState> startMic() async {
    if (_disposed) return MicPermissionState.unavailable;
    if (_micService.isListening) return MicPermissionState.granted;

    final state = await _micService.start();
    _micStatus = state;
    if (state != MicPermissionState.granted) return state;

    _micSub ??= _micService.rawRmsStream.listen((rawRms) {
      if (_capturingMicAmbient || _capturingMicBlow) {
        _micCalibrationSamples.add(rawRms);
      }
      final level = _micProcessor.processRawRms(rawRms);
      _lastChargeLevel = level;
      if (!_chargeController.isClosed) {
        _chargeController.add(level);
      }
    });
    return state;
  }

  Future<void> stopMic() async {
    await _micSub?.cancel();
    _micSub = null;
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
    await stopMic();
    await _micService.dispose();
    await _punchController.close();
    await _guardController.close();
    await _chargeController.close();
    await _debugController.close();
  }
}
