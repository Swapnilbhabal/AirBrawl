import 'dart:math' as math;

import 'package:airbrawl/core/config/sensor_config.dart';

/// Supported punch styles detected from phone flicks or manual fallbacks.
enum PunchKind { straight, hook, uppercut }

/// Punch intensity tier derived from peak acceleration magnitude.
enum PunchTier { light, medium, heavy }

/// Microphone/fallback charge mode for ROAR BLAST.
enum ChargeMethod { scream, blow, holdButton }

/// Active input scheme — strictly ONE may be active at a time during a fight.
enum ControlScheme { touch, motion, keyboard }

/// Lightweight immutable 3D vector for sensor processing (pure Dart).
class Vec3 {
  const Vec3(this.x, this.y, this.z);

  final double x;
  final double y;
  final double z;

  static const Vec3 zero = Vec3(0, 0, 0);

  double get magnitude => math.sqrt(x * x + y * y + z * z);

  Vec3 normalized() {
    final mag = magnitude;
    if (mag < 1e-6 || mag.isNaN || mag.isInfinite) {
      return zero;
    }
    return Vec3(x / mag, y / mag, z / mag);
  }

  double dot(Vec3 other) => x * other.x + y * other.y + z * other.z;

  double cosineSimilarity(Vec3 other) {
    final a = normalized();
    final b = other.normalized();
    if (a.magnitude < 1e-6 || b.magnitude < 1e-6) {
      return -1.0;
    }
    return a.dot(b).clamp(-1.0, 1.0);
  }

  Vec3 operator +(Vec3 other) => Vec3(x + other.x, y + other.y, z + other.z);

  Vec3 operator /(double scalar) =>
      scalar.abs() < 1e-6 ? zero : Vec3(x / scalar, y / scalar, z / scalar);

  Map<String, double> toJson() => <String, double>{'x': x, 'y': y, 'z': z};

  static Vec3? fromJson(Object? json) {
    if (json is! Map<Object?, Object?>) return null;
    final x = _asFiniteDouble(json['x']);
    final y = _asFiniteDouble(json['y']);
    final z = _asFiniteDouble(json['z']);
    if (x == null || y == null || z == null) return null;
    return Vec3(x, y, z);
  }
}

/// Emitted whenever a punch flick (or manual fallback) is detected.
class PunchEvent {
  const PunchEvent({
    required this.kind,
    required this.tier,
    required this.peak,
    required this.direction,
    required this.timestampMs,
    this.isManual = false,
  });

  final PunchKind kind;
  final PunchTier tier;
  final double peak;
  final Vec3 direction;
  final int timestampMs;
  final bool isManual;
}

/// Emitted when guard state transitions between ON and OFF.
class GuardChanged {
  const GuardChanged({
    required this.on,
    required this.timestampMs,
  });

  final bool on;
  final int timestampMs;
}

/// Raw snapshot emitted for the live Sensor Debug Overlay.
class SensorDebugSample {
  const SensorDebugSample({
    required this.timestampMs,
    required this.x,
    required this.y,
    required this.z,
    required this.magnitude,
    required this.smoothedMagnitude,
    required this.jerk,
    required this.threshold,
    required this.isGuardOn,
    required this.isCommuteMode,
    required this.micLevel,
  });

  final int timestampMs;
  final double x;
  final double y;
  final double z;
  final double magnitude;
  final double smoothedMagnitude;
  final double jerk;
  final double threshold;
  final bool isGuardOn;
  final bool isCommuteMode;
  final double micLevel;
}

/// Persisted user calibration and sensor preferences (no raw recordings stored).
class CalibrationData {
  const CalibrationData({
    this.noiseBaselineRms = 0.0,
    this.commuteMode = false,
    this.sensitivity = SensorConfig.defaultSensitivity,
    this.punchTemplates = const <PunchKind, Vec3>{},
    this.micAmbient = 0.0,
    this.micBlowMax = 0.0,
    this.chargeMethod = ChargeMethod.scream,
    this.controlScheme,
    this.nickname = 'Fighter',
    this.reduceEffects = false,
  });

  final double noiseBaselineRms;
  final bool commuteMode;
  final double sensitivity;
  final Map<PunchKind, Vec3> punchTemplates;
  final double micAmbient;
  final double micBlowMax;
  final ChargeMethod chargeMethod;
  final ControlScheme? controlScheme;
  final String nickname;
  final bool reduceEffects;

  bool get hasPunchTemplates =>
      punchTemplates.containsKey(PunchKind.straight) &&
      punchTemplates.containsKey(PunchKind.hook) &&
      punchTemplates.containsKey(PunchKind.uppercut);

  double get effectivePunchThreshold {
    final floor = commuteMode
        ? SensorConfig.commuteFloorThreshold
        : SensorConfig.punchFloorThreshold;
    final multiplier = commuteMode
        ? SensorConfig.commuteNoiseMultiplier
        : SensorConfig.noiseMultiplier;
    final baseline = math.max(
      0.0,
      noiseBaselineRms.isFinite ? noiseBaselineRms : 0.0,
    );
    final rawThreshold = math.max(floor, baseline * multiplier);
    final clampedSensitivity = sensitivity.isFinite
        ? sensitivity.clamp(
            SensorConfig.minSensitivity,
            SensorConfig.maxSensitivity,
          )
        : SensorConfig.defaultSensitivity;
    // Higher sensitivity lowers the threshold slightly.
    return math.max(floor * 0.6, rawThreshold / clampedSensitivity);
  }

  double get effectiveGuardJerkThreshold => commuteMode
      ? SensorConfig.commuteGuardJerkThreshold
      : SensorConfig.guardJerkThreshold;

  CalibrationData copyWith({
    double? noiseBaselineRms,
    bool? commuteMode,
    double? sensitivity,
    Map<PunchKind, Vec3>? punchTemplates,
    double? micAmbient,
    double? micBlowMax,
    ChargeMethod? chargeMethod,
    ControlScheme? controlScheme,
    String? nickname,
    bool? reduceEffects,
  }) {
    return CalibrationData(
      noiseBaselineRms: noiseBaselineRms ?? this.noiseBaselineRms,
      commuteMode: commuteMode ?? this.commuteMode,
      sensitivity: sensitivity ?? this.sensitivity,
      punchTemplates: punchTemplates ?? this.punchTemplates,
      micAmbient: micAmbient ?? this.micAmbient,
      micBlowMax: micBlowMax ?? this.micBlowMax,
      chargeMethod: chargeMethod ?? this.chargeMethod,
      controlScheme: controlScheme ?? this.controlScheme,
      nickname: nickname ?? this.nickname,
      reduceEffects: reduceEffects ?? this.reduceEffects,
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
    'noiseBaselineRms': noiseBaselineRms,
    'commuteMode': commuteMode,
    'sensitivity': sensitivity,
    'punchTemplates': <String, Object?>{
      for (final entry in punchTemplates.entries)
        entry.key.name: entry.value.toJson(),
    },
    'micAmbient': micAmbient,
    'micBlowMax': micBlowMax,
    'chargeMethod': chargeMethod.name,
    if (controlScheme != null) 'controlScheme': controlScheme!.name,
    'nickname': nickname,
    'reduceEffects': reduceEffects,
  };

  static CalibrationData fromJson(Map<String, Object?> json) {
    final templates = <PunchKind, Vec3>{};
    final rawTemplates = json['punchTemplates'];
    if (rawTemplates is Map<Object?, Object?>) {
      for (final kind in PunchKind.values) {
        final vec = Vec3.fromJson(rawTemplates[kind.name]);
        if (vec != null && vec.magnitude > 1e-6) {
          templates[kind] = vec.normalized();
        }
      }
    }

    final methodName = json['chargeMethod'];
    ChargeMethod method = ChargeMethod.scream;
    for (final candidate in ChargeMethod.values) {
      if (candidate.name == methodName) {
        method = candidate;
        break;
      }
    }

    ControlScheme? scheme;
    final rawScheme = json['controlScheme'];
    for (final candidate in ControlScheme.values) {
      if (candidate.name == rawScheme) {
        scheme = candidate;
        break;
      }
    }

    final rawNickname = json['nickname'];
    final nickname = rawNickname is String && rawNickname.trim().isNotEmpty
        ? rawNickname.trim().substring(
            0,
            math.min(20, rawNickname.trim().length),
          )
        : 'Fighter';

    return CalibrationData(
      noiseBaselineRms: math.max(
        0.0,
        _asFiniteDouble(json['noiseBaselineRms']) ?? 0.0,
      ),
      commuteMode: json['commuteMode'] == true,
      sensitivity:
          (_asFiniteDouble(json['sensitivity']) ??
                  SensorConfig.defaultSensitivity)
              .clamp(SensorConfig.minSensitivity, SensorConfig.maxSensitivity),
      punchTemplates: templates,
      micAmbient: (_asFiniteDouble(json['micAmbient']) ?? 0.0).clamp(0.0, 1.0),
      micBlowMax: (_asFiniteDouble(json['micBlowMax']) ?? 0.0).clamp(0.0, 1.0),
      chargeMethod: method,
      controlScheme: scheme,
      nickname: nickname,
      reduceEffects: json['reduceEffects'] == true,
    );
  }
}

double? _asFiniteDouble(Object? value) {
  if (value is num) {
    final d = value.toDouble();
    return d.isFinite ? d : null;
  }
  return null;
}
