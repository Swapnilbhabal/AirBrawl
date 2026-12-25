import 'dart:ui' as ui;

import 'package:airbrawl/features/engine/render/fighter_skin.dart';
import 'package:airbrawl/features/engine/render/sprite_fighter_skin.dart';
// Serverpod's Flutter packages still build on package:flutter/material.dart.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _SpyFighterSkin implements FighterSkin {
  int paintFighterCalls = 0;
  int paintPortraitCalls = 0;

  @override
  void paintFighter(FighterDrawContext ctx) {
    paintFighterCalls++;
  }

  @override
  void paintPortrait({
    required Canvas canvas,
    required Rect rect,
    required FighterArchetype archetype,
    required bool hurt,
  }) {
    paintPortraitCalls++;
  }
}

void main() {
  group('SpriteFighterSkin legacy-flash prevention', () {
    test('shared instance disables procedural fallback by default', () {
      expect(SpriteFighterSkin.shared.allowProceduralFallback, isFalse);
    });

    test(
      'never draws legacy fallback skin while sprite images are unloaded',
      () {
        final spy = _SpyFighterSkin();
        final skin = SpriteFighterSkin(fallback: spy);
        final recorder = ui.PictureRecorder();
        final canvas = Canvas(recorder);

        skin.paintFighter(
          FighterDrawContext(
            canvas: canvas,
            feetCenter: const Offset(100, 200),
            scale: 150,
            facing: 1.0,
            archetype: FighterArchetype.blaze,
            pose: VisualPose.idle,
            timeSec: 0.0,
          ),
        );
        skin.paintPortrait(
          canvas: canvas,
          rect: const Rect.fromLTWH(0, 0, 48, 48),
          archetype: FighterArchetype.voltage,
          hurt: false,
        );
        recorder.endRecording();

        expect(spy.paintFighterCalls, 0);
        expect(spy.paintPortraitCalls, 0);
        expect(skin.hasRequiredShowcaseSprites, isFalse);
      },
    );

    test('explicitly opting into allowProceduralFallback invokes fallback', () {
      final spy = _SpyFighterSkin();
      final skin = SpriteFighterSkin(
        fallback: spy,
        allowProceduralFallback: true,
      );
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);

      skin.paintFighter(
        FighterDrawContext(
          canvas: canvas,
          feetCenter: const Offset(100, 200),
          scale: 150,
          facing: 1.0,
          archetype: FighterArchetype.blaze,
          pose: VisualPose.idle,
          timeSec: 0.0,
        ),
      );
      recorder.endRecording();

      expect(spy.paintFighterCalls, 1);
    });
  });
}
