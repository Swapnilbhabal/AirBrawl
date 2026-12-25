import 'dart:convert';

import 'package:airbrawl/features/audio/audio_service.dart';
import 'package:airbrawl/features/audio/sfx_synth.dart';
import 'package:airbrawl/features/sensors/sensor_models.dart';
import 'package:airbrawl/providers/audio_providers.dart';
// Serverpod's Flutter packages still build on package:flutter/material.dart.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('AudioService V3 regression tests', () {
    test(
      'resolveBundledAudioPath returns null when optional asset is absent',
      () {
        final path = AudioService.resolveBundledAudioPath(
          manifestAssets: const <String>{'assets/config.json'},
          id: SfxId.scoreTick,
        );
        expect(path, isNull);
      },
    );

    test('resolveBundledAudioPath respects wav > ogg > mp3 priority', () {
      expect(
        AudioService.resolveBundledAudioPath(
          manifestAssets: const <String>{
            'assets/audio/hit_heavy.mp3',
            'assets/audio/hit_heavy.ogg',
            'assets/audio/hit_heavy.wav',
          },
          id: SfxId.hitHeavy,
        ),
        'audio/hit_heavy.wav',
      );
      expect(
        AudioService.resolveBundledAudioPath(
          manifestAssets: const <String>{'assets/audio/hit_heavy.ogg'},
          id: SfxId.hitHeavy,
        ),
        'audio/hit_heavy.ogg',
      );
      expect(
        AudioService.resolveBundledAudioPath(
          manifestAssets: const <String>{'assets/audio/hit_heavy.mp3'},
          id: SfxId.hitHeavy,
        ),
        'audio/hit_heavy.mp3',
      );
    });

    test('AudioSettings clamps values and round-trips JSON safely', () {
      final settings = AudioSettings.fromJson(<String, Object?>{
        'masterVolume': 1.8,
        'musicVolume': -0.4,
        'sfxVolume': double.nan,
        'muted': true,
      });
      expect(settings.masterVolume, 1.0);
      expect(settings.musicVolume, 0.0);
      expect(settings.sfxVolume, 0.9);
      expect(settings.muted, isTrue);

      final roundTrip = AudioSettings.fromJson(settings.toJson());
      expect(roundTrip.masterVolume, 1.0);
      expect(roundTrip.musicVolume, 0.0);
      expect(roundTrip.muted, isTrue);
    });

    test(
      'stopAllFightLoops and dispose are safe when audio is uninitialized',
      () async {
        final service = AudioService();
        await service.stopRoarChargeLoop();
        expect(service.isChargeLoopActive, isFalse);
        await service.stopAllFightLoops();
        expect(service.currentMusic, isNull);
        expect(service.isDucked, isFalse);
        await service.playResultTheme(won: true);
        expect(service.activeResultTheme, isNull); // locked prior to tap
        await service.stopResultTheme();
        await service.dispose();
      },
    );

    test(
      'handleAppLifecycleChange tracks background/paused/detached/resumed cleanly',
      () async {
        final service = AudioService();
        expect(service.isAppInBackground, isFalse);

        await service.handleAppLifecycleChange(AppLifecycleState.paused);
        expect(service.isAppInBackground, isTrue);

        await service.handleAppLifecycleChange(AppLifecycleState.resumed);
        expect(service.isAppInBackground, isFalse);

        await service.handleAppLifecycleChange(AppLifecycleState.inactive);
        expect(service.isAppInBackground, isTrue);

        await service.handleAppLifecycleChange(AppLifecycleState.detached);
        expect(service.isAppInBackground, isTrue);
        expect(service.currentMusic, isNull);

        await service.dispose();
      },
    );

    test(
      'sfxForPunchHit maps straight, hook, and uppercut deterministically',
      () {
        expect(
          AudioService.sfxForPunchHit(PunchKind.straight, 6.0),
          SfxId.hitLight,
        );
        expect(
          AudioService.sfxForPunchHit(PunchKind.straight, 9.0),
          SfxId.hitMedium,
        );
        expect(
          AudioService.sfxForPunchHit(PunchKind.hook, 10.0),
          SfxId.hitHeavy,
        );
        expect(
          AudioService.sfxForPunchHit(PunchKind.uppercut, 7.0),
          SfxId.hitHeavy,
        );
        expect(
          AudioService.sfxForPunchHit(PunchKind.hook, 8.0),
          SfxId.hitMedium,
        );
      },
    );

    test(
      'setPendingMusic and pre-unlock playMusic preserve desired route track',
      () async {
        final service = AudioService();
        expect(service.isUnlocked, isFalse);
        expect(service.unlockedNotifier.value, isFalse);
        expect(service.pendingMusic, isNull);

        service.setPendingMusic(SfxId.menuMusic);
        expect(service.pendingMusic, SfxId.menuMusic);
        expect(service.isUnlocked, isFalse);

        // Pre-unlock playMusic remembers the target track without bypassing autoplay
        await service.playMusic(SfxId.battleMusic);
        expect(service.pendingMusic, SfxId.battleMusic);
        expect(service.currentMusic, isNull);

        await service.dispose();
      },
    );
  });

  group('AudioService V8 web reload & playback regression tests', () {
    test('desiredMusicForRoute maps every route deterministically', () {
      expect(AudioService.desiredMusicForRoute('/'), isNull);
      expect(AudioService.desiredMusicForRoute('/home'), SfxId.menuMusic);
      expect(AudioService.desiredMusicForRoute('/#/home'), SfxId.menuMusic);
      expect(AudioService.desiredMusicForRoute('/practice'), SfxId.menuMusic);
      expect(
        AudioService.desiredMusicForRoute('/#/practice'),
        SfxId.menuMusic,
      );
      expect(
        AudioService.desiredMusicForRoute('/practice/fight'),
        SfxId.battleMusic,
      );
      expect(AudioService.desiredMusicForRoute('/practice/result'), isNull);
      expect(AudioService.desiredMusicForRoute('/arena'), isNull);
      expect(
        AudioService.desiredMusicForRoute('/#/join?code=ABCD'),
        SfxId.menuMusic,
      );
      expect(
        AudioService.desiredMusicForRoute('/fight?code=XY12'),
        SfxId.menuMusic,
      );
      expect(AudioService.desiredMusicForRoute('/crowd'), SfxId.menuMusic);
      expect(AudioService.desiredMusicForRoute('/lab'), SfxId.menuMusic);
      expect(AudioService.desiredMusicForRoute('/hall'), SfxId.menuMusic);
      expect(AudioService.desiredMusicForRoute('/settings'), SfxId.menuMusic);
      expect(
        AudioService.desiredMusicForRoute('/how-to-play'),
        SfxId.menuMusic,
      );
    });

    test(
      'direct route reload and route transitions preserve single desiredMusic',
      () async {
        final service = AudioService();
        expect(service.desiredMusic, isNull);
        expect(service.isUnlocked, isFalse);
        expect(service.isAudioBlocked, isFalse);

        // Simulate direct reload onto /#/practice (skipping Splash).
        service.setCurrentRoute('/#/practice');
        expect(service.currentRoute, '/#/practice');
        expect(service.desiredMusic, SfxId.menuMusic);
        expect(service.pendingMusic, SfxId.menuMusic);

        // Transition into fight -> battleMusic becomes desired track.
        service.setCurrentRoute('/practice/fight');
        expect(service.desiredMusic, SfxId.battleMusic);
        expect(service.pendingMusic, SfxId.battleMusic);

        // Result screen owns its own result theme (does not clobber track).
        service.setCurrentRoute('/practice/result');
        expect(service.currentRoute, '/practice/result');
        expect(service.desiredMusic, SfxId.battleMusic);

        // Returning to Home restores menuMusic as desired track.
        service.setCurrentRoute('/home');
        expect(service.desiredMusic, SfxId.menuMusic);
        expect(service.pendingMusic, SfxId.menuMusic);

        // Redundant navigation to /home stays idempotent with no duplicate state.
        service.setCurrentRoute('/home');
        expect(service.desiredMusic, SfxId.menuMusic);
        expect(service.currentMusic, isNull);

        await service.dispose();
      },
    );

    test(
      'markSettingsLoaded preserves saved muted and volume prefs over defaults',
      () async {
        final service = AudioService();
        expect(service.isSettingsLoaded, isFalse);

        const saved = AudioSettings(
          masterVolume: 0.42,
          musicVolume: 0.31,
          sfxVolume: 0.77,
          muted: true,
        );
        service.markSettingsLoaded(saved);

        expect(service.isSettingsLoaded, isTrue);
        expect(service.settings.masterVolume, 0.42);
        expect(service.settings.musicVolume, 0.31);
        expect(service.settings.sfxVolume, 0.77);
        expect(service.settings.muted, isTrue);

        // Pre-unlock playMusic while muted still queues desired track safely.
        await service.playMusic(SfxId.menuMusic);
        expect(service.desiredMusic, SfxId.menuMusic);
        expect(service.isUnlocked, isFalse);

        // Unmuting updates state cleanly without throwing while locked.
        service.applySettings(saved.copyWith(muted: false));
        expect(service.settings.muted, isFalse);
        expect(service.desiredMusic, SfxId.menuMusic);

        await service.dispose();
      },
    );

    test(
      'AudioSettingsNotifier restores saved prefs before updateSettings writes',
      () async {
        SharedPreferences.setMockInitialValues(<String, Object>{
          'airbrawl_audio_settings_v1': jsonEncode(<String, Object?>{
            'masterVolume': 0.35,
            'musicVolume': 0.25,
            'sfxVolume': 0.60,
            'muted': true,
          }),
        });

        final container = ProviderContainer();
        addTearDown(container.dispose);

        // Trigger immediate updateSettings before build finishes resolving.
        await container
            .read(audioSettingsProvider.notifier)
            .updateSettings((s) => s.copyWith(muted: false));

        final loaded = await container.read(audioSettingsProvider.future);
        expect(loaded.masterVolume, 0.35);
        expect(loaded.musicVolume, 0.25);
        expect(loaded.sfxVolume, 0.60);
        expect(loaded.muted, isFalse);

        final audio = container.read(audioServiceProvider);
        expect(audio.isSettingsLoaded, isTrue);
        expect(audio.settings.masterVolume, 0.35);
        expect(audio.settings.muted, isFalse);
      },
    );

    test(
      'tab hidden / visible lifecycle tracks visibilityState and preserves track',
      () async {
        final service = AudioService();
        service.setCurrentRoute('/home');
        expect(service.desiredMusic, SfxId.menuMusic);
        expect(service.visibilityState, 'visible');

        await service.handleAppLifecycleChange(AppLifecycleState.hidden);
        expect(service.isAppInBackground, isTrue);
        expect(service.visibilityState, 'hidden');
        expect(service.desiredMusic, SfxId.menuMusic);

        await service.handleAppLifecycleChange(AppLifecycleState.resumed);
        expect(service.isAppInBackground, isFalse);
        expect(service.visibilityState, 'resumed');
        expect(service.desiredMusic, SfxId.menuMusic);

        await service.dispose();
      },
    );
  });
}
