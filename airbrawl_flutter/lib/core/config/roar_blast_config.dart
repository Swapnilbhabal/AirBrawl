/// Tunable constants for the ROAR BLAST beam super move.
class RoarBlastConfig {
  const RoarBlastConfig._();

  static const int chargeWindowMs = 3000;
  static const int chargeWindowTicks = 180; // 3 s at 60 Hz
  static const int beamDurationTicks = 36; // ~0.6 s at 60 Hz

  /// Power formula weights: power = clamp(peakWeight * peak + avgWeight * avg + crowdBonus, 0, 1).
  static const double peakWeight = 0.6;
  static const double averageWeight = 0.4;
  static const double maxCrowdBonus = 0.3;

  /// Tier thresholds.
  static const double strongThreshold = 0.33;
  static const double megaThreshold = 0.66;

  /// Damage range mapped linearly from power (0..1).
  static const double minDamage = 25.0;
  static const double maxDamage = 60.0;

  /// Decay applied to visual charge orb when player stops shouting.
  static const double orbDecayPerSecond = 0.45;
}
