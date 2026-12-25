import 'dart:async';
import 'dart:convert';

import 'package:airbrawl/features/audio/audio_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Singleton [AudioService] shared across splash, menus, Practice, and Arena Host.
final audioServiceProvider = Provider<AudioService>((ref) {
  final service = AudioService();
  ref.onDispose(() {
    unawaited(service.dispose());
  });
  return service;
});

/// Persisted [AudioSettings] (master, music, SFX volumes + mute toggle).
class AudioSettingsNotifier extends AsyncNotifier<AudioSettings> {
  static const String _key = 'airbrawl_audio_settings_v1';

  @override
  Future<AudioSettings> build() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    AudioSettings settings = const AudioSettings();
    if (raw != null && raw.isNotEmpty) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is Map<Object?, Object?>) {
          settings = AudioSettings.fromJson(decoded);
        }
      } catch (_) {}
    }
    ref.read(audioServiceProvider).markSettingsLoaded(settings);
    return settings;
  }

  Future<void> updateSettings(
    AudioSettings Function(AudioSettings current) updater,
  ) async {
    final current = state.asData?.value ?? await future;
    final next = updater(current);
    state = AsyncData(next);
    ref.read(audioServiceProvider).applySettings(next);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, jsonEncode(next.toJson()));
  }
}

final audioSettingsProvider =
    AsyncNotifierProvider<AudioSettingsNotifier, AudioSettings>(
      AudioSettingsNotifier.new,
    );
