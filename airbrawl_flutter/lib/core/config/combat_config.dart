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

  // Hit-stop / juice / flow ticks at 60 Hz
  static const int hitStopTicks = 5;
  static const int hurtStunTicks = 10;
  static const int fizzleTicks = 14;
  static const int introTicks = 75;
  static const int roundOverTicks = 110;
  static const int koSlowMoTicks = 90;
  static const int comboResetTicks = 90;
  static const double trailDecayPerSecond = 28.0;
  static const double maxParticles = 150.0;
  static const int defaultSeed = 42069;

  // World positioning & attack-range constants (normalized fighter-height H units).
  // Measured directly from the V7 HD 636x498 Blaze/Voltage sprite PNGs
  // (using each pose's planted-foot anchor & standingHeight = 460):
  //   idle front edge ≈ +0.29H, jab tip ≈ +0.50H, cross tip ≈ +0.46H,
  //   hook tip ≈ +0.34H, uppercut tip ≈ +0.26H, guard front edge ≈ +0.26H,
  //   roar thrust tip ≈ +0.56H at y ≈ 0.64H.
  static const double restHalfGap = 0.44; // Resting center distance = 0.88H
  static const double minFighterSeparation = 0.46; // Anti-overlap clamp
  static const double maxArenaHalfPos = 1.05; // Logical ring boundary clamp

  static const double straightGloveReach = 0.48;
  static const double hookGloveReach = 0.36;
  static const double uppercutGloveReach = 0.28;

  static const double straightStrikeDistance = 0.56;
  static const double hookStrikeDistance = 0.48;
  static const double uppercutStrikeDistance = 0.46;

  static const double windupBackStep = 0.06;
  static const double hitRecoilDistance = 0.14;
  static const double blastKnockbackDistance = 0.34;
  static const double positionReturnRate = 0.14;
  static const double attackAdvanceSpeed = 0.48;

  // Impact contact heights above floor (H units)
  static const double straightContactHeight = 0.62;
  static const double hookContactHeight = 0.58;
  static const double uppercutContactHeight = 0.78;
  static const double guardContactHeight = 0.52;
  static const double beamContactHeight = 0.64;

  // Legacy normalized lunge/recoil offsets (kept for compatibility)
  static const double maxLungeOffset = 0.22;
  static const double hitRecoilOffset = -0.10;
  static const double blastKnockbackOffset = -0.26;
  static const double screenShakeDecayPerSecond = 3.2;
  static const double whiteFlashDecayPerSecond = 3.8;

  // Engine version tag stored alongside rival replays
  static const String engineVersion = '1.0.0';
}
