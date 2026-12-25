import 'package:airbrawl/core/config/combat_config.dart';
import 'package:airbrawl/features/engine/core/engine_models.dart';
// Serverpod's Flutter packages still build on package:flutter/material.dart.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

/// Archetype identity for visual fighter skins.
enum FighterArchetype { blaze, voltage }

/// Complete mascot pose set (includes `taunt` for Home/round start and
/// result poses for Victory/Defeat screens & `/dev/gallery`).
enum VisualPose {
  idle,
  run,
  taunt,
  windup,
  straight,
  cross,
  hook,
  uppercut,
  guard,
  hurt,
  fizzle,
  charge,
  release,
  ko,
  victory,
  defeat,
}

/// Eye expression set for chibi mascot fighters.
enum EyeShape { normal, blink, angry, squint, wide, x, happy }

/// Mouth expression set for chibi mascot fighters.
enum MouthShape { smile, grit, shout, ouch, smirk }

/// Parameters passed to a [FighterSkin] each frame.
class FighterDrawContext {
  const FighterDrawContext({
    required this.canvas,
    required this.feetCenter,
    required this.scale,
    required this.facing,
    required this.archetype,
    required this.pose,
    required this.timeSec,
    this.chargeLevel = 0.0,
    this.poseProgress = 0.0,
    this.isActiveStrike = false,
    this.reduceEffects = false,
    this.eyeOverride,
    this.mouthOverride,
  });

  final Canvas canvas;

  /// Ground-contact center point `(x, floorY)`.
  final Offset feetCenter;

  /// Total fighter reference height `H` in logical pixels.
  final double scale;

  /// `+1.0` facing right (BLAZE), `-1.0` facing left (VOLTAGE).
  final double facing;

  final FighterArchetype archetype;
  final VisualPose pose;
  final double timeSec;
  final double chargeLevel;
  final double poseProgress;

  /// `true` only during the high-speed active strike frames (`punchActive`).
  final bool isActiveStrike;
  final bool reduceEffects;

  /// Optional overrides used by `/dev/gallery` to preview every expression.
  final EyeShape? eyeOverride;
  final MouthShape? mouthOverride;
}

/// Pluggable fighter renderer interface (swap in [SpriteFighterSkin] PNGs later
/// without touching the fight engine or HUD).
abstract class FighterSkin {
  void paintFighter(FighterDrawContext ctx);

  /// Draws a bold chibi face portrait for HUD badges.
  void paintPortrait({
    required Canvas canvas,
    required Rect rect,
    required FighterArchetype archetype,
    required bool hurt,
  });
}

/// Maps simulation [FighterState] into normalized pose progress (`0.0..1.0`)
/// running **FORWARD** (`0.0` on pose entry → `1.0` on pose completion).
double resolvePoseProgress(FighterState fighter) {
  if (fighter.pose == FighterPose.idle ||
      fighter.pose == FighterPose.guard ||
      fighter.pose == FighterPose.charging) {
    return 0.0;
  }
  final total = fighter.poseDurationTicks > 0
      ? fighter.poseDurationTicks
      : switch (fighter.pose) {
          FighterPose.windup => switch (fighter.activePunch) {
            PunchKind.hook => CombatConfig.hookWindupTicks,
            PunchKind.uppercut => CombatConfig.uppercutWindupTicks,
            _ => CombatConfig.straightWindupTicks,
          },
          FighterPose.punchActive => 3,
          FighterPose.recovery => switch (fighter.activePunch) {
            PunchKind.hook => CombatConfig.hookRecoveryTicks,
            PunchKind.uppercut => CombatConfig.uppercutRecoveryTicks,
            _ => CombatConfig.straightRecoveryTicks,
          },
          FighterPose.hurt => CombatConfig.hurtStunTicks,
          FighterPose.fizzle => CombatConfig.fizzleTicks,
          FighterPose.ko => 36,
          FighterPose.blasting => 24,
          _ => 1,
        };
  // `poseTicks` counts DOWN in FightEngine — invert so progress runs 0.0 → 1.0!
  return ((total - fighter.poseTicks) / total).clamp(0.0, 1.0);
}

/// Maps simulation [FighterState] into a [VisualPose].
VisualPose resolveVisualPose({
  required FighterState fighter,
  required MatchState matchState,
}) {
  if (matchState.phase == MatchPhase.intro) {
    return VisualPose.taunt;
  }
  if (matchState.phase == MatchPhase.matchOver &&
      matchState.winnerSide != null) {
    return matchState.winnerSide == fighter.side
        ? VisualPose.victory
        : (fighter.pose == FighterPose.ko ? VisualPose.ko : VisualPose.defeat);
  }
  switch (fighter.pose) {
    case FighterPose.idle:
      return fighter.lungeOffset > 0.14 ? VisualPose.run : VisualPose.idle;
    case FighterPose.windup:
      return VisualPose.windup;
    case FighterPose.punchActive:
    case FighterPose.recovery:
      return switch (fighter.activePunch) {
        PunchKind.hook => VisualPose.hook,
        PunchKind.uppercut => VisualPose.uppercut,
        _ => fighter.comboCount.isOdd ? VisualPose.cross : VisualPose.straight,
      };
    case FighterPose.guard:
      return VisualPose.guard;
    case FighterPose.hurt:
      return VisualPose.hurt;
    case FighterPose.fizzle:
      return VisualPose.fizzle;
    case FighterPose.charging:
      return VisualPose.charge;
    case FighterPose.blasting:
      return VisualPose.release;
    case FighterPose.ko:
      return VisualPose.ko;
  }
}
