import 'package:airbrawl/core/config/sensor_config.dart';
import 'package:airbrawl/features/sensors/sensor_models.dart';
import 'package:airbrawl/features/sensors/sensor_processor.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('SensorProcessor', () {
    test(
      'does not emit false punches from sustained low-amplitude vibration',
      () {
        final processor = SensorProcessor();
        int punches = 0;

        for (int i = 0; i < 200; i++) {
          final wave = (i.isEven ? 3.5 : -3.5);
          final res = processor.processSample(
            x: wave,
            y: 1.5,
            z: 2.0,
            timestampMs: i * 16,
          );
          if (res.punch != null) punches++;
        }

        expect(punches, 0);
      },
    );

    test(
      'noise calibration raises effective threshold above baseline * multiplier',
      () {
        const baseline = 5.0;
        const cal = CalibrationData(noiseBaselineRms: baseline);
        expect(
          cal.effectivePunchThreshold,
          closeTo(baseline * SensorConfig.noiseMultiplier, 0.001),
        );

        final processor = SensorProcessor(calibration: cal);
        // 13 m/s^2 is above default floor (11) but below calibrated threshold (16).
        final res = processor.processSample(
          x: 0,
          y: 0,
          z: 13.0,
          timestampMs: 100,
        );
        final follow = processor.processSample(
          x: 0,
          y: 0,
          z: 0.0,
          timestampMs: 200,
        );
        expect(res.punch, isNull);
        expect(follow.punch, isNull);
      },
    );

    test(
      'commute mode raises threshold and enforces minimum flick duration',
      () {
        const cal = CalibrationData(commuteMode: true);
        expect(
          cal.effectivePunchThreshold,
          greaterThanOrEqualTo(SensorConfig.commuteFloorThreshold),
        );

        final processor = SensorProcessor(calibration: cal);
        // Single brief spike (15 ms) barely above threshold should be rejected.
        processor.processSample(x: 0, y: 0, z: 17.0, timestampMs: 0);
        final drop = processor.processSample(
          x: 0,
          y: 0,
          z: 0.0,
          timestampMs: 15,
        );
        expect(drop.punch, isNull);

        // Sustained flick >= 45 ms should trigger.
        PunchEvent? emitted;
        for (int t = 100; t <= 180; t += 20) {
          final r = processor.processSample(
            x: 0,
            y: 0,
            z: 19.0,
            timestampMs: t,
          );
          emitted ??= r.punch;
        }
        expect(emitted, isNotNull);
      },
    );

    test('enforces 250 ms refractory period against echo double-triggers', () {
      final processor = SensorProcessor();
      final punches = <PunchEvent>[];

      // First punch at t=0..100
      for (int t = 0; t <= 100; t += 20) {
        final r = processor.processSample(x: 0, y: 0, z: 22.0, timestampMs: t);
        if (r.punch != null) punches.add(r.punch!);
      }
      // Echo spike 100 ms later (within refractory window)
      for (int t = 180; t <= 260; t += 20) {
        final r = processor.processSample(x: 0, y: 0, z: 22.0, timestampMs: t);
        if (r.punch != null) punches.add(r.punch!);
      }
      expect(punches.length, 1);

      // New punch after refractory window expires (>= 250 ms after emission)
      for (int t = 400; t <= 500; t += 20) {
        final r = processor.processSample(x: 0, y: 0, z: 22.0, timestampMs: t);
        if (r.punch != null) punches.add(r.punch!);
      }
      expect(punches.length, 2);
    });

    test('classifies punch tiers from peak magnitude', () {
      final processor = SensorProcessor();
      expect(processor.classifyTier(13.0), PunchTier.light);
      expect(processor.classifyTier(20.0), PunchTier.medium);
      expect(processor.classifyTier(29.0), PunchTier.heavy);
    });

    test(
      'classifies punch kind using calibrated templates via cosine similarity',
      () {
        final straightTemplate = SensorProcessor.computeTemplateMean(
          const <Vec3>[
            Vec3(0.1, 0.0, 1.0),
            Vec3(-0.05, 0.05, 1.0),
            Vec3(0.0, 0.0, 0.95),
          ],
        );
        final hookTemplate = SensorProcessor.computeTemplateMean(
          const <Vec3>[
            Vec3(1.0, 0.1, 0.2),
            Vec3(0.95, 0.0, 0.25),
            Vec3(1.0, -0.05, 0.1),
          ],
        );
        final uppercutTemplate = SensorProcessor.computeTemplateMean(
          const <Vec3>[
            Vec3(0.0, 1.0, 0.2),
            Vec3(0.05, 0.95, 0.1),
            Vec3(-0.05, 1.0, 0.15),
          ],
        );

        final cal = CalibrationData(
          punchTemplates: <PunchKind, Vec3>{
            PunchKind.straight: straightTemplate,
            PunchKind.hook: hookTemplate,
            PunchKind.uppercut: uppercutTemplate,
          },
        );
        final processor = SensorProcessor(calibration: cal);

        expect(
          processor.classifyKind(const Vec3(0.02, 0.01, 0.99)),
          PunchKind.straight,
        );
        expect(
          processor.classifyKind(const Vec3(0.92, 0.05, 0.22)),
          PunchKind.hook,
        );
        expect(
          processor.classifyKind(const Vec3(0.02, 0.98, 0.12)),
          PunchKind.uppercut,
        );
      },
    );

    test('falls back to dominant-axis classification when uncalibrated', () {
      final processor = SensorProcessor();
      expect(processor.classifyKind(const Vec3(1, 0, 12)), PunchKind.straight);
      expect(processor.classifyKind(const Vec3(14, 2, 1)), PunchKind.hook);
      expect(processor.classifyKind(const Vec3(2, 16, 1)), PunchKind.uppercut);
    });

    test('guard turns ON after 250 ms of stillness and turns OFF on spike', () {
      final processor = SensorProcessor();
      final transitions = <bool>[];

      for (int t = 0; t <= 300; t += 25) {
        final r = processor.processSample(
          x: 0.1,
          y: 0.0,
          z: 0.1,
          timestampMs: t,
        );
        if (r.guardChanged != null) {
          transitions.add(r.guardChanged!.on);
        }
      }
      expect(transitions, <bool>[true]);
      expect(processor.isGuardOn, isTrue);

      final spike = processor.processSample(
        x: 0,
        y: 0,
        z: 12.0,
        timestampMs: 325,
      );
      expect(spike.guardChanged?.on, isFalse);
      expect(processor.isGuardOn, isFalse);
    });

    test('computeNoiseRms ignores NaN and negative entries', () {
      final rms = SensorProcessor.computeNoiseRms(<double>[
        3,
        4,
        double.nan,
        -10,
      ]);
      // sqrt((9 + 16) / 2) = sqrt(12.5)
      expect(rms, closeTo(3.5355, 0.001));
    });
  });
}
