import 'dart:math' as math;

import 'package:airbrawl/core/theme/app_theme.dart';
import 'package:airbrawl/features/engine/render/fighter_skin.dart';
// Serverpod's Flutter packages still build on package:flutter/material.dart.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

/// Color & proportion spec for a chibi / mascot boxing fighter.
class _MascotSpec {
  const _MascotSpec({
    required this.skin,
    required this.skinShadow,
    required this.skinHighlight,
    required this.shirt,
    required this.shirtShadow,
    required this.shorts,
    required this.shortsShadow,
    required this.stripe,
    required this.waistband,
    required this.glove,
    required this.gloveShadow,
    required this.gloveHighlight,
    required this.gloveCuff,
    required this.boot,
    required this.bootTrim,
    required this.hair,
    required this.hairHighlight,
    required this.blush,
    required this.rim,
    required this.sizeScale,
    required this.torsoWidthFactor,
    required this.defaultEyes,
    required this.defaultMouth,
  });

  final Color skin;
  final Color skinShadow;
  final Color skinHighlight;
  final Color shirt;
  final Color shirtShadow;
  final Color shorts;
  final Color shortsShadow;
  final Color stripe;
  final Color waistband;
  final Color glove;
  final Color gloveShadow;
  final Color gloveHighlight;
  final Color gloveCuff;
  final Color boot;
  final Color bootTrim;
  final Color hair;
  final Color hairHighlight;
  final Color blush;
  final Color rim;
  final double sizeScale;
  final double torsoWidthFactor;
  final EyeShape defaultEyes;
  final MouthShape defaultMouth;

  /// HERO "BLAZE": warm tan skin, friendly round face, tall spiky orange hair,
  /// red headband with fluttering tails, white tank w/ blue shadow, blue shorts
  /// w/ orange stripe, red gloves w/ white cuffs, blue & white boots.
  static const _MascotSpec blaze = _MascotSpec(
    skin: Color(0xFFF0B087),
    skinShadow: Color(0xFFC47E6B), // ~18% darker, shifted toward purple
    skinHighlight: Color(0xFFFFD9BF),
    shirt: Color(0xFFFFF6E5),
    shirtShadow: Color(0xFF9EB4E8), // crisp blue shadow tone on white tank
    shorts: Color(0xFF2B5BD7),
    shortsShadow: Color(0xFF1F389C),
    stripe: Color(0xFFFF7A1A),
    waistband: Color(0xFFFFF6E5),
    glove: Color(0xFFE0283C),
    gloveShadow: Color(0xFF9F1B3F),
    gloveHighlight: Color(0xFFFF8E96),
    gloveCuff: Color(0xFFFFF6E5),
    boot: Color(0xFF2B5BD7),
    bootTrim: Color(0xFFFFF6E5),
    hair: Color(0xFFFF7A1A),
    hairHighlight: Color(0xFFFFB347),
    blush: Color(0xFFFF7A8A),
    rim: Color(0xFFFFD23F),
    sizeScale: 1.0,
    torsoWidthFactor: 1.0,
    defaultEyes: EyeShape.normal,
    defaultMouth: MouthShape.smile,
  );

  /// VILLAIN "VOLTAGE": 15% larger & wider (torso 1.3x), purple skin, scar
  /// across one eyebrow, one glowing red eye, angry toothy grin, neon magenta
  /// mohawk, dark vest w/ gold lightning bolt, gold belt, gold gloves.
  static const _MascotSpec voltage = _MascotSpec(
    skin: Color(0xFF8A63D2),
    skinShadow: Color(0xFF6A47B0),
    skinHighlight: Color(0xFFB594F0),
    shirt: Color(0xFF2B1A4F),
    shirtShadow: Color(0xFF1D1038),
    shorts: Color(0xFF241445),
    shortsShadow: Color(0xFF170B30),
    stripe: Color(0xFFF5B800),
    waistband: Color(0xFFF5B800),
    glove: Color(0xFFF5B800),
    gloveShadow: Color(0xFFB8761A),
    gloveHighlight: Color(0xFFFFEA8A),
    gloveCuff: Color(0xFF2B1A4F),
    boot: Color(0xFF2B1A4F),
    bootTrim: Color(0xFFF5B800),
    hair: Color(0xFFFF3EA5),
    hairHighlight: Color(0xFFFF9BD0),
    blush: Color(0xFFD654B8),
    rim: Color(0xFF2DE2E6),
    sizeScale: 1.13,
    torsoWidthFactor: 1.30,
    defaultEyes: EyeShape.angry,
    defaultMouth: MouthShape.grit,
  );
}

/// Parameter struct for jointless chibi mascot poses (no IK!).
class _PoseParams {
  const _PoseParams({
    required this.bodyLean,
    required this.squashY,
    required this.stretchX,
    required this.headOffset,
    required this.headTilt,
    required this.leadGlove,
    required this.rearGlove,
    required this.leadScale,
    required this.rearScale,
    required this.frontShoeDx,
    required this.backShoeDx,
    required this.liftY,
    required this.eyes,
    required this.mouth,
  });

  final double bodyLean;
  final double squashY;
  final double stretchX;
  final Offset headOffset;
  final double headTilt;
  final Offset leadGlove;
  final Offset rearGlove;
  final double leadScale;
  final double rearScale;
  final double frontShoeDx;
  final double backShoeDx;
  final double liftY;
  final EyeShape eyes;
  final MouthShape mouth;
}

/// Mascot / Chibi procedural boxer rig inspired by classic arcade mascots.
///
/// Zero IK, zero visible elbows/knees/fingers/thumbs:
/// - Huge rounded bean head (~46% tall, 54% wide, center at 0.70H)
/// - Big expressive oval eyes w/ two white highlight dots + cheek blush
/// - Cute pear torso (~28% tall, center at 0.36H)
/// - Single tapered capsule "rubber arms" ending in big star gloves (~0.11H radius)
/// - Tiny stub legs ending in big rounded boots
/// - Bold `#1B1030` outlines + 2-tone purple-shifted cel shading
class CartoonFighterSkin implements FighterSkin {
  final Paint _fill = Paint()..style = PaintingStyle.fill;
  final Paint _stroke = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;

  static const Color _ink = AppTheme.outline; // #1B1030 (never pure black!)

  @override
  void paintFighter(FighterDrawContext ctx) {
    final spec = ctx.archetype == FighterArchetype.blaze
        ? _MascotSpec.blaze
        : _MascotSpec.voltage;
    final h = ctx.scale * spec.sizeScale;
    final lineW = (h * 0.017).clamp(2.2, 5.2);
    final canvas = ctx.canvas;
    final t = ctx.timeSec;

    final p = _computePose(
      pose: ctx.pose,
      spec: spec,
      t: t,
      chargeLevel: ctx.chargeLevel,
      isHero: ctx.archetype == FighterArchetype.blaze,
    );

    final eyes = ctx.eyeOverride ?? _autoBlink(p.eyes, t, ctx.archetype);
    final mouth = ctx.mouthOverride ?? p.mouth;

    canvas.save();
    canvas.translate(ctx.feetCenter.dx, ctx.feetCenter.dy);

    // Soft elliptical ground shadow (scales slightly with jump lift)
    final shadowScale = (1.0 - p.liftY * 0.6).clamp(0.55, 1.0);
    _fill.color = _ink.withValues(alpha: 0.38);
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(0, h * 0.01),
        width:
            (ctx.pose == VisualPose.ko ? 0.85 : 0.62 * spec.torsoWidthFactor) *
            h *
            shadowScale,
        height: h * 0.095 * shadowScale,
      ),
      _fill,
    );

    // Mirror horizontally so both fighters always face each other symmetrically
    canvas.scale(ctx.facing, 1.0);

    // KO spin & flop onto canvas
    if (ctx.pose == VisualPose.ko) {
      canvas.translate(-h * 0.08, -h * 0.22);
      canvas.rotate(-1.38);
    } else {
      canvas.translate(0, -p.liftY * h);
      canvas.scale(p.stretchX, p.squashY);
      canvas.rotate(p.bodyLean);
    }

    // 1. Back (far-side) arm BEHIND torso
    final rearShoulder = Offset(-h * 0.14 * spec.torsoWidthFactor, -h * 0.41);
    final rearGlove = Offset(p.rearGlove.dx * h, p.rearGlove.dy * h);
    _drawRubberArm(
      canvas,
      rearShoulder,
      rearGlove,
      h,
      spec,
      lineW,
      gloveScale: p.rearScale,
      isBack: true,
    );

    // 2. Short stub legs + big rounded shoes
    final backHip = Offset(-h * 0.10, -h * 0.20);
    final frontHip = Offset(h * 0.10, -h * 0.20);
    final backShoe = Offset((-0.14 + p.backShoeDx) * h, -h * 0.035);
    final frontShoe = Offset((0.14 + p.frontShoeDx) * h, -h * 0.035);
    _drawStubLeg(canvas, backHip, backShoe, h, spec, lineW, isBack: true);
    _drawStubLeg(canvas, frontHip, frontShoe, h, spec, lineW, isBack: false);

    // 3. Cute pear/bean torso + overlapping boxing shorts
    _drawTorso(canvas, h, ctx.archetype, spec, lineW, ctx.reduceEffects);
    _drawShorts(canvas, h, ctx.archetype, spec, lineW);

    // 4. Headband flutter tails (behind BLAZE's head)
    final headCenter = Offset(
      p.headOffset.dx * h,
      (-0.70 + p.headOffset.dy) * h,
    );
    if (ctx.archetype == FighterArchetype.blaze) {
      _drawHeadbandTails(canvas, headCenter, h, t, lineW, ctx.pose);
    }

    // 5. HUGE mascot bean head + expressive face + hair
    canvas.save();
    canvas.translate(headCenter.dx, headCenter.dy);
    canvas.rotate(p.headTilt);
    _drawHead(
      canvas,
      h,
      ctx.archetype,
      spec,
      lineW,
      eyes,
      mouth,
      ctx.reduceEffects,
    );
    canvas.restore();

    // 6. Front (near-side) arm IN FRONT of torso
    final leadShoulder = Offset(h * 0.04 * spec.torsoWidthFactor, -h * 0.40);
    final leadGlove = Offset(p.leadGlove.dx * h, p.leadGlove.dy * h);

    // Motion trail smear on active punches
    if ((ctx.pose == VisualPose.straight ||
            ctx.pose == VisualPose.hook ||
            ctx.pose == VisualPose.uppercut) &&
        !ctx.reduceEffects) {
      _stroke
        ..color = spec.gloveHighlight.withValues(alpha: 0.45)
        ..strokeWidth = h * 0.14;
      canvas.drawLine(leadShoulder, leadGlove, _stroke);
    }

    _drawRubberArm(
      canvas,
      leadShoulder,
      leadGlove,
      h,
      spec,
      lineW,
      gloveScale: p.leadScale,
      isBack: false,
    );

    // 7. Guard cyan shield arc overlapping gloves
    if (ctx.pose == VisualPose.guard) {
      final shieldRect = Rect.fromCenter(
        center: Offset(h * 0.24, -h * 0.62),
        width: h * 0.30,
        height: h * 0.56,
      );
      _stroke
        ..color = AppTheme.cyan.withValues(
          alpha: ctx.reduceEffects ? 0.55 : 0.9,
        )
        ..strokeWidth = lineW * 1.9;
      canvas.drawArc(
        shieldRect,
        -math.pi * 0.42,
        math.pi * 0.84,
        false,
        _stroke,
      );
    }

    // 8. Dizzy circling stars on hurt / KO
    if (ctx.pose == VisualPose.ko || ctx.pose == VisualPose.hurt) {
      _drawDizzyStars(canvas, headCenter + Offset(0, -h * 0.26), h, t, lineW);
    }

    // 9. ROAR BLAST glowing energy orb between cupped gloves
    if (ctx.pose == VisualPose.charge) {
      final orbCenter = Offset(h * 0.30, -h * 0.42);
      final r = (0.09 + ctx.chargeLevel.clamp(0.0, 1.0) * 0.12) * h;
      if (!ctx.reduceEffects) {
        _fill.color = AppTheme.cyan.withValues(alpha: 0.32);
        canvas.drawCircle(orbCenter, r * 1.75, _fill);
      }
      _fill.color = AppTheme.cyan;
      canvas.drawCircle(orbCenter, r, _fill);
      _fill.color = AppTheme.cream;
      canvas.drawCircle(orbCenter, r * 0.52, _fill);
    }

    canvas.restore();
  }

  @override
  void paintPortrait({
    required Canvas canvas,
    required Rect rect,
    required FighterArchetype archetype,
    required bool hurt,
  }) {
    final spec = archetype == FighterArchetype.blaze
        ? _MascotSpec.blaze
        : _MascotSpec.voltage;
    final rr = RRect.fromRectAndRadius(rect, const Radius.circular(12));

    canvas.save();
    canvas.clipRRect(rr);
    _fill.color = archetype == FighterArchetype.blaze
        ? const Color(0xFF3A1E4F)
        : const Color(0xFF22133F);
    canvas.drawRect(rect, _fill);

    // Subtle colored starburst circle behind face
    _fill.color = spec.rim.withValues(alpha: 0.28);
    canvas.drawCircle(rect.center, rect.width * 0.42, _fill);

    final h = rect.height * 1.38;
    canvas.translate(rect.center.dx, rect.center.dy + rect.height * 0.08);
    _drawHead(
      canvas,
      h,
      archetype,
      spec,
      2.2,
      hurt ? EyeShape.squint : spec.defaultEyes,
      hurt ? MouthShape.ouch : spec.defaultMouth,
      true,
    );
    canvas.restore();

    _stroke
      ..color = _ink
      ..strokeWidth = 3.0;
    canvas.drawRRect(rr, _stroke);
  }

  void _drawStubLeg(
    Canvas canvas,
    Offset hip,
    Offset shoeCenter,
    double h,
    _MascotSpec spec,
    double lineW, {
    required bool isBack,
  }) {
    // Tiny rounded leg stub
    _stroke
      ..color = _ink
      ..strokeWidth = h * 0.105 + lineW * 2;
    canvas.drawLine(hip, shoeCenter, _stroke);
    _stroke
      ..color = isBack ? spec.skinShadow : spec.skin
      ..strokeWidth = h * 0.105;
    canvas.drawLine(hip, shoeCenter, _stroke);

    // Big rounded cartoon boot (~0.20H wide)
    final bootRect = Rect.fromCenter(
      center: Offset(shoeCenter.dx + h * 0.035, -h * 0.045),
      width: h * 0.20,
      height: h * 0.115,
    );
    final bootRRect = RRect.fromRectAndRadius(
      bootRect,
      Radius.circular(h * 0.055),
    );
    _fill.color = isBack ? Color.lerp(spec.boot, _ink, 0.24)! : spec.boot;
    canvas.drawRRect(bootRRect, _fill);

    // Boot stripe trim
    _fill.color = spec.bootTrim;
    canvas.drawRect(
      Rect.fromLTRB(
        bootRect.left + h * 0.02,
        bootRect.bottom - h * 0.032,
        bootRect.right - h * 0.015,
        bootRect.bottom - h * 0.012,
      ),
      _fill,
    );

    // Highlight crescent on toe
    _fill.color = Colors.white.withValues(alpha: isBack ? 0.18 : 0.35);
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(
          bootRect.center.dx + h * 0.025,
          bootRect.top + h * 0.028,
        ),
        width: h * 0.075,
        height: h * 0.028,
      ),
      _fill,
    );

    _stroke
      ..color = _ink
      ..strokeWidth = lineW;
    canvas.drawRRect(bootRRect, _stroke);
  }

  void _drawTorso(
    Canvas canvas,
    double h,
    FighterArchetype archetype,
    _MascotSpec spec,
    double lineW,
    bool reduceEffects,
  ) {
    final w = 0.36 * spec.torsoWidthFactor * h;
    final topY = -0.49 * h;
    final botY = -0.22 * h;
    final path = Path()
      ..moveTo(-w * 0.42, topY)
      ..quadraticBezierTo(0, topY - h * 0.04, w * 0.42, topY)
      ..quadraticBezierTo(w * 0.62, -0.34 * h, w * 0.50, botY)
      ..lineTo(-w * 0.50, botY)
      ..quadraticBezierTo(-w * 0.62, -0.34 * h, -w * 0.42, topY)
      ..close();

    _fill.color = spec.shirt;
    canvas.drawPath(path, _fill);

    // 2-tone cel shadow (left/back side away from top-left key light)
    canvas.save();
    canvas.clipPath(path);
    _fill.color = spec.shirtShadow;
    canvas.drawRect(
      Rect.fromLTRB(-w * 0.7, topY - 10, -w * 0.08, botY + 10),
      _fill,
    );

    // Emblem / chest detail
    if (archetype == FighterArchetype.blaze) {
      _fill.color = spec.stripe;
      canvas.drawRect(
        Rect.fromLTRB(-w * 0.6, -0.35 * h, w * 0.6, -0.315 * h),
        _fill,
      );
    } else {
      // Gold lightning bolt on VOLTAGE's dark vest
      final bolt = Path()
        ..moveTo(w * 0.08, topY + h * 0.03)
        ..lineTo(-w * 0.14, -0.35 * h)
        ..lineTo(w * 0.02, -0.35 * h)
        ..lineTo(-w * 0.10, botY - h * 0.04)
        ..lineTo(w * 0.20, -0.38 * h)
        ..lineTo(w * 0.04, -0.38 * h)
        ..close();
      _fill.color = spec.stripe;
      canvas.drawPath(bolt, _fill);
    }

    // Thin rim light on opponent-facing edge
    if (!reduceEffects) {
      _stroke
        ..color = spec.rim.withValues(alpha: 0.7)
        ..strokeWidth = lineW * 0.85;
      canvas.drawLine(
        Offset(w * 0.44, topY + h * 0.03),
        Offset(w * 0.48, botY - h * 0.03),
        _stroke,
      );
    }
    canvas.restore();

    _stroke
      ..color = _ink
      ..strokeWidth = lineW;
    canvas.drawPath(path, _stroke);
  }

  void _drawShorts(
    Canvas canvas,
    double h,
    FighterArchetype archetype,
    _MascotSpec spec,
    double lineW,
  ) {
    final w = 0.40 * spec.torsoWidthFactor * h;
    final topY = -0.29 * h;
    final botY = -0.15 * h;
    final rect = RRect.fromRectAndRadius(
      Rect.fromLTRB(-w * 0.52, topY, w * 0.52, botY),
      Radius.circular(h * 0.055),
    );

    _fill.color = spec.shorts;
    canvas.drawRRect(rect, _fill);

    canvas.save();
    canvas.clipRRect(rect);
    _fill.color = spec.shortsShadow;
    canvas.drawRect(Rect.fromLTRB(-w * 0.6, topY, -w * 0.08, botY), _fill);
    // Side stripe
    _fill.color = spec.stripe;
    canvas.drawRect(Rect.fromLTRB(w * 0.22, topY, w * 0.38, botY), _fill);
    // Waistband
    _fill.color = spec.waistband;
    canvas.drawRect(
      Rect.fromLTRB(-w * 0.6, topY, w * 0.6, topY + h * 0.048),
      _fill,
    );
    canvas.restore();

    _stroke
      ..color = _ink
      ..strokeWidth = lineW;
    canvas.drawRRect(rect, _stroke);

    // Championship belt buckle for VOLTAGE
    if (archetype == FighterArchetype.voltage) {
      final buckle = RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(w * 0.08, topY + h * 0.025),
          width: h * 0.10,
          height: h * 0.052,
        ),
        Radius.circular(h * 0.015),
      );
      _fill.color = AppTheme.sunnyYellow;
      canvas.drawRRect(buckle, _fill);
      _stroke
        ..color = _ink
        ..strokeWidth = lineW * 0.8;
      canvas.drawRRect(buckle, _stroke);
    }
  }

  void _drawRubberArm(
    Canvas canvas,
    Offset shoulder,
    Offset gloveCenter,
    double h,
    _MascotSpec spec,
    double lineW, {
    required double gloveScale,
    required bool isBack,
  }) {
    // Single tapered jointless capsule from shoulder to glove ("rubber arm")
    final dx = gloveCenter.dx - shoulder.dx;
    final dy = gloveCenter.dy - shoulder.dy;
    final len = math.sqrt(dx * dx + dy * dy);
    if (len > 0.001) {
      final nx = -dy / len;
      final ny = dx / len;
      final rA = h * 0.048;
      final rB = h * 0.036;
      final armPath = Path()
        ..moveTo(shoulder.dx + nx * rA, shoulder.dy + ny * rA)
        ..lineTo(gloveCenter.dx + nx * rB, gloveCenter.dy + ny * rB)
        ..lineTo(gloveCenter.dx - nx * rB, gloveCenter.dy - ny * rB)
        ..lineTo(shoulder.dx - nx * rA, shoulder.dy - ny * rA)
        ..close();

      _fill.color = isBack ? spec.skinShadow : spec.skin;
      canvas.drawPath(armPath, _fill);
      canvas.drawCircle(shoulder, rA, _fill);
      _stroke
        ..color = _ink
        ..strokeWidth = lineW;
      canvas.drawLine(
        Offset(shoulder.dx + nx * rA, shoulder.dy + ny * rA),
        Offset(gloveCenter.dx + nx * rB, gloveCenter.dy + ny * rB),
        _stroke,
      );
      canvas.drawLine(
        Offset(shoulder.dx - nx * rA, shoulder.dy - ny * rA),
        Offset(gloveCenter.dx - nx * rB, gloveCenter.dy - ny * rB),
        _stroke,
      );
    }

    // Big star boxing glove (radius ~0.11H, NO fingers, NO thumbs!)
    final gR = h * 0.11 * gloveScale;
    final angle = math.atan2(dy, dx);
    canvas.save();
    canvas.translate(gloveCenter.dx, gloveCenter.dy);
    canvas.rotate(angle);

    // White/dark cuff band
    final cuff = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset(-gR * 0.72, 0),
        width: gR * 0.56,
        height: gR * 1.18,
      ),
      Radius.circular(gR * 0.18),
    );
    _fill.color = spec.gloveCuff;
    canvas.drawRRect(cuff, _fill);
    _stroke
      ..color = _ink
      ..strokeWidth = lineW;
    canvas.drawRRect(cuff, _stroke);

    // Round puffy glove body
    final gloveRect = Rect.fromCenter(
      center: Offset(gR * 0.08, 0),
      width: gR * 1.98,
      height: gR * 1.88,
    );
    _fill.color = isBack ? spec.gloveShadow : spec.glove;
    canvas.drawOval(gloveRect, _fill);

    // Cel shadow crescent
    canvas.save();
    canvas.clipPath(Path()..addOval(gloveRect));
    _fill.color = spec.gloveShadow.withValues(alpha: isBack ? 0.4 : 0.75);
    canvas.drawCircle(Offset(-gR * 0.18, gR * 0.55), gR * 0.92, _fill);
    canvas.restore();

    // Glossy highlight crescent
    _fill.color = spec.gloveHighlight.withValues(alpha: isBack ? 0.42 : 0.85);
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(gR * 0.18, -gR * 0.44),
        width: gR * 0.85,
        height: gR * 0.36,
      ),
      _fill,
    );

    // Simple stitched seam curve
    _stroke
      ..color = _ink.withValues(alpha: 0.45)
      ..strokeWidth = lineW * 0.6;
    canvas.drawArc(
      Rect.fromCenter(
        center: Offset(gR * 0.08, 0),
        width: gR * 1.35,
        height: gR * 1.25,
      ),
      0.7,
      1.6,
      false,
      _stroke,
    );

    _stroke
      ..color = _ink
      ..strokeWidth = lineW;
    canvas.drawOval(gloveRect, _stroke);

    canvas.restore();
  }

  void _drawHead(
    Canvas canvas,
    double h,
    FighterArchetype archetype,
    _MascotSpec spec,
    double lineW,
    EyeShape eyes,
    MouthShape mouth,
    bool reduceEffects,
  ) {
    final w = 0.54 * h * (archetype == FighterArchetype.voltage ? 1.04 : 1.0);
    final hh = 0.46 * h;
    final headRect = Rect.fromCenter(center: Offset.zero, width: w, height: hh);
    final headRRect = RRect.fromRectAndRadius(
      headRect,
      Radius.circular(hh * 0.46),
    );

    // Base bean head fill + 2-tone cel shadow
    _fill.color = spec.skin;
    canvas.drawRRect(headRRect, _fill);
    canvas.save();
    canvas.clipRRect(headRRect);
    _fill.color = spec.skinShadow;
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(-w * 0.34, hh * 0.18),
        width: w * 0.62,
        height: hh * 1.15,
      ),
      _fill,
    );
    // Top-left soft highlight oval
    _fill.color = spec.skinHighlight.withValues(alpha: 0.5);
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(-w * 0.16, -hh * 0.28),
        width: w * 0.32,
        height: hh * 0.18,
      ),
      _fill,
    );
    canvas.restore();

    // Thin rim light on opponent-facing side
    if (!reduceEffects) {
      _stroke
        ..color = spec.rim.withValues(alpha: 0.65)
        ..strokeWidth = lineW * 0.75;
      canvas.drawArc(headRect.deflate(lineW * 0.7), -0.7, 1.3, false, _stroke);
    }

    _stroke
      ..color = _ink
      ..strokeWidth = lineW;
    canvas.drawRRect(headRRect, _stroke);

    // Hair / Mohawk / Headband
    if (archetype == FighterArchetype.blaze) {
      // 3 big tapered orange spikes + front tuft
      final spikes = Path()
        ..moveTo(-w * 0.44, -hh * 0.22)
        ..lineTo(-w * 0.56, -hh * 0.62)
        ..lineTo(-w * 0.20, -hh * 0.52)
        ..lineTo(-w * 0.04, -hh * 0.88)
        ..lineTo(w * 0.16, -hh * 0.52)
        ..lineTo(w * 0.44, -hh * 0.74)
        ..lineTo(w * 0.44, -hh * 0.22)
        ..close();
      _fill.color = spec.hair;
      canvas.drawPath(spikes, _fill);
      // Warm highlight tuft
      _fill.color = spec.hairHighlight;
      canvas.drawPath(
        Path()
          ..moveTo(-w * 0.04, -hh * 0.86)
          ..lineTo(w * 0.12, -hh * 0.52)
          ..lineTo(-w * 0.12, -hh * 0.50)
          ..close(),
        _fill,
      );
      _stroke
        ..color = _ink
        ..strokeWidth = lineW;
      canvas.drawPath(spikes, _stroke);

      // Red headband wrapping across forehead
      final band = RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(0, -hh * 0.25),
          width: w * 1.03,
          height: hh * 0.16,
        ),
        Radius.circular(hh * 0.06),
      );
      _fill.color = const Color(0xFFE0283C);
      canvas.drawRRect(band, _fill);
      canvas.drawRRect(band, _stroke);
    } else {
      // VOLTAGE neon magenta mohawk crest
      final crest = Path()
        ..moveTo(-w * 0.28, -hh * 0.36)
        ..lineTo(-w * 0.18, -hh * 0.88)
        ..lineTo(w * 0.04, -hh * 0.66)
        ..lineTo(w * 0.22, -hh * 0.96)
        ..lineTo(w * 0.38, -hh * 0.34)
        ..close();
      _fill.color = spec.hair;
      canvas.drawPath(crest, _fill);
      _fill.color = spec.hairHighlight;
      canvas.drawPath(
        Path()
          ..moveTo(w * 0.22, -hh * 0.94)
          ..lineTo(w * 0.26, -hh * 0.44)
          ..lineTo(w * 0.08, -hh * 0.62)
          ..close(),
        _fill,
      );
      _stroke
        ..color = _ink
        ..strokeWidth = lineW;
      canvas.drawPath(crest, _stroke);
    }

    // Slightly 3/4 offset toward opponent (+X)
    final eyeL = Offset(w * 0.01, -hh * 0.01);
    final eyeR = Offset(w * 0.28, -hh * 0.01);

    // Cute rosy cheek blush ovals
    _fill.color = spec.blush.withValues(alpha: 0.48);
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(-w * 0.08, hh * 0.17),
        width: h * 0.075,
        height: h * 0.042,
      ),
      _fill,
    );
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(w * 0.36, hh * 0.17),
        width: h * 0.068,
        height: h * 0.040,
      ),
      _fill,
    );

    // Eyes
    _drawEye(
      canvas,
      eyeL,
      h,
      lineW,
      eyes,
      isGlowingRed: false,
      isRightEye: false,
      angryBrow:
          archetype == FighterArchetype.voltage || eyes == EyeShape.angry,
    );
    _drawEye(
      canvas,
      eyeR,
      h,
      lineW,
      eyes,
      isGlowingRed: archetype == FighterArchetype.voltage,
      isRightEye: true,
      angryBrow:
          archetype == FighterArchetype.voltage || eyes == EyeShape.angry,
    );

    // Scar across VOLTAGE's eyebrow
    if (archetype == FighterArchetype.voltage) {
      _stroke
        ..color = AppTheme.cream.withValues(alpha: 0.78)
        ..strokeWidth = lineW * 0.68;
      canvas.drawLine(
        Offset(w * 0.03, -hh * 0.20),
        Offset(w * 0.07, -hh * 0.08),
        _stroke,
      );
    }

    // Expressive mouth
    _drawMouth(canvas, Offset(w * 0.16, hh * 0.22), h, lineW, mouth);
  }

  void _drawEye(
    Canvas canvas,
    Offset center,
    double h,
    double lineW,
    EyeShape shape, {
    required bool isGlowingRed,
    required bool isRightEye,
    required bool angryBrow,
  }) {
    final ew = h * 0.11;
    final eh = h * 0.14;

    if (shape == EyeShape.blink || shape == EyeShape.squint) {
      _stroke
        ..color = _ink
        ..strokeWidth = lineW * 1.1;
      if (shape == EyeShape.blink) {
        canvas.drawLine(
          center + Offset(-ew * 0.45, 0),
          center + Offset(ew * 0.45, 0),
          _stroke,
        );
      } else {
        // > < squint
        final d = isRightEye ? -1.0 : 1.0;
        canvas.drawLine(
          center + Offset(-d * ew * 0.3, -eh * 0.22),
          center + Offset(d * ew * 0.3, 0),
          _stroke,
        );
        canvas.drawLine(
          center + Offset(-d * ew * 0.3, eh * 0.22),
          center + Offset(d * ew * 0.3, 0),
          _stroke,
        );
      }
      return;
    }

    if (shape == EyeShape.x) {
      _stroke
        ..color = _ink
        ..strokeWidth = lineW * 1.1;
      canvas.drawLine(
        center + Offset(-ew * 0.32, -eh * 0.26),
        center + Offset(ew * 0.32, eh * 0.26),
        _stroke,
      );
      canvas.drawLine(
        center + Offset(ew * 0.32, -eh * 0.26),
        center + Offset(-ew * 0.32, eh * 0.26),
        _stroke,
      );
      return;
    }

    if (shape == EyeShape.happy) {
      _stroke
        ..color = _ink
        ..strokeWidth = lineW * 1.15;
      canvas.drawArc(
        Rect.fromCenter(
          center: center + Offset(0, eh * 0.1),
          width: ew * 0.85,
          height: eh * 0.55,
        ),
        math.pi,
        math.pi,
        false,
        _stroke,
      );
      return;
    }

    // Standard big expressive oval eye with white sclera + dark iris + TWO white highlight dots!
    final scaleY = shape == EyeShape.wide ? 1.12 : 1.0;
    final rect = Rect.fromCenter(
      center: center,
      width: ew,
      height: eh * scaleY,
    );
    _fill.color = isGlowingRed
        ? const Color(0xFFFF2848)
        : const Color(0xFFFFFFFF);
    canvas.drawOval(rect, _fill);

    // Iris tracking toward opponent (+X)
    final irisCenter = center + Offset(ew * 0.14, eh * 0.04);
    _fill.color = isGlowingRed ? const Color(0xFFFFF0F2) : _ink;
    canvas.drawOval(
      Rect.fromCenter(
        center: irisCenter,
        width: ew * 0.56,
        height: eh * 0.62 * scaleY,
      ),
      _fill,
    );

    // Two glossy highlight dots
    _fill.color = Colors.white;
    canvas.drawCircle(
      irisCenter + Offset(-ew * 0.12, -eh * 0.16),
      ew * 0.14,
      _fill,
    );
    canvas.drawCircle(
      irisCenter + Offset(ew * 0.12, eh * 0.14),
      ew * 0.075,
      _fill,
    );

    _stroke
      ..color = _ink
      ..strokeWidth = lineW * 0.85;
    canvas.drawOval(rect, _stroke);

    // Thick expressive eyebrow
    _stroke
      ..color = _ink
      ..strokeWidth = lineW * 1.25;
    if (angryBrow) {
      final slope = isRightEye ? -1.0 : 1.0;
      canvas.drawLine(
        center + Offset(-ew * 0.48, -eh * 0.58 - slope * eh * 0.12),
        center + Offset(ew * 0.48, -eh * 0.52 + slope * eh * 0.16),
        _stroke,
      );
    } else {
      canvas.drawLine(
        center + Offset(-ew * 0.42, -eh * 0.62),
        center + Offset(ew * 0.42, -eh * 0.62),
        _stroke,
      );
    }
  }

  void _drawMouth(
    Canvas canvas,
    Offset center,
    double h,
    double lineW,
    MouthShape shape,
  ) {
    final mw = h * 0.13;
    final mh = h * 0.085;
    switch (shape) {
      case MouthShape.smile:
        _stroke
          ..color = _ink
          ..strokeWidth = lineW * 0.95;
        canvas.drawArc(
          Rect.fromCenter(
            center: center + Offset(0, -mh * 0.25),
            width: mw,
            height: mh,
          ),
          0.15,
          math.pi - 0.3,
          false,
          _stroke,
        );
      case MouthShape.smirk:
        _stroke
          ..color = _ink
          ..strokeWidth = lineW * 0.95;
        canvas.drawLine(
          center + Offset(-mw * 0.4, mh * 0.1),
          center + Offset(mw * 0.45, -mh * 0.2),
          _stroke,
        );
      case MouthShape.grit:
        final rect = RRect.fromRectAndRadius(
          Rect.fromCenter(center: center, width: mw * 1.08, height: mh * 0.8),
          Radius.circular(mh * 0.28),
        );
        _fill.color = Colors.white;
        canvas.drawRRect(rect, _fill);
        _stroke
          ..color = _ink
          ..strokeWidth = lineW * 0.7;
        canvas.drawLine(
          center + Offset(-mw * 0.48, 0),
          center + Offset(mw * 0.48, 0),
          _stroke,
        );
        canvas.drawLine(
          center + Offset(-mw * 0.16, -mh * 0.38),
          center + Offset(-mw * 0.16, mh * 0.38),
          _stroke,
        );
        canvas.drawLine(
          center + Offset(mw * 0.16, -mh * 0.38),
          center + Offset(mw * 0.16, mh * 0.38),
          _stroke,
        );
        _stroke.strokeWidth = lineW * 0.85;
        canvas.drawRRect(rect, _stroke);
      case MouthShape.shout:
        final rect = Rect.fromCenter(
          center: center,
          width: mw * 0.95,
          height: mh * 1.15,
        );
        _fill.color = const Color(0xFF561830);
        canvas.drawOval(rect, _fill);
        // Cute pink tongue
        _fill.color = const Color(0xFFFF6E8A);
        canvas.drawOval(
          Rect.fromCenter(
            center: center + Offset(0, mh * 0.3),
            width: mw * 0.62,
            height: mh * 0.42,
          ),
          _fill,
        );
        _stroke
          ..color = _ink
          ..strokeWidth = lineW * 0.85;
        canvas.drawOval(rect, _stroke);
      case MouthShape.ouch:
        final path = Path()
          ..moveTo(center.dx - mw * 0.45, center.dy)
          ..quadraticBezierTo(
            center.dx - mw * 0.2,
            center.dy - mh * 0.45,
            center.dx,
            center.dy,
          )
          ..quadraticBezierTo(
            center.dx + mw * 0.2,
            center.dy + mh * 0.45,
            center.dx + mw * 0.45,
            center.dy,
          );
        _stroke
          ..color = _ink
          ..strokeWidth = lineW * 0.95;
        canvas.drawPath(path, _stroke);
    }
  }

  void _drawHeadbandTails(
    Canvas canvas,
    Offset head,
    double h,
    double t,
    double lineW,
    VisualPose pose,
  ) {
    final sway =
        math.sin(t * 10.5) * (pose == VisualPose.idle ? 0.04 : 0.08) * h;
    final tail = Path()
      ..moveTo(head.dx - h * 0.22, head.dy - h * 0.12)
      ..quadraticBezierTo(
        head.dx - h * 0.38,
        head.dy - h * 0.16 + sway,
        head.dx - h * 0.50,
        head.dy - h * 0.06 - sway * 0.5,
      )
      ..lineTo(head.dx - h * 0.46, head.dy + h * 0.01 - sway * 0.5)
      ..quadraticBezierTo(
        head.dx - h * 0.34,
        head.dy - h * 0.06 + sway,
        head.dx - h * 0.22,
        head.dy - h * 0.06,
      )
      ..close();
    _fill.color = const Color(0xFFE0283C);
    canvas.drawPath(tail, _fill);
    _stroke
      ..color = _ink
      ..strokeWidth = lineW * 0.85;
    canvas.drawPath(tail, _stroke);
  }

  void _drawDizzyStars(
    Canvas canvas,
    Offset center,
    double h,
    double t,
    double lineW,
  ) {
    for (int i = 0; i < 3; i++) {
      final angle = t * 5.0 + i * (math.pi * 2 / 3);
      final pos =
          center +
          Offset(math.cos(angle) * h * 0.20, math.sin(angle) * h * 0.05);
      _fill.color = AppTheme.sunnyYellow;
      canvas.drawCircle(pos, h * 0.028, _fill);
      _stroke
        ..color = _ink
        ..strokeWidth = lineW * 0.65;
      canvas.drawCircle(pos, h * 0.028, _stroke);
    }
  }

  EyeShape _autoBlink(EyeShape base, double t, FighterArchetype archetype) {
    if (base != EyeShape.normal && base != EyeShape.angry) return base;
    final period = archetype == FighterArchetype.blaze ? 3.2 : 3.9;
    final mod = t % period;
    return mod > period - 0.14 ? EyeShape.blink : base;
  }

  _PoseParams _computePose({
    required VisualPose pose,
    required _MascotSpec spec,
    required double t,
    required double chargeLevel,
    required bool isHero,
  }) {
    final bounce = math.sin(t * math.pi * 3.2); // ~1.6 Hz playful bounce
    final squash = 1.0 + bounce * 0.035;
    final stretch = 1.0 - bounce * 0.028;
    final footStep = math.sin(t * math.pi * 1.6) * 0.02;

    switch (pose) {
      case VisualPose.idle:
        return _PoseParams(
          bodyLean: 0.0,
          squashY: squash,
          stretchX: stretch,
          headOffset: Offset(0, -bounce * 0.014),
          headTilt: bounce * 0.03,
          leadGlove: Offset(0.28, -0.44 + bounce * 0.022),
          rearGlove: Offset(0.14, -0.48 - bounce * 0.018),
          leadScale: 1.0,
          rearScale: 0.92,
          frontShoeDx: footStep,
          backShoeDx: -footStep,
          liftY: 0.0,
          eyes: spec.defaultEyes,
          mouth: spec.defaultMouth,
        );
      case VisualPose.run:
        final stride = math.sin(t * math.pi * 6.0);
        return _PoseParams(
          bodyLean: 0.14,
          squashY: 0.98 + stride.abs() * 0.04,
          stretchX: 1.02 - stride.abs() * 0.02,
          headOffset: Offset(0.02, -stride.abs() * 0.02),
          headTilt: 0.06,
          leadGlove: Offset(0.22 + stride * 0.12, -0.38),
          rearGlove: Offset(0.06 - stride * 0.12, -0.42),
          leadScale: 0.96,
          rearScale: 0.90,
          frontShoeDx: stride * 0.10,
          backShoeDx: -stride * 0.10,
          liftY: -stride.abs() * 0.03,
          eyes: EyeShape.angry,
          mouth: MouthShape.grit,
        );
      case VisualPose.taunt:
        final pump = math.sin(t * 9.0).abs();
        return _PoseParams(
          bodyLean: isHero ? 0.05 : -0.05,
          squashY: 1.02 + pump * 0.04,
          stretchX: 0.98,
          headOffset: const Offset(0.02, -0.02),
          headTilt: isHero ? -0.06 : 0.08,
          leadGlove: Offset(0.32, -0.56 - pump * 0.06),
          rearGlove: Offset(-0.18, -0.52 - pump * 0.05),
          leadScale: 1.08,
          rearScale: 1.0,
          frontShoeDx: 0.03,
          backShoeDx: -0.03,
          liftY: pump * 0.02,
          eyes: isHero ? EyeShape.happy : EyeShape.angry,
          mouth: MouthShape.smirk,
        );
      case VisualPose.windup:
        return _PoseParams(
          bodyLean: -0.18,
          squashY: 0.93,
          stretchX: 1.06,
          headOffset: const Offset(-0.04, 0.02),
          headTilt: -0.08,
          leadGlove: const Offset(-0.22, -0.36),
          rearGlove: const Offset(0.06, -0.44),
          leadScale: 1.02,
          rearScale: 0.88,
          frontShoeDx: -0.02,
          backShoeDx: -0.05,
          liftY: 0.0,
          eyes: EyeShape.angry,
          mouth: MouthShape.grit,
        );
      case VisualPose.straight:
      case VisualPose.cross:
        return const _PoseParams(
          bodyLean: 0.16,
          squashY: 0.96,
          stretchX: 1.08,
          headOffset: Offset(0.05, 0.01),
          headTilt: 0.06,
          leadGlove: Offset(0.64, -0.44),
          rearGlove: Offset(-0.16, -0.42),
          leadScale: 1.26,
          rearScale: 0.85,
          frontShoeDx: 0.06,
          backShoeDx: -0.04,
          liftY: 0.0,
          eyes: EyeShape.angry,
          mouth: MouthShape.shout,
        );
      case VisualPose.hook:
        return const _PoseParams(
          bodyLean: 0.18,
          squashY: 0.95,
          stretchX: 1.10,
          headOffset: Offset(0.06, 0.0),
          headTilt: 0.10,
          leadGlove: Offset(0.56, -0.58),
          rearGlove: Offset(-0.20, -0.38),
          leadScale: 1.28,
          rearScale: 0.85,
          frontShoeDx: 0.05,
          backShoeDx: -0.05,
          liftY: 0.0,
          eyes: EyeShape.angry,
          mouth: MouthShape.shout,
        );
      case VisualPose.uppercut:
        return const _PoseParams(
          bodyLean: 0.08,
          squashY: 1.10,
          stretchX: 0.93,
          headOffset: Offset(0.02, -0.03),
          headTilt: -0.05,
          leadGlove: Offset(0.36, -0.94),
          rearGlove: Offset(-0.18, -0.32),
          leadScale: 1.30,
          rearScale: 0.85,
          frontShoeDx: 0.04,
          backShoeDx: -0.02,
          liftY: 0.06,
          eyes: EyeShape.angry,
          mouth: MouthShape.shout,
        );
      case VisualPose.guard:
        return _PoseParams(
          bodyLean: -0.05,
          squashY: 0.94,
          stretchX: 1.04,
          headOffset: const Offset(-0.01, 0.03),
          headTilt: -0.04,
          leadGlove: const Offset(0.24, -0.66),
          rearGlove: const Offset(0.14, -0.62),
          leadScale: 1.08,
          rearScale: 1.04,
          frontShoeDx: -0.01,
          backShoeDx: -0.02,
          liftY: 0.0,
          eyes: EyeShape.angry,
          mouth: MouthShape.grit,
        );
      case VisualPose.hurt:
        return const _PoseParams(
          bodyLean: -0.24,
          squashY: 0.88,
          stretchX: 1.12,
          headOffset: Offset(-0.08, 0.03),
          headTilt: -0.18,
          leadGlove: Offset(-0.14, -0.34),
          rearGlove: Offset(-0.26, -0.44),
          leadScale: 0.96,
          rearScale: 0.92,
          frontShoeDx: -0.04,
          backShoeDx: -0.06,
          liftY: 0.0,
          eyes: EyeShape.squint,
          mouth: MouthShape.ouch,
        );
      case VisualPose.fizzle:
        return const _PoseParams(
          bodyLean: 0.22,
          squashY: 0.90,
          stretchX: 1.06,
          headOffset: Offset(0.05, 0.06),
          headTilt: 0.14,
          leadGlove: Offset(0.22, -0.22),
          rearGlove: Offset(-0.18, -0.26),
          leadScale: 0.95,
          rearScale: 0.9,
          frontShoeDx: 0.04,
          backShoeDx: -0.02,
          liftY: 0.0,
          eyes: EyeShape.wide,
          mouth: MouthShape.ouch,
        );
      case VisualPose.charge:
        final shake = math.sin(t * 40.0) * 0.015;
        return _PoseParams(
          bodyLean: 0.04,
          squashY: 0.84,
          stretchX: 1.14,
          headOffset: Offset(shake, 0.07),
          headTilt: 0.04,
          leadGlove: Offset(0.28 + shake, -0.40 - chargeLevel * 0.04),
          rearGlove: Offset(0.22 - shake, -0.44 - chargeLevel * 0.04),
          leadScale: 1.08,
          rearScale: 1.04,
          frontShoeDx: 0.06,
          backShoeDx: -0.06,
          liftY: 0.0,
          eyes: EyeShape.angry,
          mouth: MouthShape.shout,
        );
      case VisualPose.release:
        return const _PoseParams(
          bodyLean: 0.20,
          squashY: 0.95,
          stretchX: 1.10,
          headOffset: Offset(0.06, 0.0),
          headTilt: 0.08,
          leadGlove: Offset(0.46, -0.44),
          rearGlove: Offset(0.38, -0.40),
          leadScale: 1.18,
          rearScale: 1.14,
          frontShoeDx: 0.07,
          backShoeDx: -0.06,
          liftY: 0.0,
          eyes: EyeShape.wide,
          mouth: MouthShape.shout,
        );
      case VisualPose.ko:
        return const _PoseParams(
          bodyLean: 0.0,
          squashY: 0.96,
          stretchX: 1.04,
          headOffset: Offset(-0.02, 0.02),
          headTilt: -0.10,
          leadGlove: Offset(0.24, -0.22),
          rearGlove: Offset(-0.24, -0.24),
          leadScale: 1.0,
          rearScale: 0.96,
          frontShoeDx: 0.02,
          backShoeDx: -0.02,
          liftY: 0.0,
          eyes: EyeShape.x,
          mouth: MouthShape.ouch,
        );
      case VisualPose.victory:
        final jump = math.sin(t * 7.5).abs();
        return _PoseParams(
          bodyLean: 0.0,
          squashY: 1.0 + jump * 0.05,
          stretchX: 0.98,
          headOffset: const Offset(0, -0.02),
          headTilt: math.sin(t * 5.0) * 0.06,
          leadGlove: Offset(0.26, -0.96 - jump * 0.05),
          rearGlove: Offset(-0.26, -0.92 - jump * 0.04),
          leadScale: 1.12,
          rearScale: 1.10,
          frontShoeDx: 0.03,
          backShoeDx: -0.03,
          liftY: jump * 0.09,
          eyes: EyeShape.happy,
          mouth: MouthShape.shout,
        );
      case VisualPose.defeat:
        return const _PoseParams(
          bodyLean: 0.14,
          squashY: 0.88,
          stretchX: 1.06,
          headOffset: Offset(0.04, 0.08),
          headTilt: 0.18,
          leadGlove: Offset(0.18, -0.20),
          rearGlove: Offset(-0.12, -0.22),
          leadScale: 0.92,
          rearScale: 0.88,
          frontShoeDx: 0.01,
          backShoeDx: -0.01,
          liftY: 0.0,
          eyes: EyeShape.squint,
          mouth: MouthShape.ouch,
        );
    }
  }
}
