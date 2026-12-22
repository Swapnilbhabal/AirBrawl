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
  });
}
