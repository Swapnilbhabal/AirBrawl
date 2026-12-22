import 'dart:async';

import 'package:airbrawl/features/sensors/calibration_store.dart';
import 'package:airbrawl/features/sensors/sensor_input_service.dart';
import 'package:airbrawl/features/sensors/sensor_models.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Singleton [CalibrationStore] backed by `shared_preferences`.
final calibrationStoreProvider = Provider<CalibrationStore>((ref) {
  return CalibrationStore();
});

/// Singleton [SensorInputService] shared across Calibration, Debug Overlay,
/// and (in Phases 2–4) Solo / Arena Controller.
final sensorInputServiceProvider = Provider<SensorInputService>((ref) {
  final service = SensorInputService();
  ref.onDispose(() {
    unawaited(service.dispose());
  });
  return service;
});

/// Persisted [CalibrationData] with explicit loading / success / error states.
class CalibrationNotifier extends AsyncNotifier<CalibrationData> {
  @override
  Future<CalibrationData> build() async {
    final store = ref.watch(calibrationStoreProvider);
    final data = await store.load();
    ref.read(sensorInputServiceProvider).applyCalibration(data);
    return data;
  }

  Future<void> updateCalibration(
    CalibrationData Function(CalibrationData current) updater,
  ) async {
    final current = state.asData?.value ?? const CalibrationData();
    final updated = updater(current);
    state = AsyncData(updated);
    ref.read(sensorInputServiceProvider).applyCalibration(updated);
    await ref.read(calibrationStoreProvider).save(updated);
  }

  Future<void> saveTemplate(PunchKind kind, Vec3 meanDirection) async {
    await updateCalibration((current) {
      final nextTemplates = Map<PunchKind, Vec3>.from(current.punchTemplates);
      nextTemplates[kind] = meanDirection.normalized();
      return current.copyWith(punchTemplates: nextTemplates);
    });
  }

  Future<void> resetTemplates() async {
    await updateCalibration(
      (current) => current.copyWith(punchTemplates: const <PunchKind, Vec3>{}),
    );
  }

  Future<void> resetAll() async {
    const defaults = CalibrationData();
    state = const AsyncData(defaults);
    ref.read(sensorInputServiceProvider).applyCalibration(defaults);
    await ref.read(calibrationStoreProvider).clear();
  }
}

final calibrationProvider =
    AsyncNotifierProvider<CalibrationNotifier, CalibrationData>(
      CalibrationNotifier.new,
    );

/// Controls whether the floating Sensor Debug Overlay is shown (long-press title).
class DebugOverlayVisibleNotifier extends Notifier<bool> {
  @override
  bool build() => false;

  void toggle() => state = !state;
  void setVisible(bool value) => state = value;
}

final debugOverlayVisibleProvider =
    NotifierProvider<DebugOverlayVisibleNotifier, bool>(
      DebugOverlayVisibleNotifier.new,
    );
