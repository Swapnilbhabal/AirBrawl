/// Tunable rules and frame-data constants for the 60 Hz boxing fight engine.
class CombatConfig {
  const CombatConfig._();

  static const int tickRateHz = 60;
  static const double fixedDtSeconds = 1.0 / tickRateHz;

  static const double maxHealth = 100.0;
  static const double maxStamina = 100.0;
  static const double maxSuperMeter = 100.0;

  static const int roundsToWin = 2; // Best of 3
  static const int roundDurationSeconds = 40;

  // Punch frame data (windup / active / recovery in ticks at 60 Hz)
  static const int straightWindupTicks = 4;
  static const int straightActiveTicks = 3;
  static const int straightRecoveryTicks = 10;

  static const int hookWindupTicks = 7;
  static const int hookActiveTicks = 3;
  static const int hookRecoveryTicks = 14;

  static const int uppercutWindupTicks = 10;
  static const int uppercutActiveTicks = 3;
  static const int uppercutRecoveryTicks = 20;

  // Base damage
  static const double straightBaseDamage = 6.0;
  static const double hookBaseDamage = 10.0;
  static const double uppercutBaseDamage = 14.0;

  // Peak tier multipliers
  static const double tierLightMultiplier = 0.8;
  static const double tierMediumMultiplier = 1.0;
  static const double tierHeavyMultiplier = 1.3;

  // Stamina
  static const double straightStaminaCost = 6.0;
  static const double hookStaminaCost = 10.0;
  static const double uppercutStaminaCost = 15.0;
  static const double staminaRegenPerSecond = 18.0;

  // Guard & counter hits
  static const double guardBlockFraction = 0.75; // Blocks 75% (25% through)
  static const double uppercutGuardThroughFraction =
      0.50; // Uppercut pierces 50%
  static const double counterHitMultiplier = 1.5;

  // Super meter gains
  static const double superGainPerDamageDealt = 1.6;
  static const double superGainPerDamageTaken = 1.2;

  // Hit-stop / juice
  static const int hitStopTicks = 5;
  static const int hurtStunTicks = 10;
  static const int koSlowMoTicks = 90;
  static const double maxParticles = 150.0;

  // Engine version tag stored alongside ghost replays
  static const String engineVersion = '1.0.0';
}
