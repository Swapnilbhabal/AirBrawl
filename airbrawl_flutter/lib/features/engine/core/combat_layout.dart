import 'dart:math' as math;

import 'package:airbrawl/core/config/combat_config.dart';
import 'package:airbrawl/features/engine/core/engine_models.dart';

/// Pure-Dart screen-coordinate projection shared by [FightEngine],
/// `ArenaPainter`, `SoloFightScreen`, and `ArenaHostScreen` so fighter positions
/// and impact VFX always share the EXACT same contact coordinates.
///
/// World coordinates are expressed in fighter-height units (`H`):
/// - `x = 0.0` is the horizontal center of the boxing ring (`+right`, `-left`).
/// - `y = 0.0` is the ring floor baseline (`+up`).
class CombatLayout {
  const CombatLayout({
    required this.width,
    required this.height,
    required this.fighterH,
    required this.floorY,
    required this.centerX,
    required this.maxScreenHalfSpan,
  });

  final double width;
  final double height;
  final double fighterH;
  final double floorY;
  final double centerX;
  final double maxScreenHalfSpan;

  factory CombatLayout.forViewport({
    required double width,
    required double height,
  }) {
    final safeW = width <= 0 ? 1.0 : width;
    final safeH = height <= 0 ? 1.0 : height;
    // Scale fighters to ~55% of arena height, capped so two fighters always
    // fit cleanly side-by-side even on narrow portrait phones (360px wide).
    final rawH = (safeH * 0.55).clamp(150.0, 360.0);
    final fighterH = math.min(rawH, safeW * 0.44);
    final floorY = safeH * 0.84;
    final centerX = safeW * 0.5;
    // Keep anchors safely inside turnbuckle posts on every aspect ratio.
    final maxScreenHalfSpan = math.max(
      fighterH * 0.48,
      safeW * 0.5 - fighterH * 0.34,
    );
    return CombatLayout(
      width: safeW,
      height: safeH,
      fighterH: fighterH,
      floorY: floorY,
      centerX: centerX,
      maxScreenHalfSpan: maxScreenHalfSpan,
    );
  }

  /// Resting world X anchor for [side] (`-restHalfGap` left, `+restHalfGap` right).
  static double restPosX(FighterSide side) => side == FighterSide.left
      ? -CombatConfig.restHalfGap
      : CombatConfig.restHalfGap;

  /// Facing direction sign (`+1.0` facing right, `-1.0` facing left).
  static double facingSign(FighterSide side) =>
      side == FighterSide.left ? 1.0 : -1.0;

  /// Target center-to-center distance between attacker and defender when a
  /// punch connects (measured directly from the original 636×498 sprite PNGs).
  static double strikeDistanceFor(PunchKind kind) => switch (kind) {
    PunchKind.straight => CombatConfig.straightStrikeDistance,
    PunchKind.hook => CombatConfig.hookStrikeDistance,
    PunchKind.uppercut => CombatConfig.uppercutStrikeDistance,
  };

  /// Measured glove-tip horizontal reach from the sprite anchor (`H` units).
  static double gloveReachFor(PunchKind kind) => switch (kind) {
    PunchKind.straight => CombatConfig.straightGloveReach,
    PunchKind.hook => CombatConfig.hookGloveReach,
    PunchKind.uppercut => CombatConfig.uppercutGloveReach,
  };

  /// Normalized height above the ring floor where the punch visually contacts.
  static double contactHeightFor(PunchKind kind, {required bool isBlocked}) {
    if (isBlocked) return CombatConfig.guardContactHeight;
    return switch (kind) {
      PunchKind.straight => CombatConfig.straightContactHeight,
      PunchKind.hook => CombatConfig.hookContactHeight,
      PunchKind.uppercut => CombatConfig.uppercutContactHeight,
    };
  }

  /// Projects world X (`H` units relative to ring center) to screen X pixels.
  double screenX(double worldX) {
    final raw = worldX * fighterH;
    final clamped = raw.clamp(-maxScreenHalfSpan, maxScreenHalfSpan);
    return centerX + clamped;
  }

  /// Projects world Y (`H` units above floor) to screen Y pixels.
  double screenY(double worldY) => floorY - worldY * fighterH;
}
