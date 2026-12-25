import 'dart:math' as math;

import 'package:airbrawl/core/config/roar_blast_config.dart';
import 'package:airbrawl/core/config/sensor_config.dart';
import 'package:airbrawl/features/sensors/sensor_models.dart';

/// Classified microphone input type detected by [MicLevelProcessor].
enum MicInputKind { none, voice, blow }

/// Pure Dart microphone loudness normalizer with fast-attack / slow-release
/// smoothing, ambient calibration, blow calibration, and charge-window stats.
class MicLevelProcessor {
  MicLevelProcessor({
    double ambient = 0.0,
    double blowMax = 0.0,
    ChargeMethod chargeMethod = ChargeMethod.scream,
  }) : _ambient = _clampUnit(ambient),
       _blowMax = _clampUnit(blowMax),
       // ignore: prefer_initializing_formals
       _chargeMethod = chargeMethod;

  double _ambient;
  double _blowMax;
  ChargeMethod _chargeMethod;
  double _smoothed = 0.0;

  // Adaptive dBFS + dual-feature (voice / air-blow) diagnostics
  double _lastRawRms = 0.0;
  double _lastDbfs = -90.0;
  double _lastZcr = 0.0;
  double _lastCrestFactor = 1.0;
  double _lastVoiceLevel = 0.0;
  double _lastBlowLevel = 0.0;
  MicInputKind _detectedKind = MicInputKind.none;
  double _noiseFloorDbfs = SensorConfig.micDefaultNoiseFloorDbfs;
  double _lastThresholdDbfs =
      SensorConfig.micDefaultNoiseFloorDbfs + SensorConfig.micDetectionMarginDb;
  bool _aboveThreshold = false;
  bool _autoCalibrating = false;
  int? _autoCalibEndMs;
  final List<double> _autoCalibSamplesDbfs = <double>[];
  final List<double> _rollingFloorDbfs = <double>[];

  // Charge window tracking
  bool _charging = false;
  double _chargePeak = 0.0;
  double _chargeSum = 0.0;
  int _chargeCount = 0;

  double get ambient => _ambient;
  double get blowMax => _blowMax;
  ChargeMethod get chargeMethod => _chargeMethod;
  double get level => _smoothed;
  double get lastRawRms => _lastRawRms;
  double get lastDbfs => _lastDbfs;
  double get lastZcr => _lastZcr;
  double get lastCrestFactor => _lastCrestFactor;
  double get lastVoiceLevel => _lastVoiceLevel;
  double get lastBlowLevel => _lastBlowLevel;
  MicInputKind get detectedKind => _detectedKind;
  double get noiseFloorDbfs => _noiseFloorDbfs;
  double get detectionThresholdDbfs => _lastThresholdDbfs;
  bool get isAutoCalibrating => _autoCalibrating;
  bool get isAboveThreshold => _aboveThreshold;
  double get chargePeak => _chargePeak;
  double get chargeAverage =>
      _chargeCount == 0 ? 0.0 : _chargeSum / _chargeCount;

  /// Combined charge power (0..1): 0.6 * peak + 0.4 * average.
  double get chargePower =>
      (RoarBlastConfig.peakWeight * _chargePeak +
              RoarBlastConfig.averageWeight * chargeAverage)
          .clamp(0.0, 1.0);

  void configure({
    double? ambient,
    double? blowMax,
    ChargeMethod? chargeMethod,
  }) {
    if (ambient != null) {
      _ambient = _clampUnit(ambient);
      if (_ambient > 0.0005) {
        _noiseFloorDbfs = linearRmsToDbfs(_ambient).clamp(
          SensorConfig.micMinNoiseFloorDbfs,
          SensorConfig.micMaxNoiseFloorDbfs,
        );
      }
    }
    if (blowMax != null) _blowMax = _clampUnit(blowMax);
    if (chargeMethod != null) _chargeMethod = chargeMethod;
  }

  /// Starts a short room-noise calibration window using a 30th-percentile floor
  /// so brief shouts or game sound bursts do not artificially raise the floor.
  void beginAutoCalibration({
    int durationMs = SensorConfig.micStartupCalibrationMs,
    int? nowMs,
  }) {
    _autoCalibrating = true;
    _autoCalibSamplesDbfs.clear();
    _autoCalibEndMs =
        (nowMs ?? DateTime.now().millisecondsSinceEpoch) +
        math.max(100, durationMs);
  }

  double get minTriggerRms => _chargeMethod == ChargeMethod.blow
      ? SensorConfig.micMinTriggerRmsBlow
      : SensorConfig.micMinTriggerRmsShout;

  /// Forces any active startup calibration to finish immediately using the
  /// collected samples (or safe fallback floor if none arrived yet).
  void finishCalibrationNow() {
    if (_autoCalibrating) {
      _finalizeAutoCalibration();
    }
  }

  /// Processes a short-window PCM frame using **independent voice/shout and
  /// air-blow detection channels**:
  /// - **Voice/Shout**: `rms >= micMinTriggerRmsShout`, `dBFS >= floor + 10.5 dB`,
  ///   low click crest factor (`< 5.2`).
  /// - **Air Blow**: `rms >= micMinTriggerRmsBlow`, `dBFS >= floor + 8.5 dB`,
  ///   elevated broadband airflow ZCR (`>= 0.14`), low click crest factor.
  double processFrameFeatures({
    required double rms,
    double zcr = 0.0,
    double crestFactor = 1.0,
    bool isLoudPlayback = false,
    int? timestampMs,
  }) {
    final current = _clampUnit(rms);
    final safeZcr = zcr.isFinite ? zcr.clamp(0.0, 1.0) : 0.0;
    final safeCrest = crestFactor.isFinite ? crestFactor.clamp(1.0, 20.0) : 1.0;
    final now = timestampMs ?? DateTime.now().millisecondsSinceEpoch;
    final currentDb = linearRmsToDbfs(current);

    _lastRawRms = current;
    _lastDbfs = currentDb;
    _lastZcr = safeZcr;
    _lastCrestFactor = safeCrest;

    final bleed = isLoudPlayback ? SensorConfig.micPlaybackBleedMarginDb : 0.0;
    final shoutFloorDb = math.max(
      linearRmsToDbfs(SensorConfig.micMinTriggerRmsShout),
      _noiseFloorDbfs + SensorConfig.micDetectionMarginDb + bleed,
    );
    final blowFloorDb = math.max(
      linearRmsToDbfs(SensorConfig.micMinTriggerRmsBlow),
      _noiseFloorDbfs + SensorConfig.micBlowMarginDb + bleed,
    );

    if (_autoCalibrating) {
      if (currentDb > -88.0) {
        _autoCalibSamplesDbfs.add(currentDb);
      }
      final endMs = _autoCalibEndMs ?? now;
      if (now >= endMs) {
        _finalizeAutoCalibration();
      }
      _lastThresholdDbfs = _chargeMethod == ChargeMethod.blow
          ? blowFloorDb
          : shoutFloorDb;
      _lastVoiceLevel = 0.0;
      _lastBlowLevel = 0.0;
      _detectedKind = MicInputKind.none;
      _aboveThreshold = false;
      _smoothed = (_smoothed * 0.6).clamp(0.0, 1.0);
      return _smoothed;
    }

    final notAClick = safeCrest <= SensorConfig.micMaxClickCrestFactor;
    final spanDb = _effectiveSpanDb(shoutFloorDb);

    // 1. Voice / shouting channel
    final voiceValid =
        notAClick &&
        current >= SensorConfig.micMinTriggerRmsShout &&
        currentDb >= shoutFloorDb;
    _lastVoiceLevel = voiceValid
        ? ((currentDb - shoutFloorDb) / spanDb).clamp(0.0, 1.0)
        : 0.0;

    // 2. Deliberate air-blow channel (broadband high-ZCR airflow noise)
    final blowValid =
        notAClick &&
        safeZcr >= SensorConfig.micBlowMinZcr &&
        current >= SensorConfig.micMinTriggerRmsBlow &&
        currentDb >= blowFloorDb;
    final blowSpanDb = math.max(10.0, spanDb - 2.0);
    _lastBlowLevel = blowValid
        ? ((currentDb - blowFloorDb) / blowSpanDb).clamp(0.0, 1.0)
        : 0.0;

    double rawTarget;
    if (_lastBlowLevel > _lastVoiceLevel && _lastBlowLevel > 0.0) {
      rawTarget = _lastBlowLevel;
      _detectedKind = MicInputKind.blow;
      _lastThresholdDbfs = blowFloorDb;
    } else if (_lastVoiceLevel > 0.0) {
      rawTarget = _lastVoiceLevel;
      _detectedKind = MicInputKind.voice;
      _lastThresholdDbfs = shoutFloorDb;
    } else {
      rawTarget = 0.0;
      _detectedKind = MicInputKind.none;
      _lastThresholdDbfs = _chargeMethod == ChargeMethod.blow
          ? blowFloorDb
          : shoutFloorDb;
    }
    _aboveThreshold = rawTarget > 0.0;

    // Update rolling 55th-percentile ambient+speaker floor ONLY when quiet & not
    // charging so active shouts/blows never raise their own threshold.
    if (!_aboveThreshold && !_charging && currentDb > -85.0) {
      _rollingFloorDbfs.add(currentDb);
      if (_rollingFloorDbfs.length > SensorConfig.micRollingFloorMaxSamples) {
        _rollingFloorDbfs.removeAt(0);
      }
      if (_rollingFloorDbfs.length >= 6) {
        final sorted = List<double>.from(_rollingFloorDbfs)..sort();
        final idx = (sorted.length * 0.55).floor().clamp(0, sorted.length - 1);
        final targetFloor = sorted[idx].clamp(
          SensorConfig.micMinNoiseFloorDbfs,
          SensorConfig.micMaxNoiseFloorDbfs,
        );
        final alpha = targetFloor > _noiseFloorDbfs
            ? SensorConfig.micAdaptiveFloorAlpha * 2.5
            : SensorConfig.micAdaptiveFloorAlpha;
        _noiseFloorDbfs =
            (_noiseFloorDbfs + (targetFloor - _noiseFloorDbfs) * alpha).clamp(
              SensorConfig.micMinNoiseFloorDbfs,
              SensorConfig.micMaxNoiseFloorDbfs,
            );
      }
    }

    final alpha = rawTarget > _smoothed
        ? SensorConfig.micAttackAlpha
        : SensorConfig.micReleaseAlpha;
    _smoothed = (_smoothed + alpha * (rawTarget - _smoothed)).clamp(0.0, 1.0);

    if (_charging) {
      if (_smoothed > _chargePeak) _chargePeak = _smoothed;
      _chargeSum += _smoothed;
      _chargeCount++;
    }

    return _smoothed;
  }

  /// Computes a calibrated adaptive dBFS loudness level (`0..1`) from RMS only.
  double processAdaptiveRms(
    double rawRms, {
    bool isLoudPlayback = false,
    int? timestampMs,
  }) => processFrameFeatures(
    rms: rawRms,
    zcr: 0.0,
    crestFactor: 1.8,
    isLoudPlayback: isLoudPlayback,
    timestampMs: timestampMs,
  );

  void _finalizeAutoCalibration() {
    _autoCalibrating = false;
    _autoCalibEndMs = null;
    if (_autoCalibSamplesDbfs.length >= 3) {
      _autoCalibSamplesDbfs.sort();
      final idx = (_autoCalibSamplesDbfs.length * 0.55).floor().clamp(
        0,
        _autoCalibSamplesDbfs.length - 1,
      );
      _noiseFloorDbfs = _autoCalibSamplesDbfs[idx].clamp(
        SensorConfig.micMinNoiseFloorDbfs,
        SensorConfig.micMaxNoiseFloorDbfs,
      );
      _rollingFloorDbfs
        ..clear()
        ..addAll(_autoCalibSamplesDbfs);
      _ambient = math
          .pow(10.0, _noiseFloorDbfs / 20.0)
          .toDouble()
          .clamp(0.0, 1.0);
    }
    _autoCalibSamplesDbfs.clear();
  }

  double _effectiveSpanDb(double thresholdDb) {
    if (_blowMax > 0.02) {
      final maxDb = linearRmsToDbfs(_blowMax);
      final calibratedSpan = maxDb - thresholdDb;
      if (calibratedSpan >= 8.0) {
        return calibratedSpan.clamp(10.0, 26.0);
      }
    }
    return SensorConfig.micDynamicSpanDb;
  }

  /// Processes one raw linear RMS sample (0..1) and returns smoothed level (0..1).
  double processRawRms(double rawRms) {
    final current = _clampUnit(rawRms);
    final range = _effectiveRange();
    final gated = current - _ambient - SensorConfig.micNoiseGate;
    final target = (gated / range).clamp(0.0, 1.0);

    final alpha = target > _smoothed
        ? SensorConfig.micAttackAlpha
        : SensorConfig.micReleaseAlpha;
    _smoothed = (_smoothed + alpha * (target - _smoothed)).clamp(0.0, 1.0);

    if (_charging) {
      if (_smoothed > _chargePeak) _chargePeak = _smoothed;
      _chargeSum += _smoothed;
      _chargeCount++;
    }

    return _smoothed;
  }

  /// Starts tracking peak and average loudness for a ROAR BLAST charge window.
  void startChargeWindow() {
    _charging = true;
    _chargePeak = 0.0;
    _chargeSum = 0.0;
    _chargeCount = 0;
  }

  /// Ends the charge window and returns combined power (0..1).
  double endChargeWindow() {
    _charging = false;
    return chargePower;
  }

  void reset() {
    _smoothed = 0.0;
    _charging = false;
    _chargePeak = 0.0;
    _chargeSum = 0.0;
    _chargeCount = 0;
  }

  /// Computes mean ambient RMS from a calibration sample buffer.
  static double computeAmbient(List<double> samples) {
    if (samples.isEmpty) return 0.0;
    double sum = 0.0;
    int count = 0;
    for (final s in samples) {
      if (s.isFinite && s >= 0.0) {
        sum += s.clamp(0.0, 1.0);
        count++;
      }
    }
    return count == 0 ? 0.0 : (sum / count).clamp(0.0, 1.0);
  }

  /// Computes representative blow max (90th percentile to reject clicks).
  static double computeBlowMax(List<double> samples) {
    final clean = <double>[
      for (final s in samples)
        if (s.isFinite && s >= 0.0) s.clamp(0.0, 1.0),
    ];
    if (clean.isEmpty) return 0.0;
    clean.sort();
    final idx = math.min(clean.length - 1, (clean.length * 0.9).floor());
    return clean[idx];
  }

  double _effectiveRange() {
    if (_chargeMethod == ChargeMethod.blow) {
      if (_blowMax > _ambient + SensorConfig.micNoiseGate) {
        return math.max(
          SensorConfig.micMinRange,
          _blowMax - _ambient - SensorConfig.micNoiseGate,
        );
      }
      return SensorConfig.micBlowDefaultRange;
    }
    return SensorConfig.micScreamRange;
  }

  /// Converts linear RMS (`0..1`) into decibels full scale (`-90..0 dBFS`).
  static double linearRmsToDbfs(double rms) {
    if (!rms.isFinite || rms <= 0.0000316227766) return -90.0;
    return (20.0 * math.log(rms.clamp(0.0000316227766, 1.0)) / math.ln10).clamp(
      -90.0,
      0.0,
    );
  }

  /// Maps raw dBFS loudness into `0..1` using:
  /// `floor = ambientDb + 6 dB`, `ceiling = calibratedMaxDb` (or `floor + 30 dB`).
  static double dbfsToNormalizedLevel({
    required double currentDb,
    required double ambientDb,
    double? calibratedMaxDb,
  }) {
    final floorDb = ambientDb + 6.0;
    final ceilingDb =
        (calibratedMaxDb != null && calibratedMaxDb > floorDb + 6.0)
        ? calibratedMaxDb
        : (floorDb + 30.0);
    return ((currentDb - floorDb) / (ceilingDb - floorDb)).clamp(0.0, 1.0);
  }

  static double _clampUnit(double value) {
    if (!value.isFinite) return 0.0;
    return value.clamp(0.0, 1.0);
  }
}

/// Output transition from [RoarMicTrigger].
enum RoarMicEvent { none, start, release }

/// Pure Dart debounced state machine that converts live mic loudness (`0..1`)
/// into intentional ROAR BLAST start/release events without letting room noise
/// or brief clicks trigger the super move.
class RoarMicTrigger {
  int? _aboveSinceMs;
  int? _quietSinceMs;
  bool _heardShoutInCharge = false;

  void reset() {
    _aboveSinceMs = null;
    _quietSinceMs = null;
    _heardShoutInCharge = false;
  }

  RoarMicEvent update({
    required double level,
    required double rawRms,
    required double minTriggerRms,
    required bool isSuperReady,
    required bool isCharging,
    required int timestampMs,
    bool canAutoArm = true,
  }) {
    final clamped = level.isFinite ? level.clamp(0.0, 1.0) : 0.0;
    final safeRms = rawRms.isFinite ? rawRms.clamp(0.0, 1.0) : 0.0;

    if (!isCharging) {
      _quietSinceMs = null;
      _heardShoutInCharge = false;
      if (!isSuperReady || !canAutoArm) {
        _aboveSinceMs = null;
        return RoarMicEvent.none;
      }
      final aboveDualGate =
          clamped >= SensorConfig.micRoarTriggerLevel &&
          safeRms >= minTriggerRms;
      if (aboveDualGate) {
        _aboveSinceMs ??= timestampMs;
        if (timestampMs - _aboveSinceMs! >= SensorConfig.micRoarTriggerHoldMs) {
          _aboveSinceMs = null;
          _heardShoutInCharge = true;
          return RoarMicEvent.start;
        }
      } else {
        _aboveSinceMs = null;
      }
      return RoarMicEvent.none;
    }

    // Active charging window
    _aboveSinceMs = null;
    if (clamped >= SensorConfig.micRoarTriggerLevel) {
      _heardShoutInCharge = true;
      _quietSinceMs = null;
      return RoarMicEvent.none;
    }

    final quietCutoff =
        SensorConfig.micRoarTriggerLevel * SensorConfig.micRoarQuietFactor;
    if (_heardShoutInCharge && clamped < quietCutoff) {
      _quietSinceMs ??= timestampMs;
      if (timestampMs - _quietSinceMs! >= SensorConfig.micRoarReleaseQuietMs) {
        reset();
        return RoarMicEvent.release;
      }
    } else {
      _quietSinceMs = null;
    }
    return RoarMicEvent.none;
  }
}
