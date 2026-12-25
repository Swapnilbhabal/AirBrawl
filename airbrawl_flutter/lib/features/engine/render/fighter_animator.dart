import 'dart:math' as math;

import 'package:airbrawl/features/engine/render/fighter_manifest.dart';
import 'package:airbrawl/features/engine/render/fighter_skin.dart';

/// Render source resolved by [FighterAnimator] for a single frame.
enum ResolvedClipKind { sequenceFrame, singlePose, proceduralFallback }

/// Pure Dart engine-to-clip timing output for one fighter frame.
class ResolvedFighterFrame {
  const ResolvedFighterFrame({
    required this.kind,
    required this.actionName,
    required this.frameIndex,
    required this.offsetX,
    required this.offsetY,
    required this.rotationRad,
    required this.scaleX,
    required this.scaleY,
    required this.hitFlash,
    required this.showAfterimage,
    this.isComplete = false,
    this.actionMeta,
  });

  final ResolvedClipKind kind;
  final String actionName;
  final int frameIndex;
  final double offsetX;
  final double offsetY;
  final double rotationRad;
  final double scaleX;
  final double scaleY;
  final bool hitFlash;
  final bool showAfterimage;

  /// `true` when a non-looping sequence clip has reached its final frame.
  final bool isComplete;

  /// Resolved metadata when [kind] is [ResolvedClipKind.sequenceFrame].
  final FighterActionMeta? actionMeta;
}

/// Maps engine [VisualPose] & normalized `poseProgress` onto either:
/// 1. Frame sequence (`assets/fighters/<char>/<action>/<NN>.png`) — stretching
///    windup/active/recovery playback so `impactFrame` lands exactly on the
///    engine's hit tick,
/// 2. Single pose PNG (`assets/fighters/<char>/<pose>.png`), or
/// 3. Procedural skin fallback.
///
/// Pure Dart & unit-testable (no Flutter imports).
class FighterAnimator {
  const FighterAnimator({this.timeScale = 1.0});

  final double timeScale;

  /// Canonical action clip name priority list for a given [VisualPose].
  static List<String> candidateActionNames(
    VisualPose pose, {
    double timeSec = 0.0,
  }) => switch (pose) {
    // Stable HD `idle.png` only (zero image swapping or height jumps).
    VisualPose.idle => const <String>['idle'],
    VisualPose.run => const <String>['run', 'idle'],
    VisualPose.taunt => const <String>['taunt', 'idle'],
    VisualPose.windup => const <String>['guard', 'idle'],
    VisualPose.straight => const <String>['jab'],
    VisualPose.cross => const <String>['cross', 'jab'],
    VisualPose.hook => const <String>['hook', 'cross', 'jab'],
    VisualPose.uppercut => const <String>['uppercut', 'cross'],
    VisualPose.guard => const <String>['guard'],
    VisualPose.hurt || VisualPose.fizzle => const <String>['hurt', 'hit'],
    VisualPose.ko => const <String>['ko', 'hurt'],
    VisualPose.defeat => const <String>['ko', 'hurt'],
    VisualPose.victory => const <String>['victory', 'idle'],
    VisualPose.charge => const <String>['charge', 'guard'],
    VisualPose.release => const <String>['roar', 'cross', 'jab'],
  };

  /// Computes the exact frame index inside a [FighterActionMeta] clip.
  ///
  /// For non-looping attack clips with `impactFrame`, maps normalized
  /// `poseProgress` (`0..1`) where the engine's hit occurs at [hitProgress]
  /// (`0.35` by default) so `impactFrame` lands **exactly** on the hit tick.
  static int computeSequenceFrameIndex({
    required FighterActionMeta meta,
    required double timeSec,
    required double poseProgress,
    double hitProgress = 0.35,
    double timeScale = 1.0,
  }) {
    final maxIdx = meta.frames - 1;
    if (maxIdx <= 0) return 0;

    if (meta.loop) {
      final idx = (timeSec * timeScale * meta.fps).floor() % meta.frames;
      return idx < 0 ? idx + meta.frames : idx;
    }

    final p = poseProgress.clamp(0.0, 1.0);
    if (meta.holdLastFrame && p >= 1.0) return maxIdx;
    final impact = meta.impactFrame;
    if (impact != null && impact > 0 && impact < maxIdx) {
      final hp = hitProgress.clamp(0.05, 0.95);
      if (p <= hp) {
        final t = p / hp;
        return (t * impact).round().clamp(0, impact);
      }
      final t = (p - hp) / (1.0 - hp);
      return (impact + t * (maxIdx - impact)).round().clamp(impact, maxIdx);
    }

    final raw = (p * maxIdx).round();
    return raw.clamp(0, maxIdx);
  }

  /// Resolves the best available visual source + spring/juice transform.
  ResolvedFighterFrame resolve({
    required VisualPose pose,
    required double timeSec,
    required double poseProgress,
    bool isActiveStrike = false,
    String? character,
    required FighterManifest? manifest,
    required bool Function(String actionName, int frameIndex) hasSequenceFrame,
    required bool Function(String poseName) hasSinglePose,
  }) {
    final candidates = candidateActionNames(pose, timeSec: timeSec);
    String chosenAction = candidates.first;
    ResolvedClipKind kind = ResolvedClipKind.proceduralFallback;
    int frameIndex = 0;
    bool isComplete = false;
    FighterActionMeta? chosenMeta;

    if (manifest != null) {
      // 1. Prefer frame sequence when present in manifest & loaded
      for (final name in candidates) {
        final meta = character != null
            ? manifest.actionMetaFor(character, name)
            : manifest.actionMeta(name);
        if (meta != null && meta.isSequence) {
          final idx = computeSequenceFrameIndex(
            meta: meta,
            timeSec: timeSec,
            poseProgress: poseProgress,
            timeScale: timeScale,
          );
          if (hasSequenceFrame(name, idx)) {
            chosenAction = name;
            frameIndex = idx;
            kind = ResolvedClipKind.sequenceFrame;
            chosenMeta = meta;
            isComplete = !meta.loop && poseProgress >= 1.0;
            break;
          }
        }
      }
    }

    // 2. Fallback to single pose PNG
    if (kind == ResolvedClipKind.proceduralFallback) {
      for (final name in candidates) {
        if (hasSinglePose(name)) {
          chosenAction = name;
          kind = ResolvedClipKind.singlePose;
          break;
        }
      }
    }

    // Secondary squash/stretch, lunge, arc, flash & afterimage transforms
    final p = poseProgress.clamp(0.0, 1.0);
    double ox = 0.0;
    double oy = 0.0;
    double rot = 0.0;
    double sx = 1.0;
    double sy = 1.0;
    bool hitFlash = false;
    bool afterimage = false;

    switch (pose) {
      case VisualPose.idle:
        // Constant scale (1.0, 1.0), zero horizontal drift, subtle smooth
        // vertical breathing bob (0 .. -2.0 px) with no anatomy distortion.
        final b = math.sin(timeSec * 1.1 * math.pi * 2);
        oy = -2.0 * (0.5 + 0.5 * b);
        break;
      case VisualPose.run:
        final stride = math.sin(timeSec * 3.5 * math.pi * 2);
        oy = -stride.abs() * 4.0;
        ox = 3.0 * stride;
        break;
      case VisualPose.taunt:
        final t = math.sin(timeSec * 2.8 * math.pi * 2);
        oy = -math.max(0.0, t) * 6.0;
        sy = 1.0 + 0.015 * t;
        break;
      case VisualPose.windup:
        // Slight anticipation lean back before launching forward
        ox = -3.0 * (1.0 - p);
        rot = (-2.2 * (1.0 - p)) * math.pi / 180.0;
        sy = 0.985;
        sx = 1.01;
        break;
      case VisualPose.straight:
      case VisualPose.cross:
        // World posX already drives real forward contact — keep pixel nudge subtle
        final snap = isActiveStrike ? 1.0 : (1.0 - p).clamp(0.0, 1.0);
        ox = 4.0 * snap;
        sx = 1.0 + (isActiveStrike ? 0.015 : 0.0);
        sy = 1.0 - (isActiveStrike ? 0.010 : 0.0);
        afterimage = false;
        break;
      case VisualPose.hook:
        final snap = isActiveStrike ? 1.0 : (1.0 - p).clamp(0.0, 1.0);
        ox = 4.0 * snap;
        rot = (-2.5 + 5.0 * p) * math.pi / 180.0;
        sx = 1.0 + (isActiveStrike ? 0.012 : 0.0);
        afterimage = false;
        break;
      case VisualPose.uppercut:
        final lift = isActiveStrike ? 1.0 : math.sin(p * math.pi);
        oy = -14.0 * lift;
        sy = isActiveStrike ? 1.02 : 1.0;
        sx = isActiveStrike ? 0.99 : 1.0;
        afterimage = false;
        break;
      case VisualPose.guard:
        sy = 0.992 + 0.006 * math.sin(timeSec * 2.0 * math.pi);
        break;
      case VisualPose.hurt:
      case VisualPose.fizzle:
        final recoil = (1.0 - p).clamp(0.0, 1.0);
        ox = -6.0 * recoil;
        rot = -3.5 * recoil * math.pi / 180.0;
        // Hit-flash triggers cleanly on the FIRST frames of impact (p near 0.0)
        hitFlash = pose == VisualPose.hurt && p < 0.28;
        break;
      case VisualPose.ko:
      case VisualPose.defeat:
        final bounce = p < 0.35 ? math.sin(p / 0.35 * math.pi) * -18.0 : 0.0;
        ox = -12.0 * math.min(1.0, p * 1.4);
        oy = bounce;
        break;
      case VisualPose.victory:
        final hop = math.max(0.0, math.sin(timeSec * 2.4 * math.pi * 2));
        oy = -hop * 10.0;
        sy = 1.0 + hop * 0.015;
        break;
      case VisualPose.charge:
        sy = 0.97;
        sx = 1.015;
        ox = math.sin(timeSec * 60.0) * 1.5;
        oy = math.cos(timeSec * 55.0) * 1.0;
        break;
      case VisualPose.release:
        ox = 6.0;
        sx = 1.015;
        sy = 0.99;
        afterimage = false;
        break;
    }

    return ResolvedFighterFrame(
      kind: kind,
      actionName: chosenAction,
      frameIndex: frameIndex,
      offsetX: ox,
      offsetY: oy,
      rotationRad: rot,
      scaleX: sx,
      scaleY: sy,
      hitFlash: hitFlash,
      showAfterimage: afterimage,
      isComplete: isComplete,
      actionMeta: chosenMeta,
    );
  }
}
