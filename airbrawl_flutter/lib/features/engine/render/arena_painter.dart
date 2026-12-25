import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:airbrawl/core/config/combat_config.dart';
import 'package:airbrawl/core/config/roar_blast_config.dart';
import 'package:airbrawl/core/theme/app_theme.dart';
import 'package:airbrawl/features/engine/core/combat_layout.dart';
import 'package:airbrawl/features/engine/core/engine_models.dart';
import 'package:airbrawl/features/engine/core/seeded_rng.dart';
import 'package:airbrawl/features/engine/render/fighter_skin.dart';
// Serverpod's Flutter packages still build on package:flutter/material.dart.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

/// Fixed-size pooled particle (zero per-frame allocations).
class ArenaParticle {
  bool active = false;
  double x = 0;
  double y = 0;
  double vx = 0;
  double vy = 0;
  double life = 0;
  double maxLife = 1;
  double size = 3;
  Color color = AppTheme.cyan;
  bool isConfetti = false;
}

/// Shockwave ring expanded on heavy impacts, counters, and Roar Blast.
class ShockwaveRing {
  bool active = false;
  double x = 0;
  double y = 0;
  double radius = 0;
  double maxRadius = 120;
  double life = 0;
  double maxLife = 0.35;
  Color color = AppTheme.cream;
}

/// Squash-pop comic burst (`POW!`, `BAM!`, `COUNTER!`, `K.O.!`, `ROAR!`).
class ComicBurst {
  bool active = false;
  double x = 0;
  double y = 0;
  String text = 'POW!';
  Color color = AppTheme.sunnyYellow;
  double life = 0;
  double maxLife = 0.55;
}

/// Pre-allocated particle + shockwave + comic burst pool capped at 150 particles.
class ArenaParticlePool {
  ArenaParticlePool({this.capacity = 150})
    : _pool = List<ArenaParticle>.generate(capacity, (_) => ArenaParticle()),
      _rings = List<ShockwaveRing>.generate(8, (_) => ShockwaveRing()),
      _bursts = List<ComicBurst>.generate(6, (_) => ComicBurst()),
      _rng = SeededRng(1337);

  final int capacity;
  final List<ArenaParticle> _pool;
  final List<ShockwaveRing> _rings;
  final List<ComicBurst> _bursts;
  final SeededRng _rng;
  int _cursor = 0;
  int _ringCursor = 0;
  int _burstCursor = 0;

  void spawnBurst({
    required double x,
    required double y,
    required Color color,
    required int count,
    double speed = 280,
    bool inward = false,
    bool reduceEffects = false,
  }) {
    final actual = reduceEffects ? (count ~/ 2).clamp(1, 14) : count;
    for (int i = 0; i < actual; i++) {
      final p = _pool[_cursor];
      _cursor = (_cursor + 1) % capacity;
      final angle = _rng.nextDouble() * math.pi * 2;
      final mag = speed * (0.35 + _rng.nextDouble() * 0.78);
      p.active = true;
      p.isConfetti = false;
      p.x = inward ? x + math.cos(angle) * 95 : x;
      p.y = inward ? y + math.sin(angle) * 95 : y;
      p.vx = inward ? -math.cos(angle) * mag * 0.6 : math.cos(angle) * mag;
      p.vy = inward ? -math.sin(angle) * mag * 0.6 : math.sin(angle) * mag - 50;
      p.maxLife = 0.22 + _rng.nextDouble() * 0.42;
      p.life = p.maxLife;
      p.size = 2.8 + _rng.nextDouble() * 4.5;
      p.color = color;
    }
  }

  void spawnShockwave({
    required double x,
    required double y,
    required Color color,
    double maxRadius = 120,
  }) {
    final r = _rings[_ringCursor];
    _ringCursor = (_ringCursor + 1) % _rings.length;
    r.active = true;
    r.x = x;
    r.y = y;
    r.radius = 12;
    r.maxRadius = maxRadius;
    r.maxLife = 0.32;
    r.life = r.maxLife;
    r.color = color;
  }

  void spawnComicBurst({
    required double x,
    required double y,
    required String text,
    required Color color,
  }) {
    final b = _bursts[_burstCursor];
    _burstCursor = (_burstCursor + 1) % _bursts.length;
    b.active = true;
    b.x = x;
    b.y = y;
    b.text = text;
    b.color = color;
    b.maxLife = 0.55;
    b.life = b.maxLife;
  }

  void spawnConfetti({required double width, required double height}) {
    const colors = <Color>[
      AppTheme.hotOrange,
      AppTheme.sunnyYellow,
      AppTheme.cyan,
      AppTheme.magenta,
      AppTheme.cream,
    ];
    for (int i = 0; i < 42; i++) {
      final p = _pool[_cursor];
      _cursor = (_cursor + 1) % capacity;
      p.active = true;
      p.isConfetti = true;
      p.x = _rng.nextDouble() * width;
      p.y = -_rng.nextDouble() * height * 0.25;
      p.vx = (_rng.nextDouble() - 0.5) * 90;
      p.vy = 110 + _rng.nextDouble() * 140;
      p.maxLife = 1.6 + _rng.nextDouble() * 1.4;
      p.life = p.maxLife;
      p.size = 6 + _rng.nextDouble() * 4;
      p.color = colors[i % colors.length];
    }
  }

  void update(double dt) {
    for (int i = 0; i < capacity; i++) {
      final p = _pool[i];
      if (!p.active) continue;
      p.life -= dt;
      if (p.life <= 0) {
        p.active = false;
        continue;
      }
      p.x += p.vx * dt;
      p.y += p.vy * dt;
      if (!p.isConfetti) {
        p.vx *= 0.94;
        p.vy = p.vy * 0.94 + 260 * dt;
      } else {
        p.x += math.sin(p.life * 8.0 + i) * 28 * dt;
      }
    }
    for (int i = 0; i < _rings.length; i++) {
      final r = _rings[i];
      if (!r.active) continue;
      r.life -= dt;
      if (r.life <= 0) {
        r.active = false;
        continue;
      }
      final t = 1.0 - (r.life / r.maxLife);
      r.radius = 12 + (r.maxRadius - 12) * t;
    }
    for (int i = 0; i < _bursts.length; i++) {
      final b = _bursts[i];
      if (!b.active) continue;
      b.life -= dt;
      if (b.life <= 0) b.active = false;
    }
  }

  void clear() {
    for (final p in _pool) {
      p.active = false;
    }
    for (final r in _rings) {
      r.active = false;
    }
    for (final b in _bursts) {
      b.active = false;
    }
  }

  void paint(Canvas canvas, Paint fillPaint, Paint strokePaint) {
    for (final r in _rings) {
      if (!r.active) continue;
      final alpha = (r.life / r.maxLife).clamp(0.0, 1.0);
      strokePaint
        ..color = r.color.withValues(alpha: alpha * 0.9)
        ..strokeWidth = 4.5 * alpha + 1.5;
      canvas.drawCircle(Offset(r.x, r.y), r.radius, strokePaint);
    }

    for (final p in _pool) {
      if (!p.active) continue;
      final alpha = (p.life / p.maxLife).clamp(0.0, 1.0);
      fillPaint.color = p.color.withValues(alpha: alpha);
      if (p.isConfetti) {
        canvas.drawRect(
          Rect.fromCenter(
            center: Offset(p.x, p.y),
            width: p.size,
            height: p.size * 0.55,
          ),
          fillPaint,
        );
      } else {
        canvas.drawCircle(
          Offset(p.x, p.y),
          p.size * alpha + 1.2,
          fillPaint,
        );
      }
    }

    for (final b in _bursts) {
      if (!b.active) continue;
      final t = 1.0 - (b.life / b.maxLife);
      final pop = t < 0.2 ? 0.4 + (t / 0.2) * 0.85 : 1.25 - t * 0.25;
      final alpha = t > 0.72 ? ((1.0 - t) / 0.28).clamp(0.0, 1.0) : 1.0;

      canvas.save();
      canvas.translate(b.x, b.y - t * 28);
      canvas.scale(pop, pop);

      // Comic starburst polygon behind text
      final star = Path();
      const spikes = 10;
      for (int i = 0; i < spikes * 2; i++) {
        final r = i.isEven ? 42.0 : 24.0;
        final ang = (i * math.pi) / spikes;
        final sx = math.cos(ang) * r * 1.25;
        final sy = math.sin(ang) * r * 0.72;
        if (i == 0) {
          star.moveTo(sx, sy);
        } else {
          star.lineTo(sx, sy);
        }
      }
      star.close();
      fillPaint.color = b.color.withValues(alpha: alpha);
      canvas.drawPath(star, fillPaint);
      strokePaint
        ..color = AppTheme.outline.withValues(alpha: alpha)
        ..strokeWidth = 3.0;
      canvas.drawPath(star, strokePaint);

      final tp = TextPainter(
        text: TextSpan(
          text: b.text,
          style:
              AppTheme.displayTitle(
                size: 19,
                color: AppTheme.cream.withValues(alpha: alpha),
              ).copyWith(
                shadows: <Shadow>[
                  Shadow(
                    color: AppTheme.outline.withValues(alpha: alpha),
                    offset: const Offset(0, 2.5),
                  ),
                ],
              ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(-tp.width / 2, -tp.height / 2));
      canvas.restore();
    }
  }
}

/// Static arena backdrop cached once per viewport size as a [ui.Picture].
class ArenaBackdropCache {
  Size _cachedSize = Size.zero;
  bool _cachedShowBanner = true;
  ui.Picture? _picture;

  ui.Picture getStaticBackdrop(Size size, {bool showBanner = true}) {
    if (_picture != null &&
        _cachedSize == size &&
        _cachedShowBanner == showBanner) {
      return _picture!;
    }
    _picture?.dispose();
    _cachedSize = size;
    _cachedShowBanner = showBanner;

    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    _paintStaticBackdrop(canvas, size, showBanner: showBanner);
    _picture = recorder.endRecording();
    return _picture!;
  }

  void dispose() {
    _picture?.dispose();
    _picture = null;
  }

  void _paintStaticBackdrop(
    Canvas canvas,
    Size size, {
    required bool showBanner,
  }) {
    final fill = Paint()..style = PaintingStyle.fill;
    final stroke = Paint()..style = PaintingStyle.stroke;

    // 1. Brighter vibrant night-stage sky gradient (#140B2E -> #2A1458 -> magenta haze)
    fill.shader = const LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: <Color>[
        AppTheme.bgTop,
        AppTheme.bgBottom,
        Color(0xFF471C7A),
      ],
      stops: <double>[0.0, 0.52, 1.0],
    ).createShader(Offset.zero & size);
    canvas.drawRect(Offset.zero & size, fill);
    fill.shader = null;

    // 2. Big stylized moon with glow & craters
    final moonCenter = Offset(size.width * 0.5, size.height * 0.21);
    final moonR = size.height * 0.115;
    fill.shader = RadialGradient(
      colors: <Color>[
        AppTheme.sunnyYellow.withValues(alpha: 0.30),
        Colors.transparent,
      ],
    ).createShader(Rect.fromCircle(center: moonCenter, radius: moonR * 2.5));
    canvas.drawCircle(moonCenter, moonR * 2.5, fill);
    fill.shader = null;

    fill.color = AppTheme.cream;
    canvas.drawCircle(moonCenter, moonR, fill);
    fill.color = const Color(0xFFE0CCA8).withValues(alpha: 0.55);
    canvas.drawCircle(
      moonCenter + Offset(-moonR * 0.28, -moonR * 0.18),
      moonR * 0.22,
      fill,
    );
    canvas.drawCircle(
      moonCenter + Offset(moonR * 0.30, moonR * 0.24),
      moonR * 0.16,
      fill,
    );

    // 3. Far & mid cartoon skyline with invented neon signs
    const farH = <double>[
      0.34,
      0.23,
      0.42,
      0.28,
      0.46,
      0.26,
      0.38,
      0.31,
      0.45,
      0.24,
      0.40,
      0.32,
    ];
    final farW = size.width / farH.length;
    fill.color = const Color(0xFF1F1042);
    for (int i = 0; i < farH.length; i++) {
      final bh = farH[i] * size.height * 0.68;
      canvas.drawRect(
        Rect.fromLTWH(
          i * farW - 1,
          size.height * 0.66 - bh,
          farW + 2,
          bh + 120,
        ),
        fill,
      );
    }

    const midH = <double>[0.24, 0.36, 0.21, 0.32, 0.19, 0.35, 0.23, 0.29, 0.35];
    final midW = size.width / midH.length;
    for (int i = 0; i < midH.length; i++) {
      final bh = midH[i] * size.height * 0.62;
      final bx = i * midW;
      final topY = size.height * 0.68 - bh;
      fill.color = const Color(0xFF281454);
      canvas.drawRect(Rect.fromLTWH(bx - 1, topY, midW + 2, bh + 130), fill);

      if (i == 1 || i == 4 || i == 7) {
        final signColor = i == 1
            ? AppTheme.hotOrange
            : (i == 4 ? AppTheme.cyan : AppTheme.magenta);
        final signRect = Rect.fromLTWH(
          bx + midW * 0.12,
          topY + 10,
          midW * 0.76,
          size.height * 0.056,
        );
        fill.color = AppTheme.outline;
        canvas.drawRRect(
          RRect.fromRectAndRadius(signRect, const Radius.circular(6)),
          fill,
        );
        stroke
          ..color = signColor
          ..strokeWidth = 2.4;
        canvas.drawRRect(
          RRect.fromRectAndRadius(signRect, const Radius.circular(6)),
          stroke,
        );
        final label = i == 1 ? 'BRAWL!' : (i == 4 ? 'NOVA' : 'ZAP!');
        final tp = TextPainter(
          text: TextSpan(
            text: label,
            style: AppTheme.displayTitle(
              size: (size.height * 0.028).clamp(9.0, 18.0),
              color: signColor,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        tp.paint(
          canvas,
          Offset(
            signRect.center.dx - tp.width / 2,
            signRect.center.dy - tp.height / 2,
          ),
        );
      }
    }

    // 4. Championship overhead banner (hidden in small Home showcase preview)
    if (showBanner) {
      final bannerW = (size.width * 0.42).clamp(210.0, 480.0);
      final bannerH = (size.height * 0.052).clamp(20.0, 34.0);
      final bannerRect = Rect.fromCenter(
        center: Offset(size.width * 0.5, size.height * 0.545),
        width: bannerW,
        height: bannerH,
      );
      fill.color = AppTheme.outline;
      canvas.drawRRect(
        RRect.fromRectAndRadius(bannerRect, const Radius.circular(8)),
        fill,
      );
      stroke
        ..color = AppTheme.sunnyYellow
        ..strokeWidth = 2.4;
      canvas.drawRRect(
        RRect.fromRectAndRadius(bannerRect, const Radius.circular(8)),
        stroke,
      );
      final bt = TextPainter(
        text: TextSpan(
          text: 'AIRBRAWL CHAMPIONSHIP',
          style: AppTheme.displayTitle(
            size: (bannerH * 0.52).clamp(9.5, 16.0),
            color: AppTheme.sunnyYellow,
            letterSpacing: 1.6,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      bt.paint(
        canvas,
        Offset(
          bannerRect.center.dx - bt.width / 2,
          bannerRect.center.dy - bt.height / 2,
        ),
      );
    }

    // 5. Perspective boxing ring mat & painted logo emblem
    final matTopY = size.height * 0.69;
    final matBotY = size.height * 0.90;
    final mat = Path()
      ..moveTo(size.width * 0.08, matTopY)
      ..lineTo(size.width * 0.92, matTopY)
      ..lineTo(size.width, matBotY)
      ..lineTo(0, matBotY)
      ..close();

    fill.shader = const LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: <Color>[
        Color(0xFF3E2978),
        Color(0xFF281957),
        Color(0xFF1E1242),
      ],
    ).createShader(Rect.fromLTRB(0, matTopY, size.width, matBotY));
    canvas.drawPath(mat, fill);
    fill.shader = null;

    // Mat border line & painted center ring
    stroke
      ..color = AppTheme.cream.withValues(alpha: 0.14)
      ..strokeWidth = 2.0;
    for (int i = 1; i < 6; i++) {
      final f = i / 6;
      canvas.drawLine(
        Offset(size.width * (0.08 + 0.84 * f), matTopY),
        Offset(size.width * f, matBotY),
        stroke,
      );
    }

    final logoRect = Rect.fromCenter(
      center: Offset(size.width * 0.5, size.height * 0.805),
      width: size.width * 0.30,
      height: size.height * 0.095,
    );
    fill.color = AppTheme.hotOrange.withValues(alpha: 0.24);
    canvas.drawOval(logoRect, fill);
    stroke
      ..color = AppTheme.sunnyYellow.withValues(alpha: 0.55)
      ..strokeWidth = 3.0;
    canvas.drawOval(logoRect, stroke);

    // Apron edge
    fill.color = AppTheme.outline;
    canvas.drawRect(Rect.fromLTRB(0, matBotY, size.width, size.height), fill);
    fill.color = AppTheme.sunnyYellow;
    canvas.drawRect(Rect.fromLTRB(0, matBotY, size.width, matBotY + 4), fill);

    // Turnbuckle corner posts
    _drawTurnbucklePost(
      canvas,
      fill,
      stroke,
      x: size.width * 0.068,
      topY: size.height * 0.36,
      bottomY: matTopY + 16,
      padColor: AppTheme.hotOrange,
      width: (size.width * 0.025).clamp(16.0, 28.0),
    );
    _drawTurnbucklePost(
      canvas,
      fill,
      stroke,
      x: size.width * 0.907,
      topY: size.height * 0.36,
      bottomY: matTopY + 16,
      padColor: AppTheme.magenta,
      width: (size.width * 0.025).clamp(16.0, 28.0),
    );
  }

  void _drawTurnbucklePost(
    Canvas canvas,
    Paint fill,
    Paint stroke, {
    required double x,
    required double topY,
    required double bottomY,
    required Color padColor,
    required double width,
  }) {
    final postRect = RRect.fromRectAndRadius(
      Rect.fromLTRB(x, topY, x + width, bottomY),
      const Radius.circular(6),
    );
    fill.color = const Color(0xFF332068);
    canvas.drawRRect(postRect, fill);
    stroke
      ..color = AppTheme.outline
      ..strokeWidth = 3.0;
    canvas.drawRRect(postRect, stroke);

    for (int i = 0; i < 3; i++) {
      final py = topY + 26 + i * ((bottomY - topY) * 0.24);
      final pad = RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(x + width / 2, py),
          width: width * 1.4,
          height: 16,
        ),
        const Radius.circular(5),
      );
      fill.color = padColor;
      canvas.drawRRect(pad, fill);
      canvas.drawRRect(pad, stroke);
    }
  }
}

/// Colourful chibi crowd painted behind the ropes, bobbing with [crowdEnergy].
void paintChibiCrowd({
  required Canvas canvas,
  required Size size,
  required double timeSec,
  required double energy,
  required bool reduceEffects,
  required Paint fill,
  required Paint stroke,
}) {
  const shirtColors = <Color>[
    AppTheme.hotOrange,
    AppTheme.cyan,
    AppTheme.magenta,
    AppTheme.sunnyYellow,
    AppTheme.punchRed,
    AppTheme.successGreen,
  ];
  final count = reduceEffects ? 16 : 26;
  final step = size.width / count;
  final baseY = size.height * 0.69;
  final bounceAmp = 2.0 + energy * 12.0;

  for (int i = 0; i < count; i++) {
    final cx = i * step + step * 0.5;
    final bob =
        math.sin(timeSec * (3.2 + energy * 6.5) + i * 0.85).abs() * bounceAmp;
    final headR = (step * 0.24).clamp(7.0, 14.0);
    final headY = baseY - 22 - (i % 3) * 5 - bob;
    final shirt = shirtColors[i % shirtColors.length].withValues(alpha: 0.72);

    // Body
    fill.color = shirt;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTRB(
          cx - headR * 1.1,
          headY + headR * 0.3,
          cx + headR * 1.1,
          baseY + 12,
        ),
        const Radius.circular(6),
      ),
      fill,
    );
    // Raised cheering arms
    if (energy > 0.22 || i % 3 == 0) {
      stroke
        ..color = AppTheme.outline
        ..strokeWidth = 4.2;
      final wave = math.sin(timeSec * 7.5 + i) * (2.5 + energy * 5.0);
      canvas.drawLine(
        Offset(cx - headR, headY + headR * 0.5),
        Offset(cx - headR * 1.3 + wave, headY - headR * 0.9 - energy * 8),
        stroke,
      );
      canvas.drawLine(
        Offset(cx + headR, headY + headR * 0.5),
        Offset(cx + headR * 1.3 - wave, headY - headR * 0.9 - energy * 8),
        stroke,
      );
    }

    // Round chibi head
    fill.color = i.isEven ? const Color(0xFFD8A090) : const Color(0xFF9C72C8);
    canvas.drawCircle(Offset(cx, headY), headR, fill);
    stroke
      ..color = AppTheme.outline
      ..strokeWidth = 2.0;
    canvas.drawCircle(Offset(cx, headY), headR, stroke);
  }
}

/// Complete mascot-arcade Canvas arena renderer.
class ArenaPainter extends CustomPainter {
  ArenaPainter({
    required this.state,
    required this.particles,
    required this.backdropCache,
    required this.skin,
    required this.reduceEffects,
    required this.crowdEnergy,
    required Listenable repaint,
    this.showCrowdRoarMeters = false,
    this.leftCrowdRoar = 0.0,
    this.rightCrowdRoar = 0.0,
  }) : super(repaint: repaint);

  final MatchState state;
  final ArenaParticlePool particles;
  final ArenaBackdropCache backdropCache;
  final FighterSkin skin;
  final bool reduceEffects;
  final double crowdEnergy;
  final bool showCrowdRoarMeters;
  final double leftCrowdRoar;
  final double rightCrowdRoar;

  final Paint _fill = Paint()..style = PaintingStyle.fill;
  final Paint _stroke = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;
  final Paint _beamPaint = Paint()..style = PaintingStyle.fill;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;

    final timeSec = state.tick * CombatConfig.fixedDtSeconds;
    final zoomBoost =
        (state.screenShake * 0.025) + (state.slowMoTicks > 0 ? 0.04 : 0.0);
    final zoom = reduceEffects ? 1.0 : (1.0 + zoomBoost.clamp(0.0, 0.065));
    final shakeAmp = state.screenShake * (reduceEffects ? 4.0 : 12.0);
    final sx = shakeAmp > 0.1 ? math.sin(timeSec * 97.0) * shakeAmp : 0.0;
    final sy = shakeAmp > 0.1 ? math.cos(timeSec * 83.0) * shakeAmp * 0.7 : 0.0;

    canvas.save();
    canvas.translate(size.width / 2 + sx, size.height / 2 + sy);
    canvas.scale(zoom, zoom);
    canvas.translate(-size.width / 2, -size.height / 2);

    // 1. Cached static arena backdrop
    canvas.drawPicture(backdropCache.getStaticBackdrop(size));

    // 2. Twinkling stars & magenta/cyan spotlights
    _paintStars(canvas, size, timeSec);
    if (!reduceEffects) {
      _paintSpotlights(canvas, size, timeSec);
    }

    // 3. Colourful animated chibi crowd
    paintChibiCrowd(
      canvas: canvas,
      size: size,
      timeSec: timeSec,
      energy: crowdEnergy.clamp(0.0, 1.0),
      reduceEffects: reduceEffects,
      fill: _fill,
      stroke: _stroke,
    );

    // 4. Back sagging ring ropes
    _paintRopes(canvas, size, front: false);

    // Screen dim during ROAR charge
    final chargingSide = state.left.pose == FighterPose.charging
        ? FighterSide.left
        : (state.right.pose == FighterPose.charging ? FighterSide.right : null);
    if (chargingSide != null) {
      _fill.color = AppTheme.outline.withValues(alpha: 0.62);
      canvas.drawRect(Offset.zero & size, _fill);
    }

    // 5. Fighters positioned strictly via shared CombatLayout (zero empty-space punches)
    final layout = CombatLayout.forViewport(
      width: size.width,
      height: size.height,
    );
    final floorY = layout.floorY;
    final fighterH = layout.fighterH;
    final leftX = layout.screenX(state.left.posX);
    final rightX = layout.screenX(state.right.posX);

    // Speed lines on heavy punches
    if (!reduceEffects &&
        ((state.left.pose == FighterPose.punchActive &&
                state.left.activeTier == PunchTier.heavy) ||
            (state.right.pose == FighterPose.punchActive &&
                state.right.activeTier == PunchTier.heavy))) {
      _paintSpeedLines(canvas, size, timeSec);
    }

    // Draw active attacker ON TOP of defender so connecting fists always pop
    // cleanly in front of the opponent's body & guard.
    void paintLeft() => skin.paintFighter(
      FighterDrawContext(
        canvas: canvas,
        feetCenter: Offset(leftX, floorY),
        scale: fighterH,
        facing: 1.0,
        archetype: FighterArchetype.blaze,
        pose: resolveVisualPose(fighter: state.left, matchState: state),
        poseProgress: resolvePoseProgress(state.left),
        isActiveStrike: state.left.pose == FighterPose.punchActive,
        timeSec: timeSec,
        chargeLevel: state.left.currentChargeLevel,
        reduceEffects: reduceEffects,
      ),
    );
    void paintRight() => skin.paintFighter(
      FighterDrawContext(
        canvas: canvas,
        feetCenter: Offset(rightX, floorY),
        scale: fighterH,
        facing: -1.0,
        archetype: FighterArchetype.voltage,
        pose: resolveVisualPose(fighter: state.right, matchState: state),
        poseProgress: resolvePoseProgress(state.right),
        isActiveStrike: state.right.pose == FighterPose.punchActive,
        timeSec: timeSec,
        chargeLevel: state.right.currentChargeLevel,
        reduceEffects: reduceEffects,
      ),
    );

    final leftInFront =
        state.left.pose == FighterPose.punchActive ||
        state.left.pose == FighterPose.blasting ||
        state.right.pose == FighterPose.hurt ||
        state.right.pose == FighterPose.ko;
    if (leftInFront) {
      paintRight();
      paintLeft();
    } else {
      paintLeft();
      paintRight();
    }

    // 6. ROAR BLAST beam aligned to thrust-glove / chest contact height
    final beamY = layout.screenY(CombatConfig.beamContactHeight);
    if (state.left.pose == FighterPose.blasting &&
        state.left.beamTicksRemaining > 0) {
      _paintRoarBeam(
        canvas: canvas,
        originX: leftX + fighterH * 0.28,
        targetX: rightX + fighterH * 0.16,
        y: beamY,
        power: state.left.beamPower,
        ticksLeft: state.left.beamTicksRemaining,
      );
    }
    if (state.right.pose == FighterPose.blasting &&
        state.right.beamTicksRemaining > 0) {
      _paintRoarBeam(
        canvas: canvas,
        originX: rightX - fighterH * 0.28,
        targetX: leftX - fighterH * 0.16,
        y: beamY,
        power: state.right.beamPower,
        ticksLeft: state.right.beamTicksRemaining,
      );
    }

    // 7. Front ring apron rope
    _paintRopes(canvas, size, front: true);

    // 8. Sparks, shockwaves, comic bursts, confetti
    particles.paint(canvas, _fill, _stroke);
    _paintFloatingDamages(canvas, size, leftX, rightX, floorY, fighterH);

    // Roar prompt ring
    if (chargingSide != null) {
      _paintRoarPrompt(canvas, size, state.fighter(chargingSide), timeSec);
    }

    // White impact flash (kept subtle so sprites stay vivid during ROAR BLAST)
    if (state.whiteFlash > 0.02 && !reduceEffects) {
      _fill.color = AppTheme.cream.withValues(
        alpha: (state.whiteFlash * 0.55).clamp(0.0, 0.42),
      );
      canvas.drawRect(Offset.zero & size, _fill);
    }

    canvas.restore();

    // 9. Chunky Arcade HUD (unshaken)
    _paintHud(canvas, size, timeSec);

    if (state.bannerText != null) {
      _paintBanner(canvas, size, state.bannerText!);
    }
  }

  void _paintStars(Canvas canvas, Size size, double t) {
    for (int i = 0; i < 24; i++) {
      final sx = ((i * 97 + 13) % 100) / 100.0 * size.width;
      final sy = ((i * 53 + 7) % 34) / 100.0 * size.height;
      final tw = 0.4 + 0.6 * (0.5 + 0.5 * math.sin(t * 2.5 + i * 1.4));
      _fill.color = AppTheme.cream.withValues(alpha: tw * 0.85);
      canvas.drawCircle(Offset(sx, sy), (i % 3 == 0 ? 2.2 : 1.3), _fill);
    }
  }

  void _paintSpotlights(Canvas canvas, Size size, double t) {
    final swayL = math.sin(t * 0.9) * size.width * 0.06;
    final swayR = math.cos(t * 0.8) * size.width * 0.06;
    _drawCone(
      canvas,
      Offset(size.width * 0.14, 0),
      Offset(size.width * 0.34 + swayL, size.height * 0.82),
      size.width * 0.22,
      AppTheme.cyan.withValues(alpha: 0.12),
    );
    _drawCone(
      canvas,
      Offset(size.width * 0.86, 0),
      Offset(size.width * 0.66 + swayR, size.height * 0.82),
      size.width * 0.22,
      AppTheme.magenta.withValues(alpha: 0.13),
    );
  }

  void _drawCone(
    Canvas canvas,
    Offset top,
    Offset bot,
    double spread,
    Color c,
  ) {
    final path = Path()
      ..moveTo(top.dx, top.dy)
      ..lineTo(bot.dx - spread, bot.dy)
      ..lineTo(bot.dx + spread, bot.dy)
      ..close();
    _fill.color = c;
    canvas.drawPath(path, _fill);
  }

  void _paintRopes(Canvas canvas, Size size, {required bool front}) {
    if (front) {
      final y = size.height * 0.875;
      _stroke
        ..color = AppTheme.outline
        ..strokeWidth = 7.5;
      final path = Path()
        ..moveTo(0, y)
        ..quadraticBezierTo(size.width * 0.5, y + 6, size.width, y);
      canvas.drawPath(path, _stroke);
      _stroke
        ..color = AppTheme.cyan.withValues(alpha: 0.65)
        ..strokeWidth = 3.5;
      canvas.drawPath(path, _stroke);
      return;
    }

    const colors = <Color>[AppTheme.cyan, AppTheme.cream, AppTheme.hotOrange];
    final lx = size.width * 0.08;
    final rx = size.width * 0.92;
    for (int i = 0; i < 3; i++) {
      final y = size.height * (0.43 + i * 0.085);
      final path = Path()
        ..moveTo(lx, y)
        ..quadraticBezierTo(size.width * 0.5, y + 9, rx, y);
      _stroke
        ..color = AppTheme.outline
        ..strokeWidth = 8.0;
      canvas.drawPath(path, _stroke);
      _stroke
        ..color = colors[i]
        ..strokeWidth = 4.2;
      canvas.drawPath(path, _stroke);
    }
  }

  void _paintSpeedLines(Canvas canvas, Size size, double t) {
    _stroke
      ..color = AppTheme.cream.withValues(alpha: 0.30)
      ..strokeWidth = 2.6;
    for (int i = 0; i < 10; i++) {
      final y = size.height * (0.28 + (i / 10) * 0.44);
      final x = ((i * 193 + t * 900) % (size.width + 180)) - 120;
      canvas.drawLine(Offset(x, y), Offset(x + 95, y), _stroke);
    }
  }

  void _paintRoarBeam({
    required Canvas canvas,
    required double originX,
    required double targetX,
    required double y,
    required double power,
    required int ticksLeft,
  }) {
    final progress = 1.0 - (ticksLeft / RoarBlastConfig.beamDurationTicks);
    final fade = progress > 0.72
        ? ((1.0 - progress) / 0.28).clamp(0.0, 1.0)
        : 1.0;
    final left = math.min(originX, targetX);
    final right = math.max(originX, targetX);
    final baseThickness = (22.0 + power * 58.0) * fade;

    canvas.save();
    _beamPaint.blendMode = reduceEffects ? BlendMode.srcOver : BlendMode.plus;

    if (!reduceEffects) {
      _beamPaint.color = AppTheme.cyan.withValues(alpha: 0.34 * fade);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTRB(
            left,
            y - baseThickness * 1.55,
            right,
            y + baseThickness * 1.55,
          ),
          Radius.circular(baseThickness * 1.2),
        ),
        _beamPaint,
      );
    }

    _beamPaint.color = AppTheme.cyan.withValues(alpha: 0.88 * fade);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTRB(
          left,
          y - baseThickness * 0.65,
          right,
          y + baseThickness * 0.65,
        ),
        Radius.circular(baseThickness * 0.65),
      ),
      _beamPaint,
    );

    _beamPaint.color = Colors.white.withValues(alpha: fade);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTRB(
          left,
          y - baseThickness * 0.28,
          right,
          y + baseThickness * 0.28,
        ),
        Radius.circular(baseThickness * 0.28),
      ),
      _beamPaint,
    );

    _beamPaint.blendMode = BlendMode.srcOver;
    canvas.restore();
  }

  void _paintRoarPrompt(
    Canvas canvas,
    Size size,
    FighterState f,
    double timeSec,
  ) {
    final center = Offset(size.width * 0.5, size.height * 0.42);
    final pulse = 1.0 + math.sin(timeSec * 14.0) * 0.08;
    final radius = size.height * 0.14 * pulse;

    _stroke
      ..color = AppTheme.outline
      ..strokeWidth = 12;
    canvas.drawCircle(center, radius, _stroke);
    _stroke
      ..color = AppTheme.cyan
      ..strokeWidth = 7;
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -math.pi / 2,
      math.pi * 2 * f.currentChargeLevel.clamp(0.0, 1.0),
      false,
      _stroke,
    );

    final secLeft = (f.chargeTicksRemaining / CombatConfig.tickRateHz)
        .clamp(0.0, 9.9)
        .toStringAsFixed(1);
    _drawOutlinedText(
      canvas,
      'ROAR! $secLeft',
      center,
      fontSize: (size.height * 0.062).clamp(18.0, 42.0),
      color: AppTheme.sunnyYellow,
    );
  }

  void _paintFloatingDamages(
    Canvas canvas,
    Size size,
    double leftX,
    double rightX,
    double floorY,
    double fighterH,
  ) {
    for (final dmg in state.floatingDamages) {
      final t = dmg.ageTicks / FloatingDamage.lifetimeTicks;
      final alpha = (1.0 - t).clamp(0.0, 1.0);
      final x = dmg.side == FighterSide.left ? leftX : rightX;
      final y = floorY - fighterH * 0.96 - t * size.height * 0.14;
      final label = dmg.isBlocked
          ? 'BLOCK ${dmg.amount.toStringAsFixed(0)}'
          : (dmg.isCounter
                ? 'COUNTER! ${dmg.amount.toStringAsFixed(0)}'
                : (dmg.isSuper
                      ? 'ROAR! ${dmg.amount.toStringAsFixed(0)}'
                      : '-${dmg.amount.toStringAsFixed(0)}'));
      final color = dmg.isSuper
          ? AppTheme.cyan
          : (dmg.isCounter
                ? AppTheme.sunnyYellow
                : (dmg.isBlocked ? AppTheme.creamMuted : AppTheme.cream));
      _drawOutlinedText(
        canvas,
        label,
        Offset(x, y),
        fontSize: dmg.isSuper ? 26 : (dmg.isCounter ? 22 : 19),
        color: color.withValues(alpha: alpha),
      );
    }
  }

  void _paintHud(Canvas canvas, Size size, double timeSec) {
    final padX = size.width * 0.025;
    final topY = size.height * 0.028;
    final portraitSize = (size.height * 0.13).clamp(44.0, 68.0);
    final gap = 8.0;
    final barW = (size.width * 0.35 - portraitSize).clamp(100.0, 380.0);
    final hpH = (size.height * 0.05).clamp(18.0, 28.0);
    final subH = (size.height * 0.017).clamp(7.0, 10.0);

    // Coin-style chunky round timer badge
    final timerCenter = Offset(size.width * 0.5, topY + portraitSize * 0.5);
    final timerR = portraitSize * 0.52;
    final timeFrac = (state.roundTicksRemaining / state.roundDurationTicks)
        .clamp(0.0, 1.0);
    _fill.color = AppTheme.sunnyYellow;
    canvas.drawCircle(timerCenter, timerR, _fill);
    _stroke
      ..color = AppTheme.outline
      ..strokeWidth = 3.5;
    canvas.drawCircle(timerCenter, timerR, _stroke);
    _fill.color = AppTheme.bgCard;
    canvas.drawCircle(timerCenter, timerR * 0.78, _fill);

    final seconds = state.roundSecondsRemaining.ceil().clamp(0, 99);
    _stroke
      ..color = seconds <= 5 ? AppTheme.punchRed : AppTheme.cyan
      ..strokeWidth = 4.2;
    canvas.drawArc(
      Rect.fromCircle(center: timerCenter, radius: timerR * 0.86),
      -math.pi / 2,
      math.pi * 2 * timeFrac,
      false,
      _stroke,
    );
    _drawOutlinedText(
      canvas,
      seconds.toString().padLeft(2, '0'),
      timerCenter,
      fontSize: timerR * 0.76,
      color: seconds <= 5 ? AppTheme.punchRed : AppTheme.cream,
    );

    // Left fighter portrait + bars (BLAZE)
    final leftPortrait = Rect.fromLTWH(padX, topY, portraitSize, portraitSize);
    skin.paintPortrait(
      canvas: canvas,
      rect: leftPortrait,
      archetype: FighterArchetype.blaze,
      hurt:
          state.left.pose == FighterPose.hurt ||
          state.left.pose == FighterPose.ko,
    );
    _paintFighterBars(
      canvas: canvas,
      fighter: state.left,
      x: leftPortrait.right + gap,
      y: topY + 2,
      width: barW,
      hpH: hpH,
      subH: subH,
      alignRight: true,
      fillStart: AppTheme.hotOrange,
      fillEnd: AppTheme.sunnyYellow,
      timeSec: timeSec,
      crowdRoar: showCrowdRoarMeters ? leftCrowdRoar : null,
    );

    // Right fighter portrait + bars (VOLTAGE)
    final rightPortrait = Rect.fromLTWH(
      size.width - padX - portraitSize,
      topY,
      portraitSize,
      portraitSize,
    );
    skin.paintPortrait(
      canvas: canvas,
      rect: rightPortrait,
      archetype: FighterArchetype.voltage,
      hurt:
          state.right.pose == FighterPose.hurt ||
          state.right.pose == FighterPose.ko,
    );
    _paintFighterBars(
      canvas: canvas,
      fighter: state.right,
      x: rightPortrait.left - gap - barW,
      y: topY + 2,
      width: barW,
      hpH: hpH,
      subH: subH,
      alignRight: false,
      fillStart: AppTheme.villainPurple,
      fillEnd: AppTheme.magenta,
      timeSec: timeSec,
      crowdRoar: showCrowdRoarMeters ? rightCrowdRoar : null,
    );

    // Combo badges
    if (state.left.comboCount >= 2) {
      _drawOutlinedText(
        canvas,
        '${state.left.comboCount} HIT!',
        Offset(leftPortrait.right + barW * 0.42, topY + portraitSize + 20),
        fontSize: 18,
        color: AppTheme.sunnyYellow,
      );
    }
    if (state.right.comboCount >= 2) {
      _drawOutlinedText(
        canvas,
        '${state.right.comboCount} HIT!',
        Offset(rightPortrait.left - barW * 0.42, topY + portraitSize + 20),
        fontSize: 18,
        color: AppTheme.magenta,
      );
    }
  }

  void _paintFighterBars({
    required Canvas canvas,
    required FighterState fighter,
    required double x,
    required double y,
    required double width,
    required double hpH,
    required double subH,
    required bool alignRight,
    required Color fillStart,
    required Color fillEnd,
    required double timeSec,
    required double? crowdRoar,
  }) {
    final hpRect = Rect.fromLTWH(x, y, width, hpH);
    final hpRR = RRect.fromRectAndRadius(hpRect, const Radius.circular(8));
    _fill.color = AppTheme.bgCardDark;
    canvas.drawRRect(hpRR, _fill);

    // Delayed red trail
    final trailW =
        width * (fighter.trailHealth / CombatConfig.maxHealth).clamp(0.0, 1.0);
    _fill.color = AppTheme.punchRed;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(alignRight ? x + width - trailW : x, y, trailW, hpH),
        const Radius.circular(8),
      ),
      _fill,
    );

    // Saturated gradient health bar
    final hpW =
        width * (fighter.health / CombatConfig.maxHealth).clamp(0.0, 1.0);
    final fillRect = Rect.fromLTWH(
      alignRight ? x + width - hpW : x,
      y,
      hpW,
      hpH,
    );
    _fill.shader = LinearGradient(
      colors: <Color>[fillStart, fillEnd],
    ).createShader(fillRect);
    canvas.drawRRect(
      RRect.fromRectAndRadius(fillRect, const Radius.circular(8)),
      _fill,
    );
    _fill.shader = null;

    // Thick comic outline around HP bar
    _stroke
      ..color = AppTheme.outline
      ..strokeWidth = 3.2;
    canvas.drawRRect(hpRR, _stroke);

    // Thin stamina bar
    final stY = y + hpH + 4;
    final stW =
        width * (fighter.stamina / CombatConfig.maxStamina).clamp(0.0, 1.0);
    _fill.color = AppTheme.outline;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(x, stY, width, subH * 0.78),
        const Radius.circular(4),
      ),
      _fill,
    );
    _fill.color = AppTheme.sunnyYellow;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(alignRight ? x + width - stW : x, stY, stW, subH * 0.78),
        const Radius.circular(4),
      ),
      _fill,
    );

    // Super meter (pulses bright cyan when full)
    final spY = stY + subH * 0.78 + 4;
    final spFrac = (fighter.superMeter / CombatConfig.maxSuperMeter).clamp(
      0.0,
      1.0,
    );
    final isFull = spFrac >= 1.0;
    final pulse = isFull ? 0.6 + 0.4 * math.sin(timeSec * 12.0) : 1.0;
    _fill.color = AppTheme.outline;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(x, spY, width, subH),
        const Radius.circular(4),
      ),
      _fill,
    );
    _fill.color = (isFull ? AppTheme.cream : AppTheme.cyan).withValues(
      alpha: pulse,
    );
    final spW = width * spFrac;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(alignRight ? x + width - spW : x, spY, spW, subH),
        const Radius.circular(4),
      ),
      _fill,
    );

    // Nameplate & chunky round pips
    final nameY = spY + subH + 11;
    final label = isFull ? '${fighter.name} ★ ROAR!' : fighter.name;
    _drawOutlinedText(
      canvas,
      label,
      Offset(alignRight ? x + width - 60 : x + 60, nameY),
      fontSize: 13,
      color: isFull ? AppTheme.cyan : AppTheme.cream,
    );

    for (int i = 0; i < state.roundsToWin; i++) {
      final pipX = alignRight ? x + i * 16 + 8 : x + width - i * 16 - 8;
      _fill.color = i < fighter.roundsWon
          ? AppTheme.sunnyYellow
          : AppTheme.bgCardDark;
      canvas.drawCircle(Offset(pipX, nameY), 5.5, _fill);
      _stroke
        ..color = AppTheme.outline
        ..strokeWidth = 2.2;
      canvas.drawCircle(Offset(pipX, nameY), 5.5, _stroke);
    }

    // Crowd-roar meter slot (Arena fills this live)
    if (crowdRoar != null) {
      final crY = nameY + 11;
      final crW = width * crowdRoar.clamp(0.0, 1.0);
      _fill.color = AppTheme.outline;
      canvas.drawRect(Rect.fromLTWH(x, crY, width, 6), _fill);
      _fill.color = AppTheme.magenta;
      canvas.drawRect(
        Rect.fromLTWH(alignRight ? x + width - crW : x, crY, crW, 6),
        _fill,
      );
    }
  }

  void _paintBanner(Canvas canvas, Size size, String text) {
    final center = Offset(size.width * 0.5, size.height * 0.34);
    final rect = Rect.fromCenter(
      center: center,
      width: size.width * 0.54,
      height: size.height * 0.16,
    );
    _fill.color = AppTheme.outline.withValues(alpha: 0.88);
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(18)),
      _fill,
    );
    _stroke
      ..color = text == 'K.O.!' ? AppTheme.punchRed : AppTheme.sunnyYellow
      ..strokeWidth = 4.0;
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(18)),
      _stroke,
    );
    _drawOutlinedText(
      canvas,
      text,
      center,
      fontSize: (size.height * 0.095).clamp(24.0, 56.0),
      color: text == 'K.O.!' ? AppTheme.punchRed : AppTheme.sunnyYellow,
    );
  }

  void _drawOutlinedText(
    Canvas canvas,
    String text,
    Offset center, {
    required double fontSize,
    required Color color,
  }) {
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: AppTheme.displayTitle(size: fontSize, color: color).copyWith(
          shadows: const <Shadow>[
            Shadow(color: AppTheme.outline, offset: Offset(0, 2.5)),
            Shadow(color: AppTheme.outline, offset: Offset(1.5, 0)),
            Shadow(color: AppTheme.outline, offset: Offset(-1.5, 0)),
            Shadow(color: AppTheme.outline, offset: Offset(0, -1.5)),
          ],
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(
      canvas,
      Offset(center.dx - tp.width / 2, center.dy - tp.height / 2),
    );
  }

  @override
  bool shouldRepaint(covariant ArenaPainter oldDelegate) =>
      oldDelegate.reduceEffects != reduceEffects ||
      oldDelegate.crowdEnergy != crowdEnergy ||
      oldDelegate.leftCrowdRoar != leftCrowdRoar ||
      oldDelegate.rightCrowdRoar != rightCrowdRoar ||
      oldDelegate.state != state;
}
