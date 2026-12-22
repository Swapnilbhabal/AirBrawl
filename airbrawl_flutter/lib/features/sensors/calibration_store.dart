import 'dart:convert';

import 'package:airbrawl/features/sensors/sensor_models.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Persists numeric calibration profiles and local player preferences on device.
class CalibrationStore {
  static const String _calibrationKey = 'airbrawl_calibration_v1';

  Future<CalibrationData> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_calibrationKey);
    if (raw == null || raw.isEmpty) {
      return const CalibrationData();
    }
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<Object?, Object?>) {
        final typed = <String, Object?>{};
        for (final entry in decoded.entries) {
          if (entry.key is String) {
            typed[entry.key as String] = entry.value;
          }
        }
        return CalibrationData.fromJson(typed);
      }
    } catch (_) {
      // Corrupted local preference: fall back safely to defaults.
    }
    return const CalibrationData();
  }

  Future<void> save(CalibrationData data) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_calibrationKey, jsonEncode(data.toJson()));
  }

  Future<void> clear() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_calibrationKey);
  }
}
