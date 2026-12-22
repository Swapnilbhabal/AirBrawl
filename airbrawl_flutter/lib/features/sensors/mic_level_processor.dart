import 'dart:math' as math;

import 'package:airbrawl/core/config/roar_blast_config.dart';
import 'package:airbrawl/core/config/sensor_config.dart';
import 'package:airbrawl/features/sensors/sensor_models.dart';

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

  // Charge window tracking
  bool _charging = false;
  double _chargePeak = 0.0;
  double _chargeSum = 0.0;
  int _chargeCount = 0;

  double get ambient => _ambient;
  double get blowMax => _blowMax;
  ChargeMethod get chargeMethod => _chargeMethod;
  double get level => _smoothed;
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
    if (ambient != null) _ambient = _clampUnit(ambient);
    if (blowMax != null) _blowMax = _clampUnit(blowMax);
    if (chargeMethod != null) _chargeMethod = chargeMethod;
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

  static double _clampUnit(double value) {
    if (!value.isFinite) return 0.0;
    return value.clamp(0.0, 1.0);
  }
}
