import 'package:airbrawl/features/sensors/mic_level_processor.dart';
import 'package:airbrawl/features/sensors/sensor_models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('MicLevelProcessor', () {
    test('clamps ambient quiet noise below gate to 0', () {
      final ambient = MicLevelProcessor.computeAmbient(<double>[
        0.04,
        0.05,
        0.06,
      ]);
      final mic = MicLevelProcessor(ambient: ambient);
      final out = mic.processRawRms(
        0.065,
      ); // below ambient (0.05) + gate (0.03)
      expect(out, 0.0);
    });

    test('uses fast attack and slow release smoothing', () {
      final mic = MicLevelProcessor(ambient: 0.0);
      final attack = mic.processRawRms(0.35); // loud jump
      expect(attack, greaterThan(0.5));

      final release = mic.processRawRms(0.0); // sudden drop
      expect(release, greaterThan(0.3));
      expect(release, lessThan(attack));
    });

    test('blow calibration rescales dynamic range', () {
      final blowMax = MicLevelProcessor.computeBlowMax(
        <double>[0.05, 0.1, 0.12, 0.14, 0.15, 0.16, 0.18, 0.2, 0.2, 0.9],
      );
      expect(blowMax, closeTo(0.9, 0.001));

      final mic = MicLevelProcessor(
        ambient: 0.02,
        blowMax: 0.18,
        chargeMethod: ChargeMethod.blow,
      );
      double last = 0.0;
      for (int i = 0; i < 8; i++) {
        last = mic.processRawRms(0.18);
      }
      expect(last, closeTo(1.0, 0.02));
    });

    test('computes charge window power as 0.6 * peak + 0.4 * average', () {
      final mic = MicLevelProcessor(ambient: 0.0);
      mic.startChargeWindow();
      mic.processRawRms(0.4); // reaches ~0.65
      final peak1 = mic.chargePeak;
      mic.processRawRms(0.0);
      final expected = (0.6 * mic.chargePeak + 0.4 * mic.chargeAverage).clamp(
        0.0,
        1.0,
      );
      expect(peak1, greaterThan(0.0));
      expect(mic.endChargeWindow(), closeTo(expected, 0.0001));
    });

    test('handles NaN and out-of-range inputs safely', () {
      final mic = MicLevelProcessor();
      expect(mic.processRawRms(double.nan), inInclusiveRange(0.0, 1.0));
      expect(mic.processRawRms(-5.0), inInclusiveRange(0.0, 1.0));
      expect(mic.processRawRms(99.0), inInclusiveRange(0.0, 1.0));
    });

    test('maps linear RMS to dBFS and normalized 0..1 level cleanly', () {
      expect(MicLevelProcessor.linearRmsToDbfs(1.0), closeTo(0.0, 0.01));
      expect(MicLevelProcessor.linearRmsToDbfs(0.1), closeTo(-20.0, 0.1));
      expect(MicLevelProcessor.linearRmsToDbfs(0.0), -90.0);

      // floor = ambient(-46) + 6 = -40 dB; default ceiling = -10 dB
      expect(
        MicLevelProcessor.dbfsToNormalizedLevel(
          currentDb: -42.0,
          ambientDb: -46.0,
        ),
        0.0,
      );
      expect(
        MicLevelProcessor.dbfsToNormalizedLevel(
          currentDb: -25.0,
          ambientDb: -46.0,
        ),
        closeTo(0.5, 0.001),
      );
      expect(
        MicLevelProcessor.dbfsToNormalizedLevel(
          currentDb: -5.0,
          ambientDb: -46.0,
        ),
        1.0,
      );
    });
  });

  group('Dual-feature voice + air-blow DSP (calibrated from SM_M315F logs)', () {
    test(
      'auto-calibration uses 55th-percentile floor and finishes on safety timeout',
      () {
        final mic = MicLevelProcessor();
        mic.beginAutoCalibration(durationMs: 600, nowMs: 1000);
        // Simulate quiet Galaxy M31 room + BGM (~0.008 RMS => -41.9 dBFS).
        for (int i = 0; i < 6; i++) {
          mic.processFrameFeatures(
            rms: 0.008,
            zcr: 0.05,
            crestFactor: 2.0,
            timestampMs: 1000 + i * 80,
          );
        }
        expect(mic.isAutoCalibrating, isTrue);
        mic.finishCalibrationNow();
        expect(mic.isAutoCalibrating, isFalse);
        expect(mic.noiseFloorDbfs, closeTo(-41.9, 1.5));
      },
    );

    test(
      'rejects quiet room, speaker BGM, and sharp clicks; detects shout & blow',
      () {
        final mic = MicLevelProcessor();

        // Quiet room (0.006 RMS) & typical BGM speaker bleed (0.045 RMS) -> 0!
        expect(
          mic.processFrameFeatures(rms: 0.006, zcr: 0.05, crestFactor: 2.0),
          0.0,
        );
        expect(
          mic.processFrameFeatures(rms: 0.045, zcr: 0.08, crestFactor: 2.2),
          0.0,
        );
        expect(mic.detectedKind, MicInputKind.none);

        // Sharp click/impact (high crest factor > 5.2) -> rejected!
        expect(
          mic.processFrameFeatures(rms: 0.25, zcr: 0.20, crestFactor: 7.5),
          0.0,
        );
        expect(mic.detectedKind, MicInputKind.none);

        // Deliberate air blow (0.09 RMS, high broadband ZCR >= 0.14) -> BLOW!
        double blowLevel = 0.0;
        for (int i = 0; i < 4; i++) {
          blowLevel = mic.processFrameFeatures(
            rms: 0.09,
            zcr: 0.24,
            crestFactor: 2.1,
            timestampMs: 1000 + i * 80,
          );
        }
        expect(mic.detectedKind, MicInputKind.blow);
        expect(blowLevel, greaterThan(0.25));

        // Loud voice shout (0.28 RMS, typical vocal ZCR 0.07) -> VOICE!
        final voiceMic = MicLevelProcessor();
        double voiceLevel = 0.0;
        for (int i = 0; i < 4; i++) {
          voiceLevel = voiceMic.processFrameFeatures(
            rms: 0.28,
            zcr: 0.07,
            crestFactor: 2.5,
            timestampMs: 1000 + i * 80,
          );
        }
        expect(voiceMic.detectedKind, MicInputKind.voice);
        expect(voiceLevel, greaterThan(0.50));
      },
    );

    test(
      'rolling floor tracks continuous BGM upward so music stays silent',
      () {
        final mic = MicLevelProcessor();
        double out = 0.0;
        for (int i = 0; i < 16; i++) {
          out = mic.processFrameFeatures(
            rms: 0.04,
            zcr: 0.06,
            crestFactor: 2.0,
            timestampMs: 100 + i * 80,
          );
        }
        expect(out, 0.0);
        expect(mic.noiseFloorDbfs, greaterThan(-45.0));
      },
    );

    test(
      'RoarMicTrigger enforces dual gate, canAutoArm, 180ms hold, and 650ms release',
      () {
        final trigger = RoarMicTrigger();

        // Blocked while !isSuperReady or !canAutoArm
        expect(
          trigger.update(
            level: 0.9,
            rawRms: 0.3,
            minTriggerRms: 0.095,
            isSuperReady: true,
            isCharging: false,
            timestampMs: 100,
            canAutoArm: false,
          ),
          RoarMicEvent.none,
        );

        // Sustained shout (>=180ms, level >=0.25, rawRms >=0.095) -> START!
        expect(
          trigger.update(
            level: 0.5,
            rawRms: 0.25,
            minTriggerRms: 0.095,
            isSuperReady: true,
            isCharging: false,
            timestampMs: 1000,
          ),
          RoarMicEvent.none,
        );
        expect(
          trigger.update(
            level: 0.5,
            rawRms: 0.25,
            minTriggerRms: 0.095,
            isSuperReady: true,
            isCharging: false,
            timestampMs: 1120, // only 120ms
          ),
          RoarMicEvent.none,
        );
        expect(
          trigger.update(
            level: 0.5,
            rawRms: 0.25,
            minTriggerRms: 0.095,
            isSuperReady: true,
            isCharging: false,
            timestampMs: 1200, // 200ms -> START!
          ),
          RoarMicEvent.start,
        );

        // Quiet for < 650ms -> stays charging.
        expect(
          trigger.update(
            level: 0.02,
            rawRms: 0.01,
            minTriggerRms: 0.095,
            isSuperReady: false,
            isCharging: true,
            timestampMs: 1500,
          ),
          RoarMicEvent.none,
        );

        // Quiet for >= 650ms -> RELEASE!
        expect(
          trigger.update(
            level: 0.02,
            rawRms: 0.01,
            minTriggerRms: 0.095,
            isSuperReady: false,
            isCharging: true,
            timestampMs: 2200,
          ),
          RoarMicEvent.release,
        );
      },
    );
  });
}
