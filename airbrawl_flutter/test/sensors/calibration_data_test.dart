import 'package:airbrawl/features/sensors/sensor_models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('CalibrationData', () {
    test('round-trips JSON cleanly including punch templates', () {
      const original = CalibrationData(
        noiseBaselineRms: 2.4,
        commuteMode: true,
        sensitivity: 1.25,
        punchTemplates: <PunchKind, Vec3>{
          PunchKind.straight: Vec3(0, 0, 1),
          PunchKind.hook: Vec3(1, 0, 0),
          PunchKind.uppercut: Vec3(0, 1, 0),
        },
        micAmbient: 0.04,
        micBlowMax: 0.35,
        chargeMethod: ChargeMethod.blow,
        nickname: 'NeonBoxer',
        reduceEffects: true,
      );

      final restored = CalibrationData.fromJson(original.toJson());
      expect(restored.noiseBaselineRms, closeTo(2.4, 0.001));
      expect(restored.commuteMode, isTrue);
      expect(restored.sensitivity, closeTo(1.25, 0.001));
      expect(restored.hasPunchTemplates, isTrue);
      expect(restored.micAmbient, closeTo(0.04, 0.001));
      expect(restored.micBlowMax, closeTo(0.35, 0.001));
      expect(restored.chargeMethod, ChargeMethod.blow);
      expect(restored.nickname, 'NeonBoxer');
      expect(restored.reduceEffects, isTrue);
    });
  });
}
