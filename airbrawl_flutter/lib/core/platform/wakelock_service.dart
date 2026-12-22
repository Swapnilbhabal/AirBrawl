import 'package:wakelock_plus/wakelock_plus.dart';

/// Safe wrapper over [WakelockPlus] so unsupported platforms never throw.
class WakelockService {
  const WakelockService._();

  static Future<void> enable() async {
    try {
      await WakelockPlus.enable();
    } catch (_) {
      // Ignore on environments where wake lock is unavailable.
    }
  }

  static Future<void> disable() async {
    try {
      await WakelockPlus.disable();
    } catch (_) {
      // Ignore on environments where wake lock is unavailable.
    }
  }
}
