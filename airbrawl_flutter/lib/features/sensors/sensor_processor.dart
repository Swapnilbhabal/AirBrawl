import 'dart:math' as math;

import 'package:airbrawl/core/config/sensor_config.dart';
import 'package:airbrawl/features/sensors/sensor_models.dart';

/// Output from processing a single accelerometer sample.
class SensorStepResult {
  const SensorStepResult({
    required this.debugSample,
    this.punch,
    this.guardChanged,
  });

  final SensorDebugSample debugSample;
  final PunchEvent? punch;
  final GuardChanged? guardChanged;
}

/// Pure Dart signal processor converting `userAccelerometer` samples into
/// punch events, guard transitions, and debug snapshots.
class SensorProcessor {
  SensorProcessor({
    CalibrationData calibration = const CalibrationData(),
    // ignore: prefer_initializing_formals
  }) : _calibration = calibration;

  CalibrationData _calibration;

  double _smoothedMag = 0.0;
  double? _prevSmoothedMag;
  int? _prevTimestampMs;

  // Punch peak-window state
  bool _inSpike = false;
  int _spikeStartMs = 0;
  double _peakMag = 0.0;
  Vec3 _peakDir = Vec3.zero;
  int _lastPunchMs = -SensorConfig.punchRefractoryMs * 2;

  // Guard state
  bool _isGuardOn = false;
  int? _stillSinceMs;

  CalibrationData get calibration => _calibration;
  bool get isGuardOn => _isGuardOn;

  void updateCalibration(CalibrationData calibration) {
    _calibration = calibration;
  }

  void reset() {
    _smoothedMag = 0.0;
    _prevSmoothedMag = null;
    _prevTimestampMs = null;
    _inSpike = false;
    _spikeStartMs = 0;
    _peakMag = 0.0;
    _peakDir = Vec3.zero;
    _lastPunchMs = -SensorConfig.punchRefractoryMs * 2;
    _isGuardOn = false;
    _stillSinceMs = null;
  }

  /// Processes one gravity-free acceleration sample `(x, y, z)` at [timestampMs].
  SensorStepResult processSample({
    required double x,
    required double y,
    required double z,
    required int timestampMs,
    double micLevel = 0.0,
  }) {
    final safeX = x.isFinite ? x : 0.0;
    final safeY = y.isFinite ? y : 0.0;
    final safeZ = z.isFinite ? z : 0.0;
    final rawVec = Vec3(safeX, safeY, safeZ);
    final rawMag = rawVec.magnitude;

    // EMA smoothing
    if (_prevSmoothedMag == null) {
      _smoothedMag = rawMag;
    } else {
      _smoothedMag =
          SensorConfig.magnitudeEmaAlpha * rawMag +
          (1.0 - SensorConfig.magnitudeEmaAlpha) * _smoothedMag;
    }

    // Jerk calculation (m/s^3)
    double jerk = 0.0;
    final prevTs = _prevTimestampMs;
    final prevMag = _prevSmoothedMag;
    if (prevTs != null && prevMag != null) {
      final dtSeconds = math.max(0.004, (timestampMs - prevTs) / 1000.0);
      jerk = (_smoothedMag - prevMag).abs() / dtSeconds;
    }
    _prevSmoothedMag = _smoothedMag;
    _prevTimestampMs = timestampMs;

    final threshold = _calibration.effectivePunchThreshold;
    final minFlickMs = _calibration.commuteMode
        ? SensorConfig.commuteMinFlickMs
        : SensorConfig.normalMinFlickMs;

    PunchEvent? emittedPunch;

    // 1. Punch detection with peak window + refractory period
    final inRefractory =
        (timestampMs - _lastPunchMs) < SensorConfig.punchRefractoryMs;

    if (!inRefractory) {
      if (!_inSpike) {
        if (rawMag >= threshold) {
          _inSpike = true;
          _spikeStartMs = timestampMs;
          _peakMag = rawMag;
          _peakDir = rawVec.normalized();
        }
      } else {
        if (rawMag > _peakMag) {
          _peakMag = rawMag;
          _peakDir = rawVec.normalized();
        }

        final elapsedMs = timestampMs - _spikeStartMs;
        final droppedBelow = rawMag < threshold * 0.8;

        if (elapsedMs >= SensorConfig.punchPeakWindowMs ||
            (droppedBelow && elapsedMs >= minFlickMs)) {
          if (elapsedMs >= minFlickMs || _peakMag >= threshold * 1.25) {
            emittedPunch = PunchEvent(
              kind: classifyKind(_peakDir),
              tier: classifyTier(_peakMag),
              peak: _peakMag,
              direction: _peakDir,
              timestampMs: timestampMs,
            );
            _lastPunchMs = timestampMs;
          }
          _inSpike = false;
          _peakMag = 0.0;
          _peakDir = Vec3.zero;
        }
      }
    } else {
      // Clear pending spike while cooling down from the last punch.
      _inSpike = false;
    }

    // 2. Guard state: still (low jerk) for guardHoldMs -> ON; spike -> OFF
    GuardChanged? guardChanged;
    final isSpikeForGuard =
        rawMag >= threshold * SensorConfig.guardBreakSpikeFactor ||
        emittedPunch != null;

    if (isSpikeForGuard) {
      _stillSinceMs = null;
      if (_isGuardOn) {
        _isGuardOn = false;
        guardChanged = GuardChanged(on: false, timestampMs: timestampMs);
      }
    } else if (jerk <= _calibration.effectiveGuardJerkThreshold) {
      _stillSinceMs ??= timestampMs;
      if (!_isGuardOn &&
          (timestampMs - _stillSinceMs!) >= SensorConfig.guardHoldMs) {
        _isGuardOn = true;
        guardChanged = GuardChanged(on: true, timestampMs: timestampMs);
      }
    } else {
      _stillSinceMs = null;
      if (_isGuardOn) {
        _isGuardOn = false;
        guardChanged = GuardChanged(on: false, timestampMs: timestampMs);
      }
    }

    final debug = SensorDebugSample(
      timestampMs: timestampMs,
      x: safeX,
      y: safeY,
      z: safeZ,
      magnitude: rawMag,
      smoothedMagnitude: _smoothedMag,
      jerk: jerk,
      threshold: threshold,
      isGuardOn: _isGuardOn,
      isCommuteMode: _calibration.commuteMode,
      micLevel: micLevel.isFinite ? micLevel.clamp(0.0, 1.0) : 0.0,
    );

    return SensorStepResult(
      debugSample: debug,
      punch: emittedPunch,
      guardChanged: guardChanged,
    );
  }

  /// Classifies punch intensity tier from peak acceleration magnitude.
  PunchTier classifyTier(double peakMagnitude) {
    final safePeak = peakMagnitude.isFinite ? peakMagnitude : 0.0;
    final clampedSensitivity = _calibration.sensitivity.clamp(
      SensorConfig.minSensitivity,
      SensorConfig.maxSensitivity,
    );
    final scaled = safePeak * clampedSensitivity;
    if (scaled >= SensorConfig.tierHeavyPeak) return PunchTier.heavy;
    if (scaled >= SensorConfig.tierMediumPeak) return PunchTier.medium;
    return PunchTier.light;
  }

  /// Classifies punch kind using cosine similarity against calibrated templates,
  /// falling back to dominant-axis heuristic when uncalibrated or low similarity.
  PunchKind classifyKind(Vec3 direction) {
    final normalized = direction.normalized();
    if (normalized.magnitude < 1e-6) return PunchKind.straight;

    final templates = _calibration.punchTemplates;
    if (templates.isNotEmpty) {
      PunchKind? bestKind;
      double bestSim = -2.0;
      for (final entry in templates.entries) {
        final sim = normalized.cosineSimilarity(entry.value);
        if (sim > bestSim) {
          bestSim = sim;
          bestKind = entry.key;
        }
      }
      if (bestKind != null && bestSim >= SensorConfig.minTemplateSimilarity) {
        return bestKind;
      }
    }

    return classifyKindByDominantAxis(normalized);
  }

  /// Fallback classification when no calibrated templates exist.
  /// - Lateral X-axis dominant -> hook
  /// - Vertical Y-axis dominant -> uppercut
  /// - Forward Z-axis dominant -> straight
  static PunchKind classifyKindByDominantAxis(Vec3 direction) {
    final ax = direction.x.abs();
    final ay = direction.y.abs();
    final az = direction.z.abs();
    if (ay >= ax && ay >= az) return PunchKind.uppercut;
    if (ax >= ay && ax >= az) return PunchKind.hook;
    return PunchKind.straight;
  }

  /// Computes root-mean-square magnitude from baseline noise calibration samples.
  static double computeNoiseRms(List<double> magnitudes) {
    if (magnitudes.isEmpty) return 0.0;
    double sumSq = 0.0;
    int count = 0;
    for (final m in magnitudes) {
      if (m.isFinite && m >= 0.0) {
        sumSq += m * m;
        count++;
      }
    }
    if (count == 0) return 0.0;
    return math.sqrt(sumSq / count);
  }

  /// Computes normalized mean direction vector from calibration punch reps.
  static Vec3 computeTemplateMean(List<Vec3> directions) {
    if (directions.isEmpty) return Vec3.zero;
    Vec3 sum = Vec3.zero;
    int count = 0;
    for (final d in directions) {
      final n = d.normalized();
      if (n.magnitude > 1e-6) {
        sum = sum + n;
        count++;
      }
    }
    if (count == 0) return Vec3.zero;
    return (sum / count.toDouble()).normalized();
  }
}
