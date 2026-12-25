import 'dart:math' as math;

/// Authoritative server-side score calculation & validation.
///
/// Formula (from SPEC_V2 section 4):
/// `damageDealt*10 + (win ? 500 : 0) + maxChargeLevel*300 + superMovesLanded*150`
/// `+ (win ? max(0, 180 - durationSeconds)*5 : 0) - damageTaken*3`, minimum `0`.
class ScoreCalculator {
  const ScoreCalculator._();

  static const double maxDamageAllowed = 1000.0;
  static const int maxSupersAllowed = 20;
  static const int maxDurationSeconds = 600;
  static const int maxRoundsAllowed = 10;

  static int computeScore({
    required double damageDealt,
    required double damageTaken,
    required double maxChargeLevel,
    required int superMovesLanded,
    required int durationSeconds,
    required bool isWin,
  }) {
    final safeDealt = clampFinite(damageDealt, 0.0, maxDamageAllowed);
    final safeTaken = clampFinite(damageTaken, 0.0, maxDamageAllowed);
    final safeCharge = clampFinite(maxChargeLevel, 0.0, 1.0);
    final safeSupers = superMovesLanded.clamp(0, maxSupersAllowed);
    final safeDuration = durationSeconds.clamp(0, maxDurationSeconds);

    final raw =
        safeDealt * 10.0 +
        (isWin ? 500.0 : 0.0) +
        safeCharge * 300.0 +
        safeSupers * 150.0 +
        (isWin ? math.max(0, 180 - safeDuration) * 5.0 : 0.0) -
        safeTaken * 3.0;

    return math.max(0, raw.round());
  }

  /// Rejects NaN/infinity and clamps into `[min, max]`.
  static double clampFinite(double value, double min, double max) {
    if (!value.isFinite) return min;
    return value.clamp(min, max);
  }
}
