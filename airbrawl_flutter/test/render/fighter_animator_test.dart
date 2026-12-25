import 'dart:io';

import 'package:airbrawl/features/engine/core/engine_models.dart';
import 'package:airbrawl/features/engine/render/fighter_animator.dart';
import 'package:airbrawl/features/engine/render/fighter_manifest.dart';
import 'package:airbrawl/features/engine/render/fighter_skin.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('FighterManifest', () {
    test('parses single-pose legacy manifest cleanly', () {
      final m = FighterManifest.tryParseJson('''
      {
        "canvas": [636, 498],
        "anchor": [318, 486],
        "facing": "right",
        "poses": { "idle": true, "jab": true, "ko": false }
      }
      ''');
      expect(m, isNotNull);
      expect(m!.canvasWidth, 636);
      expect(m.canvasHeight, 498);
      expect(m.anchorX, 318);
      expect(m.anchorY, 486);
      expect(m.hasPose('idle'), isTrue);
      expect(m.hasPose('jab'), isTrue);
      expect(m.hasPose('ko'), isFalse);
    });

    test('parses V3.1 frame-sequence manifest actions', () {
      final m = FighterManifest.tryParseJson('''
      {
        "canvas": [640, 500],
        "anchor": [320, 490],
        "standingHeight": 480,
        "actions": {
          "idle": { "frames": 24, "fps": 24, "loop": true },
          "jab": { "frames": 10, "fps": 30, "loop": false, "impactFrame": 5 }
        }
      }
      ''');
      expect(m, isNotNull);
      expect(m!.standingHeight, 480);
      expect(m.actionMeta('idle')?.isSequence, isTrue);
      expect(m.actionMeta('idle')?.loop, isTrue);
      expect(m.actionMeta('jab')?.impactFrame, 5);
      expect(
        FighterManifest.sequenceFramePath('blaze', 'jab', 5),
        'assets/fighters/blaze/jab/05.png',
      );
    });
  });

  group('FighterAnimator', () {
    test('maps impactFrame onto exact engine hitProgress tick', () {
      const meta = FighterActionMeta(
        frames: 10,
        fps: 30,
        loop: false,
        impactFrame: 5,
      );
      expect(
        FighterAnimator.computeSequenceFrameIndex(
          meta: meta,
          timeSec: 0,
          poseProgress: 0.0,
          hitProgress: 0.35,
        ),
        0,
      );
      expect(
        FighterAnimator.computeSequenceFrameIndex(
          meta: meta,
          timeSec: 0,
          poseProgress: 0.35,
          hitProgress: 0.35,
        ),
        5,
      );
      expect(
        FighterAnimator.computeSequenceFrameIndex(
          meta: meta,
          timeSec: 0,
          poseProgress: 1.0,
          hitProgress: 0.35,
        ),
        9,
      );
    });

    test('fallback chain prefers sequence -> single pose -> procedural', () {
      final manifest = FighterManifest.tryParseJson('''
      {
        "canvas": [636, 498],
        "anchor": [318, 486],
        "actions": {
          "jab": { "frames": 10, "fps": 30, "loop": false, "impactFrame": 5 }
        }
      }
      ''')!;
      const animator = FighterAnimator();

      final seq = animator.resolve(
        pose: VisualPose.straight,
        timeSec: 0,
        poseProgress: 0.35,
        manifest: manifest,
        hasSequenceFrame: (action, idx) => action == 'jab' && idx == 5,
        hasSinglePose: (_) => true,
      );
      expect(seq.kind, ResolvedClipKind.sequenceFrame);
      expect(seq.frameIndex, 5);

      final single = animator.resolve(
        pose: VisualPose.straight,
        timeSec: 0,
        poseProgress: 0.35,
        manifest: manifest,
        hasSequenceFrame: (_, _) => false,
        hasSinglePose: (name) => name == 'jab',
      );
      expect(single.kind, ResolvedClipKind.singlePose);
      expect(single.actionName, 'jab');

      final fallback = animator.resolve(
        pose: VisualPose.straight,
        timeSec: 0,
        poseProgress: 0.35,
        manifest: manifest,
        hasSequenceFrame: (_, _) => false,
        hasSinglePose: (_) => false,
      );
      expect(fallback.kind, ResolvedClipKind.proceduralFallback);
    });

    test(
      'never emits duplicate afterimage silhouettes on any pose',
      () {
        const animator = FighterAnimator();

        ResolvedFighterFrame resolveFor(
          VisualPose pose, {
          double progress = 0.3,
          bool active = false,
        }) {
          return animator.resolve(
            pose: pose,
            timeSec: 1.0,
            poseProgress: progress,
            isActiveStrike: active,
            manifest: null,
            hasSequenceFrame: (_, _) => false,
            hasSinglePose: (_) => true,
          );
        }

        for (final pose in VisualPose.values) {
          expect(
            resolveFor(pose, progress: 0.3, active: true).showAfterimage,
            isFalse,
            reason: 'Expected no duplicate afterimage for $pose',
          );
        }
      },
    );

    test(
      'resolvePoseProgress advances FORWARD from 0 to 1 as poseTicks counts down',
      () {
        final f = FighterState(side: FighterSide.left, name: 'BLAZE');
        f.pose = FighterPose.idle;
        expect(resolvePoseProgress(f), 0.0);

        f.pose = FighterPose.punchActive;
        f.poseDurationTicks = 3;
        f.poseTicks = 3;
        expect(resolvePoseProgress(f), 0.0);
        f.poseTicks = 2;
        expect(resolvePoseProgress(f), closeTo(1 / 3, 0.01));
        f.poseTicks = 1;
        expect(resolvePoseProgress(f), closeTo(2 / 3, 0.01));
        f.poseTicks = 0;
        expect(resolvePoseProgress(f), 1.0);

        // Hurt hit-flash fires on the FIRST frames of impact (low progress)
        f.pose = FighterPose.hurt;
        f.poseDurationTicks = 10;
        f.poseTicks = 10;
        expect(resolvePoseProgress(f), 0.0);
        f.poseTicks = 5;
        expect(resolvePoseProgress(f), closeTo(0.5, 0.01));
        f.poseTicks = 0;
        expect(resolvePoseProgress(f), 1.0);
      },
    );

    test(
      'parses V6 per-character sequences and per-action wide beam canvas',
      () {
        final m = FighterManifest.tryParseJson('''
      {
        "canvas": [512, 448],
        "anchor": [256, 434],
        "standingHeight": 328,
        "characters": {
          "blaze": {
            "actions": {
              "idle": { "frames": 12, "fps": 10, "loop": true, "canvas": [512, 448], "anchor": [256, 434] },
              "roar_release": { "frames": 13, "fps": 16, "loop": false, "canvas": [720, 448], "anchor": [190, 434], "impactFrame": 4 }
            }
          },
          "voltage": {
            "actions": {
              "idle": { "frames": 10, "fps": 10, "loop": true, "canvas": [512, 448], "anchor": [256, 434] },
              "roar_release": { "frames": 10, "fps": 16, "loop": false, "canvas": [720, 448], "anchor": [190, 434], "impactFrame": 4 }
            }
          }
        }
      }
      ''');
        expect(m, isNotNull);
        expect(m!.actionMetaFor('blaze', 'idle')?.frames, 12);
        expect(m.actionMetaFor('voltage', 'idle')?.frames, 10);
        expect(m.actionMetaFor('blaze', 'roar_release')?.canvasWidth, 720);
        expect(m.actionMetaFor('blaze', 'roar_release')?.anchorX, 190);
        expect(m.actionMetaFor('blaze', 'roar_release')?.anchorY, 434);
        expect(m.actionMetaFor('voltage', 'roar_release')?.anchorY, 434);
        // Falls back safely when action absent
        expect(m.actionMetaFor('blaze', 'nonexistent'), isNull);
      },
    );

    test('looping sequences wrap cleanly and never mark complete', () {
      final manifest = FighterManifest.tryParseJson('''
      {
        "canvas": [512, 448],
        "anchor": [256, 434],
        "characters": {
          "blaze": {
            "actions": {
              "idle": { "frames": 12, "fps": 10, "loop": true }
            }
          }
        }
      }
      ''')!;
      const animator = FighterAnimator();
      final f0 = animator.resolve(
        pose: VisualPose.idle,
        timeSec: 0.0,
        poseProgress: 0.0,
        character: 'blaze',
        manifest: manifest,
        hasSequenceFrame: (_, _) => true,
        hasSinglePose: (_) => false,
      );
      final f5 = animator.resolve(
        pose: VisualPose.idle,
        timeSec: 0.5,
        poseProgress: 0.0,
        character: 'blaze',
        manifest: manifest,
        hasSequenceFrame: (_, _) => true,
        hasSinglePose: (_) => false,
      );
      final fWrap = animator.resolve(
        pose: VisualPose.idle,
        timeSec: 1.2,
        poseProgress: 0.0,
        character: 'blaze',
        manifest: manifest,
        hasSequenceFrame: (_, _) => true,
        hasSinglePose: (_) => false,
      );
      expect(f0.frameIndex, 0);
      expect(f5.frameIndex, 5);
      expect(fWrap.frameIndex, 0);
      expect(f0.isComplete, isFalse);
      expect(f5.isComplete, isFalse);
      expect(fWrap.isComplete, isFalse);
    });

    test('one-shot ko holds last frame and reports completion', () {
      final manifest = FighterManifest.tryParseJson('''
      {
        "canvas": [512, 448],
        "anchor": [256, 434],
        "characters": {
          "voltage": {
            "actions": {
              "ko": { "frames": 13, "fps": 14, "loop": false, "holdLastFrame": true }
            }
          }
        }
      }
      ''')!;
      const animator = FighterAnimator();
      final mid = animator.resolve(
        pose: VisualPose.ko,
        timeSec: 0.0,
        poseProgress: 0.5,
        character: 'voltage',
        manifest: manifest,
        hasSequenceFrame: (_, _) => true,
        hasSinglePose: (_) => false,
      );
      final end = animator.resolve(
        pose: VisualPose.ko,
        timeSec: 0.0,
        poseProgress: 1.0,
        character: 'voltage',
        manifest: manifest,
        hasSequenceFrame: (_, _) => true,
        hasSinglePose: (_) => false,
      );
      expect(mid.frameIndex, 6);
      expect(mid.isComplete, isFalse);
      expect(end.frameIndex, 12);
      expect(end.isComplete, isTrue);
    });

    test(
      'action candidates use stable idle.png and map all remaining 13 V7 HD poses',
      () {
        for (final t in const <double>[0.0, 1.0, 2.6, 3.7, 10.0]) {
          expect(
            FighterAnimator.candidateActionNames(VisualPose.idle, timeSec: t),
            const <String>['idle'],
          );
        }
        expect(
          FighterAnimator.candidateActionNames(VisualPose.charge).first,
          'charge',
        );
        expect(
          FighterAnimator.candidateActionNames(VisualPose.release).first,
          'roar',
        );
        expect(
          FighterAnimator.candidateActionNames(VisualPose.taunt).first,
          'taunt',
        );
        expect(
          FighterAnimator.candidateActionNames(VisualPose.cross).first,
          'cross',
        );
        expect(
          FighterAnimator.candidateActionNames(VisualPose.run).first,
          'run',
        );
        expect(
          FighterAnimator.candidateActionNames(VisualPose.hook),
          containsAllInOrder(<String>['hook', 'cross', 'jab']),
        );
      },
    );

    test(
      'idle transform keeps constant scale, zero horizontal drift, and subtle vertical bob',
      () {
        const animator = FighterAnimator();
        for (final t in const <double>[0.0, 0.25, 0.5, 1.0, 2.3, 4.7]) {
          final frame = animator.resolve(
            pose: VisualPose.idle,
            timeSec: t,
            poseProgress: 0.0,
            manifest: null,
            hasSequenceFrame: (_, _) => false,
            hasSinglePose: (name) => name == 'idle',
          );
          expect(frame.actionName, 'idle');
          expect(frame.scaleX, 1.0);
          expect(frame.scaleY, 1.0);
          expect(frame.offsetX, 0.0);
          expect(frame.rotationRad, 0.0);
          expect(frame.offsetY, inInclusiveRange(-2.01, 0.01));
        }
      },
    );

    test(
      'action priority favors intro taunt, match result, KO, and victory',
      () {
        final left = FighterState(side: FighterSide.left, name: 'BLAZE');
        final right = FighterState(side: FighterSide.right, name: 'VOLTAGE');
        final state = MatchState(
          seed: 42,
          left: left,
          right: right,
          roundDurationTicks: 1800,
          roundsToWin: 2,
        );

        state.phase = MatchPhase.intro;
        left.pose = FighterPose.hurt;
        expect(
          resolveVisualPose(fighter: left, matchState: state),
          VisualPose.taunt,
        );

        state.phase = MatchPhase.matchOver;
        state.winnerSide = FighterSide.left;
        left.pose = FighterPose.idle;
        right.pose = FighterPose.ko;
        expect(
          resolveVisualPose(fighter: left, matchState: state),
          VisualPose.victory,
        );
        expect(
          resolveVisualPose(fighter: right, matchState: state),
          VisualPose.ko,
        );

        right.pose = FighterPose.idle;
        expect(
          resolveVisualPose(fighter: right, matchState: state),
          VisualPose.defeat,
        );

        state.phase = MatchPhase.fighting;
        left.pose = FighterPose.charging;
        expect(
          resolveVisualPose(fighter: left, matchState: state),
          VisualPose.charge,
        );
        left.pose = FighterPose.blasting;
        expect(
          resolveVisualPose(fighter: left, matchState: state),
          VisualPose.release,
        );
        left.pose = FighterPose.guard;
        expect(
          resolveVisualPose(fighter: left, matchState: state),
          VisualPose.guard,
        );
      },
    );

    test(
      'V7 HD assets/fighters/manifest.json defines 13 poses (no idle2) with per-pose ground anchors',
      () {
        final file = File('assets/fighters/manifest.json');
        if (!file.existsSync()) return;
        final manifest = FighterManifest.tryParseJson(file.readAsStringSync());
        expect(manifest, isNotNull);
        expect(manifest!.canvasWidth, 636);
        expect(manifest.canvasHeight, 498);
        expect(manifest.standingHeight, 460);
        expect(manifest.hasPose('idle2'), isFalse);
        expect(manifest.characters, isEmpty);
        expect(manifest.actions, isEmpty);

        const requiredPoses = <String>[
          'idle',
          'run',
          'jab',
          'cross',
          'hook',
          'uppercut',
          'guard',
          'hurt',
          'ko',
          'victory',
          'charge',
          'roar',
          'taunt',
        ];
        for (final p in requiredPoses) {
          expect(manifest.hasPose(p), isTrue, reason: 'Missing pose $p');
          expect(
            File('assets/fighters/blaze/$p.png').existsSync(),
            isTrue,
            reason: 'Missing blaze/$p.png',
          );
          expect(
            File('assets/fighters/voltage/$p.png').existsSync(),
            isTrue,
            reason: 'Missing voltage/$p.png',
          );
        }

        // Verify corrected outlier ground anchors are parsed from manifest
        expect(manifest.poseAnchorFor('blaze', 'ko').y, 389);
        expect(manifest.poseAnchorFor('voltage', 'guard').y, 452);
        expect(manifest.poseAnchorFor('voltage', 'jab').x, 372);

        // Confirm no failed video-extracted folders exist
        for (final charName in const <String>['blaze', 'voltage']) {
          final subDirs = Directory(
            'assets/fighters/$charName',
          ).listSync().whereType<Directory>().toList();
          expect(
            subDirs,
            isEmpty,
            reason: 'Unexpected video sequence directory under $charName',
          );
        }
      },
    );

    test(
      'resolveVisualPose alternates straight jab and cross across combos',
      () {
        final left = FighterState(side: FighterSide.left, name: 'BLAZE');
        final right = FighterState(side: FighterSide.right, name: 'VOLTAGE');
        final state = MatchState(
          seed: 7,
          left: left,
          right: right,
          roundDurationTicks: 1800,
          roundsToWin: 2,
        );
        state.phase = MatchPhase.fighting;
        left.pose = FighterPose.punchActive;
        left.activePunch = PunchKind.straight;

        left.comboCount = 0;
        expect(
          resolveVisualPose(fighter: left, matchState: state),
          VisualPose.straight,
        );
        left.comboCount = 1;
        expect(
          resolveVisualPose(fighter: left, matchState: state),
          VisualPose.cross,
        );
        left.activePunch = PunchKind.hook;
        expect(
          resolveVisualPose(fighter: left, matchState: state),
          VisualPose.hook,
        );
        left.activePunch = PunchKind.uppercut;
        expect(
          resolveVisualPose(fighter: left, matchState: state),
          VisualPose.uppercut,
        );
      },
    );
  });
}
