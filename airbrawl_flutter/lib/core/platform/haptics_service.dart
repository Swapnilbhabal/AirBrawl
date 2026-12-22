import 'package:airbrawl/features/sensors/sensor_models.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:vibration/vibration.dart';

/// Distinct haptic feedback patterns with graceful fallback to [HapticFeedback].
class HapticsService {
  bool? _hasVibrator;
  int _lastChargePulseMs = 0;

  Future<bool> _canVibrate() async {
    if (kIsWeb) return false;
    final cached = _hasVibrator;
    if (cached != null) return cached;
    try {
      final supported = await Vibration.hasVibrator();
      _hasVibrator = supported;
      return supported;
    } catch (_) {
      _hasVibrator = false;
      return false;
    }
  }

  /// Short tactile snap when the player throws a punch.
  Future<void> punchSent(PunchTier tier) async {
    final duration = switch (tier) {
      PunchTier.light => 28,
      PunchTier.medium => 50,
      PunchTier.heavy => 80,
    };
    if (await _canVibrate()) {
      try {
        await Vibration.vibrate(duration: duration);
        return;
      } catch (_) {}
    }
    switch (tier) {
      case PunchTier.light:
        await HapticFeedback.lightImpact();
      case PunchTier.medium:
        await HapticFeedback.mediumImpact();
      case PunchTier.heavy:
        await HapticFeedback.heavyImpact();
    }
  }

  /// Double-thump when taking a hit (sharper if heavy/unblocked).
  Future<void> hitReceived({bool heavy = false}) async {
    if (await _canVibrate()) {
      try {
        await Vibration.vibrate(
          pattern: heavy
              ? const <int>[0, 90, 40, 120]
              : const <int>[0, 55, 35, 55],
        );
        return;
      } catch (_) {}
    }
    await HapticFeedback.heavyImpact();
  }

  /// Escalating pulse while charging ROAR BLAST (rate-limited).
  Future<void> chargeRising(double level) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    final intervalMs = (220 - (level.clamp(0.0, 1.0) * 140)).round();
    if (now - _lastChargePulseMs < intervalMs) return;
    _lastChargePulseMs = now;

    final duration = (15 + (level.clamp(0.0, 1.0) * 45)).round();
    if (await _canVibrate()) {
      try {
        await Vibration.vibrate(duration: duration);
        return;
      } catch (_) {}
    }
    await HapticFeedback.selectionClick();
  }

  /// Big celebratory rumble on ROAR BLAST release.
  Future<void> blast() async {
    if (await _canVibrate()) {
      try {
        await Vibration.vibrate(
          pattern: const <int>[0, 120, 30, 80, 30, 220],
        );
        return;
      } catch (_) {}
    }
    await HapticFeedback.heavyImpact();
  }
}
