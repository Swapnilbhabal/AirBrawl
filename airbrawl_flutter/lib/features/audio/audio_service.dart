import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show AppLifecycleState;

import 'package:airbrawl/features/audio/sfx_synth.dart';
import 'package:airbrawl/features/engine/core/engine_models.dart'
    show FighterSide;
import 'package:airbrawl/features/sensors/sensor_models.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Persisted audio volume settings.
class AudioSettings {
  const AudioSettings({
    this.masterVolume = 0.85,
    this.musicVolume = 0.55,
    this.sfxVolume = 0.90,
    this.muted = false,
  });

  final double masterVolume;
  final double musicVolume;
  final double sfxVolume;
  final bool muted;

  AudioSettings copyWith({
    double? masterVolume,
    double? musicVolume,
    double? sfxVolume,
    bool? muted,
  }) => AudioSettings(
    masterVolume: masterVolume ?? this.masterVolume,
    musicVolume: musicVolume ?? this.musicVolume,
    sfxVolume: sfxVolume ?? this.sfxVolume,
    muted: muted ?? this.muted,
  );

  Map<String, Object?> toJson() => <String, Object?>{
    'masterVolume': masterVolume,
    'musicVolume': musicVolume,
    'sfxVolume': sfxVolume,
    'muted': muted,
  };

  static AudioSettings fromJson(Map<Object?, Object?>? json) {
    if (json == null) return const AudioSettings();
    double d(Object? v, double fallback) =>
        v is num && v.isFinite ? v.toDouble().clamp(0.0, 1.0) : fallback;
    return AudioSettings(
      masterVolume: d(json['masterVolume'], 0.85),
      musicVolume: d(json['musicVolume'], 0.55),
      sfxVolume: d(json['sfxVolume'], 0.90),
      muted: json['muted'] == true,
    );
  }
}

/// Manages SFX playback, procedural synth caching, music loops, ducking,
/// variant rotation, pitch jitter, stereo panning, and strict loop ownership.
///
/// Key guarantees (V3 remediation):
/// - Checks Flutter's `AssetManifest` **once** before loading optional
///   `assets/audio/*` overrides — **zero HTTP 404 console spam** on Web.
/// - Uses generation counters (`_chargeGen`, `_musicGen`, `_resultGen`) so an
///   in-flight async load can NEVER start audio after `stop*()` was called.
/// - Dedicated one-shot `_resultPlayer` plays `victoryTheme` or `defeatTheme`
///   without overlapping battle music or looping forever.
class AudioService {
  AudioService();

  static const int _sfxPoolSize = 6;
  static const List<SfxId> _whooshVariants = <SfxId>[
    SfxId.whoosh1,
    SfxId.whoosh2,
    SfxId.whoosh3,
  ];

  final Map<SfxId, Uint8List> _wavCache = <SfxId, Uint8List>{};
  final List<AudioPlayer> _sfxPool = <AudioPlayer>[];
  final math.Random _rng = math.Random(2026);

  Set<String>? _bundledAssets;
  AudioPlayer? _musicPlayer;
  AudioPlayer? _ambiencePlayer;
  AudioPlayer? _chargePlayer;
  AudioPlayer? _resultPlayer;
  AudioPlayer? _roarReleasePlayer;
  AudioPlayer? _koPlayer;
  StreamSubscription<Duration>? _musicPosSub;

  double _musicPositionSec = 0.0;
  double? _lastPlayLatencyMs;
  bool _preloaded = false;

  int _poolIndex = 0;
  int _whooshIndex = 0;
  int _chargeGen = 0;
  int _musicGen = 0;
  int _resultGen = 0;
  int _ambienceGen = 0;

  /// Fires whenever Web Audio unlock state changes.
  final ValueNotifier<bool> unlockedNotifier = ValueNotifier<bool>(false);

  /// Fires when the browser actively rejected audio playback (or requires a
  /// retry gesture after reload) so UI can display an `ENABLE AUDIO` button.
  final ValueNotifier<bool> audioBlockedNotifier = ValueNotifier<bool>(false);

  bool _initialized = false;
  Future<void>? _initFuture;
  bool _unlocked = false;
  bool _playbackBlocked = false;
  bool _settingsLoaded = false;
  bool _initFailed = false;
  bool _disposed = false;
  bool _ducked = false;
  bool _chargeActive = false;
  bool _appInBackground = false;
  bool _wasMusicPlayingBeforeBg = false;
  bool _wasAmbiencePlayingBeforeBg = false;
  bool _wasResultPlayingBeforeBg = false;
  String _currentRoute = '/';
  String _visibilityState = 'visible';
  SfxId? _currentMusic;
  SfxId? _startingMusic;
  SfxId? _desiredMusic;
  SfxId? _pendingMusic;
  SfxId? _activeResultTheme;
  String? _warningMessage;
  AudioSettings _settings = const AudioSettings();

  bool get isInitialized => _initialized;
  bool get isUnlocked => _unlocked;
  bool get isAudioBlocked => _playbackBlocked;
  bool get isSettingsLoaded => _settingsLoaded;
  bool get hasFailed => _initFailed;
  bool get isChargeLoopActive => _chargeActive;
  bool get isDucked => _ducked;
  bool get isAppInBackground => _appInBackground;
  String get currentRoute => _currentRoute;
  String get visibilityState => _visibilityState;
  SfxId? get currentMusic => _currentMusic;
  SfxId? get desiredMusic => _desiredMusic;
  SfxId? get pendingMusic => _pendingMusic;
  SfxId? get activeResultTheme => _activeResultTheme;
  String? get warningMessage => _warningMessage;
  AudioSettings get settings => _settings;
  double get musicPositionSec => _musicPositionSec;
  double? get lastPlayLatencyMs => _lastPlayLatencyMs;

  /// Pure route-to-music mapping (single source of truth).
  ///
  /// Returns:
  /// - `SfxId.battleMusic` for `/practice/fight`
  /// - `null` for `/` (Splash awaits user tap), `/practice/result` (managed by
  ///   result theme), and `/arena` (managed by Arena Host lobby/fight/result)
  /// - `SfxId.menuMusic` for all menu/utility/join routes
  static SfxId? desiredMusicForRoute(String rawLocation) {
    var path = rawLocation.trim();
    if (path.isEmpty) return null;
    final hashIdx = path.indexOf('#');
    if (hashIdx >= 0) {
      path = path.substring(hashIdx + 1);
    }
    final queryIdx = path.indexOf('?');
    if (queryIdx >= 0) {
      path = path.substring(0, queryIdx);
    }
    if (path.isEmpty) return null;
    if (!path.startsWith('/')) {
      path = '/$path';
    }
    if (path.length > 1 && path.endsWith('/')) {
      path = path.substring(0, path.length - 1);
    }
    return switch (path) {
      '/' || '/practice/result' || '/arena' => null,
      '/practice/fight' => SfxId.battleMusic,
      _ => SfxId.menuMusic,
    };
  }

  void _logDebug(String message) {
    if (!kDebugMode) return;
    final pState = _musicPlayer?.state.name ?? 'uninit';
    debugPrint(
      '[AirBrawlAudio] $message | '
      'route=$_currentRoute desired=${_desiredMusic?.name} '
      'current=${_currentMusic?.name} unlocked=$_unlocked '
      'blocked=$_playbackBlocked player=$pState '
      'prefsLoaded=$_settingsLoaded muted=${_settings.muted} '
      'vol=(${_settings.masterVolume.toStringAsFixed(2)}/'
      '${_settings.musicVolume.toStringAsFixed(2)}/'
      '${_settings.sfxVolume.toStringAsFixed(2)}) '
      'vis=$_visibilityState',
    );
  }

  /// Tracks the active route and keeps [_desiredMusic] aligned across direct
  /// URL reloads and back/forward navigation.
  void setCurrentRoute(String rawLocation) {
    _currentRoute = rawLocation;
    final routeMusic = desiredMusicForRoute(rawLocation);
    _logDebug('routeChanged -> mapped=${routeMusic?.name}');
    if (routeMusic == null) return;
    _desiredMusic = routeMusic;
    _pendingMusic = routeMusic;
    if (_unlocked &&
        !_playbackBlocked &&
        !_appInBackground &&
        !_settings.muted &&
        !_disposed &&
        !_initFailed) {
      unawaited(playMusic(routeMusic));
    }
  }

  static List<String> _assetCandidatesFor(SfxId id) => switch (id) {
    SfxId.menuMusic || SfxId.battleMusic => <String>['bgm_main', id.fileKey],
    SfxId.hitHeavy => <String>['impact_heavy', id.fileKey],
    SfxId.hitMedium => <String>['impact_medium', id.fileKey],
    SfxId.hitLight => <String>['punch_hit', id.fileKey],
    _ => <String>[id.fileKey],
  };

  /// Canonical punch-to-SFX mapping shared by Practice & Arena so audio always
  /// matches the actual strike type:
  /// - `straight` (jab) -> short crisp punch (`hitLight` / `punch_hit.mp3`)
  /// - `hook` / `uppercut` -> heavy impact (`hitHeavy` / `impact_heavy.mp3`)
  /// - cross / heavy straight / fallback -> medium impact (`hitMedium` / `impact_medium.mp3`)
  static SfxId sfxForPunchHit(PunchKind? kind, double damageAmount) =>
      switch (kind) {
        PunchKind.uppercut => SfxId.hitHeavy,
        PunchKind.hook =>
          damageAmount >= 10.0 ? SfxId.hitHeavy : SfxId.hitMedium,
        PunchKind.straight =>
          damageAmount >= 8.0 ? SfxId.hitMedium : SfxId.hitLight,
        null =>
          damageAmount >= 12.0
              ? SfxId.hitHeavy
              : (damageAmount >= 8.0 ? SfxId.hitMedium : SfxId.hitLight),
      };

  /// Pure helper exported for unit testing: selects the first matching bundled
  /// asset path (relative to `assets/` for `AssetSource`) or `null` if none exist.
  /// On web, prefers `.mp3` for music files to keep downloads small.
  static String? resolveBundledAudioPath({
    required Set<String> manifestAssets,
    required SfxId id,
  }) {
    final isMusic = id == SfxId.menuMusic || id == SfxId.battleMusic;
    final exts = (kIsWeb && isMusic)
        ? const <String>['mp3', 'ogg', 'wav']
        : const <String>['wav', 'ogg', 'mp3'];
    for (final name in _assetCandidatesFor(id)) {
      for (final ext in exts) {
        final fullKey = 'assets/audio/$name.$ext';
        if (manifestAssets.contains(fullKey)) {
          return 'audio/$name.$ext';
        }
      }
    }
    return null;
  }

  /// Pre-initializes players and pre-synthesizes fallback WAVs once during Splash
  /// so zero decoding/synthesis happens at punch/hit/ROAR trigger time.
  Future<void> preloadAll({void Function(double progress)? onProgress}) async {
    await ensureInitialized();
    if (_disposed || _initFailed || _preloaded) {
      onProgress?.call(1.0);
      return;
    }
    _preloaded = true;
    final ids = SfxId.values;
    final bundled = _bundledAssets ?? const <String>{};
    for (int i = 0; i < ids.length; i++) {
      if (_disposed) return;
      final id = ids[i];
      final hasAsset =
          resolveBundledAudioPath(manifestAssets: bundled, id: id) != null;
      if (!hasAsset && !_wavCache.containsKey(id)) {
        _wavCache[id] = SfxSynth.synthesize(id);
      }
      onProgress?.call((i + 1) / ids.length);
      if (i % 4 == 3) {
        await Future<void>.delayed(Duration.zero);
      }
    }
  }

  Future<void> ensureInitialized() {
    if (_disposed || _initialized || _initFailed) {
      return Future<void>.value();
    }
    return _initFuture ??= _runInit();
  }

  Future<void> _runInit() async {
    try {
      await _loadManifestOnce();

      if (!kIsWeb) {
        try {
          await AudioPlayer.global.setAudioContext(
            AudioContext(
              android: const AudioContextAndroid(
                usageType: AndroidUsageType.game,
                contentType: AndroidContentType.sonification,
                audioFocus: AndroidAudioFocus.gainTransientMayDuck,
                isSpeakerphoneOn: false,
                stayAwake: false,
              ),
            ),
          );
        } catch (_) {}
      }

      for (int i = 0; i < _sfxPoolSize; i++) {
        final player = AudioPlayer();
        await player.setReleaseMode(ReleaseMode.stop);
        if (!kIsWeb) {
          try {
            await player.setPlayerMode(PlayerMode.lowLatency);
          } catch (_) {}
        }
        _sfxPool.add(player);
      }

      _roarReleasePlayer = AudioPlayer();
      await _roarReleasePlayer!.setReleaseMode(ReleaseMode.stop);

      _koPlayer = AudioPlayer();
      await _koPlayer!.setReleaseMode(ReleaseMode.stop);

      _musicPlayer = AudioPlayer();
      await _musicPlayer!.setReleaseMode(ReleaseMode.loop);
      _musicPosSub = _musicPlayer!.onPositionChanged.listen((pos) {
        _musicPositionSec = pos.inMicroseconds / 1000000.0;
      });

      _ambiencePlayer = AudioPlayer();
      await _ambiencePlayer!.setReleaseMode(ReleaseMode.loop);

      _chargePlayer = AudioPlayer();
      await _chargePlayer!.setReleaseMode(ReleaseMode.loop);

      _resultPlayer = AudioPlayer();
      await _resultPlayer!.setReleaseMode(ReleaseMode.stop);
      _initialized = true;
      _logDebug('initialized players (pool=$_sfxPoolSize, 1 music player)');
    } catch (e) {
      _initFailed = true;
      _warningMessage =
          'Audio could not start on this device (running silently).';
      _logDebug('init FAILED: $e');
    } finally {
      _initFuture = null;
    }
  }

  Future<void> _loadManifestOnce() async {
    if (_bundledAssets != null) return;
    try {
      final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
      _bundledAssets = manifest
          .listAssets()
          .where((key) => key.startsWith('assets/audio/'))
          .toSet();
    } catch (_) {
      // No audio assets declared — stay empty and use synthesized WAVs cleanly.
      _bundledAssets = const <String>{};
    }
  }

  /// Called from the Splash `"TAP TO START"` gesture (unlocks Web Audio).
  Future<void> unlockAndStartMenu() async {
    _desiredMusic = SfxId.menuMusic;
    _pendingMusic = SfxId.menuMusic;
    if (!_initialized) {
      await ensureInitialized();
    }
    if (_initFailed || _disposed) return;
    _markUnlockedOptimistic();
    if (_settings.muted || _appInBackground) {
      _logDebug('unlockAndStartMenu skipped playback (muted or background)');
      return;
    }
    await playMusic(SfxId.menuMusic);
    if (_unlocked && !_playbackBlocked) {
      unawaited(playSfx(SfxId.startupSting, jitterPitch: false));
    }
  }

  /// Remembers the desired music track for the active route so reloading
  /// directly onto `/#/home`, `/#/practice`, or `/#/arena` starts that exact
  /// track on the very first valid user interaction (never bypassing autoplay).
  void setPendingMusic(SfxId track) {
    _desiredMusic = track;
    _pendingMusic = track;
    _logDebug('setPendingMusic(${track.name})');
  }

  /// Unlocks Web Audio on the first valid user gesture on ANY route after a
  /// browser reload, then starts [_desiredMusic] / [_pendingMusic] (or
  /// [fallbackMusic]) once without duplicating music players.
  ///
  /// When players were eagerly initialized at app boot, `playMusic()` fires
  /// inside the original user-gesture tick so Chrome's transient activation
  /// does NOT expire. If the browser still rejects playback, unlock reverts
  /// and [audioBlockedNotifier] becomes `true` so the user can retry cleanly.
  Future<void> unlockFromUserGesture({SfxId? fallbackMusic}) async {
    if (_disposed || (_unlocked && !_playbackBlocked)) return;
    final target = _desiredMusic ?? _pendingMusic ?? fallbackMusic;
    if (target != null) {
      _desiredMusic = target;
      _pendingMusic = target;
    }
    if (!_initialized) {
      await ensureInitialized();
    }
    if (_initFailed || _disposed) return;
    _markUnlockedOptimistic();
    _logDebug('unlockFromUserGesture target=${target?.name}');
    if (_appInBackground || _settings.muted) {
      return;
    }
    if (target != null && _activeResultTheme == null) {
      await playMusic(target);
    }
  }

  void _markUnlockedOptimistic() {
    _playbackBlocked = false;
    _unlocked = true;
    if (!_disposed) {
      unlockedNotifier.value = true;
      audioBlockedNotifier.value = false;
    }
  }

  void _markPlaybackBlocked(Object error) {
    _playbackBlocked = true;
    _unlocked = false;
    _currentMusic = null;
    _startingMusic = null;
    if (!_disposed) {
      unlockedNotifier.value = false;
      audioBlockedNotifier.value = true;
    }
    _logDebug('playback BLOCKED by browser/device: $error');
  }

  void _clearPlaybackBlocked() {
    _playbackBlocked = false;
    _unlocked = true;
    if (!_disposed) {
      unlockedNotifier.value = true;
      audioBlockedNotifier.value = false;
    }
  }

  /// Records that persisted [AudioSettings] finished loading from
  /// `SharedPreferences` so defaults can never overwrite saved preferences.
  void markSettingsLoaded(AudioSettings loaded) {
    _settingsLoaded = true;
    _logDebug('settingsLoaded muted=${loaded.muted}');
    applySettings(loaded);
  }

  void applySettings(AudioSettings next) {
    final wasMuted = _settings.muted;
    _settings = next;
    _applyMusicVolume();
    _applyAmbienceVolume();
    _applyResultVolume();
    if (next.muted && _chargeActive) {
      unawaited(stopRoarChargeLoop());
    }
    if (wasMuted &&
        !next.muted &&
        _unlocked &&
        !_playbackBlocked &&
        !_appInBackground &&
        _desiredMusic != null &&
        _activeResultTheme == null &&
        !_disposed &&
        !_initFailed) {
      _logDebug('unmuted -> restoring ${_desiredMusic?.name}');
      unawaited(playMusic(_desiredMusic!));
    }
  }

  void setDucking(bool ducked) {
    if (_ducked == ducked) return;
    _ducked = ducked;
    _applyMusicVolume();
  }

  Future<void> playWhoosh({double pan = 0.0}) {
    final id = _whooshVariants[_whooshIndex % _whooshVariants.length];
    _whooshIndex++;
    return playSfx(id, pan: pan);
  }

  Future<void> playSfx(
    SfxId id, {
    double volumeScale = 1.0,
    double pan = 0.0,
    bool jitterPitch = true,
  }) async {
    if (_disposed ||
        !_unlocked ||
        _initFailed ||
        _settings.muted ||
        _appInBackground) {
      return;
    }
    await ensureInitialized();
    if (_disposed || _initFailed || _sfxPool.isEmpty) return;

    // Priority voice pool: ROAR release and KO never get stolen by hit bursts.
    final AudioPlayer player;
    if (id == SfxId.roarRelease && _roarReleasePlayer != null) {
      player = _roarReleasePlayer!;
    } else if (id == SfxId.koBoom && _koPlayer != null) {
      player = _koPlayer!;
    } else {
      player = _sfxPool[_poolIndex % _sfxPool.length];
      _poolIndex++;
    }

    final sw = kDebugMode ? (Stopwatch()..start()) : null;
    try {
      final vol = (_settings.masterVolume * _settings.sfxVolume * volumeScale)
          .clamp(0.0, 1.0);
      final source = _resolveSource(id);
      await player.stop();
      if (_disposed) return;
      await player.setVolume(vol);
      try {
        await player.setBalance(pan.clamp(-1.0, 1.0));
      } catch (_) {}
      await player.play(source);
      if (sw != null) {
        sw.stop();
        _lastPlayLatencyMs = sw.elapsedMicroseconds / 1000.0;
      }
      if (jitterPitch) {
        final rate = 0.94 + _rng.nextDouble() * 0.12; // +-6% pitch jitter
        try {
          await player.setPlaybackRate(rate);
        } catch (_) {}
      } else {
        try {
          await player.setPlaybackRate(1.0);
        } catch (_) {}
      }
    } catch (e) {
      _logDebug('playSfx(${id.name}) FAILED: $e');
    }
  }

  Future<void> playMusic(SfxId track) async {
    _desiredMusic = track;
    _pendingMusic = track;
    if (_disposed || !_unlocked || _initFailed) {
      _logDebug('playMusic(${track.name}) queued (locked/disposed/failed)');
      return;
    }
    if (!_initialized) {
      await ensureInitialized();
      if (_disposed || _initFailed || !_unlocked) return;
    }
    if (_activeResultTheme != null) {
      await stopResultTheme();
    }
    if (_appInBackground) {
      _wasMusicPlayingBeforeBg = true;
      _currentMusic = track;
      _logDebug('playMusic(${track.name}) deferred (app in background)');
      return;
    }
    if (_settings.muted) {
      _currentMusic = track;
      _applyMusicVolume();
      _logDebug('playMusic(${track.name}) silent (muted)');
      return;
    }

    final player = _musicPlayer;
    if (player == null) return;
    final state = player.state;

    // Avoid redundant concurrent start requests for the same track while an
    // earlier playMusic(track) call is still awaiting setVolume()/play().
    if (_startingMusic == track && !_playbackBlocked) {
      _applyMusicVolume();
      _logDebug('playMusic(${track.name}) start already in flight (skipped)');
      return;
    }

    // Single music player guarantee: never restart or duplicate an already
    // actively playing track on rebuild or redundant route notification.
    if (_currentMusic == track &&
        state == PlayerState.playing &&
        !_playbackBlocked) {
      _applyMusicVolume();
      _logDebug('playMusic(${track.name}) already playing (no restart)');
      return;
    }

    // Resume only when the underlying player is genuinely paused (never call
    // resume() on a stopped/completed player, which silently does nothing).
    if (_currentMusic == track &&
        state == PlayerState.paused &&
        !_playbackBlocked) {
      _applyMusicVolume();
      try {
        await player.resume();
        _clearPlaybackBlocked();
        _logDebug('playMusic(${track.name}) resumed OK');
      } catch (e) {
        _markPlaybackBlocked(e);
      }
      return;
    }

    final gen = ++_musicGen;
    _currentMusic = track;
    _startingMusic = track;
    try {
      final source = _resolveSource(track);
      if (state == PlayerState.playing || state == PlayerState.paused) {
        await player.stop();
        if (_disposed || gen != _musicGen || _appInBackground) return;
      }
      await player.setVolume(_effectiveMusicVolume());
      if (_disposed || gen != _musicGen || _appInBackground) return;
      await player.play(source);
      if (_disposed || gen != _musicGen) return;
      _clearPlaybackBlocked();
      _logDebug('playMusic(${track.name}) started OK');
    } catch (e) {
      if (gen == _musicGen && !_disposed) {
        _markPlaybackBlocked(e);
      }
    } finally {
      if (gen == _musicGen) {
        _startingMusic = null;
      }
    }
  }

  Future<void> stopMusic() async {
    _musicGen++;
    _currentMusic = null;
    _startingMusic = null;
    try {
      await _musicPlayer?.stop();
    } catch (_) {}
  }

  Future<void> startCrowdAmbience() async {
    if (_disposed || !_unlocked || _initFailed) return;
    if (_appInBackground) {
      _wasAmbiencePlayingBeforeBg = true;
      return;
    }
    final gen = ++_ambienceGen;
    final player = _ambiencePlayer;
    if (player == null) return;
    try {
      final source = _resolveSource(SfxId.crowdAmbience);
      await player.stop();
      if (_disposed || gen != _ambienceGen || _appInBackground) return;
      await player.setVolume(_effectiveAmbienceVolume());
      if (_disposed || gen != _ambienceGen || _appInBackground) return;
      await player.play(source);
    } catch (_) {}
  }

  Future<void> stopCrowdAmbience() async {
    _ambienceGen++;
    try {
      await _ambiencePlayer?.stop();
    } catch (_) {}
  }

  /// Starts the ROAR charge loop safely with generation guarding so a late
  /// start can never leak past [stopRoarChargeLoop].
  Future<void> startRoarChargeLoop() async {
    if (_disposed ||
        !_unlocked ||
        _initFailed ||
        _settings.muted ||
        _appInBackground) {
      return;
    }
    if (_chargeActive) return;
    _chargeActive = true;
    final gen = ++_chargeGen;
    setDucking(true);
    final player = _chargePlayer;
    if (player == null) return;
    try {
      final source = _resolveSource(SfxId.roarChargeLoop);
      final vol = (_settings.masterVolume * _settings.sfxVolume * 0.68).clamp(
        0.0,
        1.0,
      );
      await player.stop();
      if (_disposed || gen != _chargeGen || !_chargeActive) return;
      await player.setVolume(vol);
      if (_disposed || gen != _chargeGen || !_chargeActive) return;
      await player.play(source);
      if (_disposed || gen != _chargeGen || !_chargeActive) {
        await player.stop();
        return;
      }
      await player.setPlaybackRate(0.85);
    } catch (_) {
      _chargeActive = false;
    }
  }

  Future<void> updateRoarChargeLevel(double level) async {
    if (!_chargeActive || _disposed || _initFailed) return;
    final player = _chargePlayer;
    if (player == null) return;
    try {
      final rate = 0.8 + level.clamp(0.0, 1.0) * 1.15;
      await player.setPlaybackRate(rate);
    } catch (_) {}
  }

  Future<void> stopRoarChargeLoop({bool keepDucked = false}) async {
    _chargeGen++;
    _chargeActive = false;
    try {
      await _chargePlayer?.stop();
    } catch (_) {}
    if (!keepDucked) {
      setDucking(false);
    }
  }

  /// Atomically stops battle music, ambience, and Roar charge loop.
  Future<void> stopAllFightLoops() async {
    await stopRoarChargeLoop(keepDucked: false);
    await stopCrowdAmbience();
    await stopMusic();
    _ducked = false;
  }

  /// Resolves the post-match theme from the authoritative [winnerSide].
  ///
  /// - Neutral **Arena Host** (`viewerSide == null`): either fighter winning
  ///   plays [SfxId.victoryTheme] (never assumes Player 2 is an NPC loss).
  /// - **Practice Match** (`viewerSide == FighterSide.left`) or **Arena
  ///   Controller** (`viewerSide == player's side`): winner receives
  ///   [SfxId.victoryTheme] and loser receives [SfxId.defeatTheme].
  static SfxId resultThemeForMatch({
    required FighterSide winnerSide,
    FighterSide? viewerSide,
  }) {
    if (viewerSide == null) {
      return SfxId.victoryTheme;
    }
    return winnerSide == viewerSide ? SfxId.victoryTheme : SfxId.defeatTheme;
  }

  /// Plays the non-looping victory or defeat theme on the Result screen.
  /// Guaranteed to stop all fight loops first and never overlap both themes.
  Future<void> playResultTheme({required bool won}) async {
    if (_disposed || !_unlocked || _initFailed) return;
    final theme = won ? SfxId.victoryTheme : SfxId.defeatTheme;
    if (_activeResultTheme == theme) return;
    final gen = ++_resultGen;
    _activeResultTheme = theme;

    await stopAllFightLoops();
    if (_disposed || gen != _resultGen) return;

    final player = _resultPlayer;
    if (player == null) return;
    try {
      final source = _resolveSource(theme);
      await player.stop();
      if (_disposed || gen != _resultGen) return;
      await player.setVolume(_effectiveResultVolume());
      if (_disposed || gen != _resultGen) return;
      await player.play(source);
    } catch (_) {}
  }

  Future<void> stopResultTheme() async {
    _resultGen++;
    _activeResultTheme = null;
    try {
      await _resultPlayer?.stop();
    } catch (_) {}
  }

  /// Pauses active fight loops while the Pause overlay is open.
  Future<void> pauseFightAudio() async {
    await stopRoarChargeLoop(keepDucked: false);
    setDucking(true);
    try {
      await _ambiencePlayer?.pause();
    } catch (_) {}
  }

  /// Handles OS app lifecycle and browser tab visibility transitions
  /// (`inactive`, `hidden`, `paused`, `detached`, `resumed`) so background
  /// music pauses cleanly when minimized/hidden and resumes properly on return.
  Future<void> handleAppLifecycleChange(AppLifecycleState state) async {
    if (_disposed) return;
    _visibilityState = state.name;
    switch (state) {
      case AppLifecycleState.inactive:
      case AppLifecycleState.hidden:
      case AppLifecycleState.paused:
        if (_appInBackground) {
          _logDebug('lifecycle(${state.name}) ignored (already background)');
          return;
        }
        _appInBackground = true;
        final musicState = _musicPlayer?.state;
        _wasMusicPlayingBeforeBg =
            _currentMusic != null &&
            (musicState == PlayerState.playing ||
                musicState == PlayerState.paused ||
                _wasMusicPlayingBeforeBg);
        _wasAmbiencePlayingBeforeBg =
            _ambiencePlayer?.state == PlayerState.playing;
        _wasResultPlayingBeforeBg = _resultPlayer?.state == PlayerState.playing;
        _logDebug(
          'lifecycle(${state.name}) pausing '
          '(wasMusic=$_wasMusicPlayingBeforeBg, wasAmb=$_wasAmbiencePlayingBeforeBg, '
          'wasRes=$_wasResultPlayingBeforeBg)',
        );
        await stopRoarChargeLoop(keepDucked: false);
        try {
          if (musicState == PlayerState.playing) {
            await _musicPlayer?.pause();
          }
        } catch (e) {
          _logDebug('music pause failed: $e');
        }
        try {
          if (_wasAmbiencePlayingBeforeBg) {
            await _ambiencePlayer?.pause();
          }
        } catch (_) {}
        try {
          if (_wasResultPlayingBeforeBg) {
            await _resultPlayer?.pause();
          }
        } catch (_) {}
        break;
      case AppLifecycleState.detached:
        _appInBackground = true;
        _wasMusicPlayingBeforeBg = false;
        _wasAmbiencePlayingBeforeBg = false;
        _wasResultPlayingBeforeBg = false;
        _logDebug('lifecycle(detached) stopping all loops');
        await stopAllFightLoops();
        await stopResultTheme();
        break;
      case AppLifecycleState.resumed:
        if (!_appInBackground) {
          _logDebug('lifecycle(resumed) ignored (not in background)');
          return;
        }
        _appInBackground = false;
        _logDebug(
          'lifecycle(resumed) restoring '
          '(wasMusic=$_wasMusicPlayingBeforeBg, desired=${_desiredMusic?.name})',
        );
        final restoreMusic = _wasMusicPlayingBeforeBg;
        final restoreAmbience = _wasAmbiencePlayingBeforeBg;
        final restoreResult = _wasResultPlayingBeforeBg;
        _wasMusicPlayingBeforeBg = false;
        _wasAmbiencePlayingBeforeBg = false;
        _wasResultPlayingBeforeBg = false;
        if (!_unlocked || _initFailed || _settings.muted) return;
        final targetMusic = _desiredMusic ?? _currentMusic;
        if (restoreMusic && targetMusic != null && _activeResultTheme == null) {
          await playMusic(targetMusic);
        }
        if (restoreAmbience) {
          _applyAmbienceVolume();
          try {
            if (_ambiencePlayer?.state == PlayerState.paused) {
              await _ambiencePlayer?.resume();
            } else {
              await startCrowdAmbience();
            }
          } catch (_) {}
        }
        if (restoreResult && _activeResultTheme != null) {
          _applyResultVolume();
          try {
            await _resultPlayer?.resume();
          } catch (_) {}
        }
        break;
    }
  }

  /// Resumes ambience and normal music volume when unpausing.
  Future<void> resumeFightAudio() async {
    setDucking(false);
    if (_disposed || _settings.muted) return;
    try {
      await _ambiencePlayer?.resume();
    } catch (_) {}
  }

  Source _resolveSource(SfxId id) {
    final bundled = _bundledAssets ?? const <String>{};
    final relativePath = resolveBundledAudioPath(
      manifestAssets: bundled,
      id: id,
    );
    if (relativePath != null) {
      return AssetSource(relativePath);
    }
    final bytes = _wavCache.putIfAbsent(id, () => SfxSynth.synthesize(id));
    return BytesSource(bytes, mimeType: 'audio/wav');
  }

  double _effectiveMusicVolume() {
    if (_settings.muted) return 0.0;
    final battleScale = _currentMusic == SfxId.battleMusic ? 0.70 : 1.0;
    final duckFactor = _ducked ? 0.35 : 1.0;
    return (_settings.masterVolume *
            _settings.musicVolume *
            battleScale *
            duckFactor)
        .clamp(0.0, 1.0);
  }

  double _effectiveResultVolume() {
    if (_settings.muted) return 0.0;
    return (_settings.masterVolume * math.max(0.65, _settings.musicVolume))
        .clamp(0.0, 1.0);
  }

  double _effectiveAmbienceVolume() {
    if (_settings.muted) return 0.0;
    return (_settings.masterVolume * _settings.sfxVolume * 0.22).clamp(
      0.0,
      1.0,
    );
  }

  void _applyMusicVolume() {
    final player = _musicPlayer;
    if (player == null || _initFailed || _disposed) return;
    unawaited(player.setVolume(_effectiveMusicVolume()).catchError((_) {}));
  }

  void _applyResultVolume() {
    final player = _resultPlayer;
    if (player == null || _initFailed || _disposed) return;
    unawaited(player.setVolume(_effectiveResultVolume()).catchError((_) {}));
  }

  void _applyAmbienceVolume() {
    final player = _ambiencePlayer;
    if (player == null || _initFailed || _disposed) return;
    unawaited(player.setVolume(_effectiveAmbienceVolume()).catchError((_) {}));
  }

  Future<void> dispose() async {
    _disposed = true;
    _chargeGen++;
    _musicGen++;
    _resultGen++;
    _ambienceGen++;
    unlockedNotifier.dispose();
    audioBlockedNotifier.dispose();
    _chargeActive = false;
    for (final p in _sfxPool) {
      try {
        await p.dispose();
      } catch (_) {}
    }
    _sfxPool.clear();
    try {
      await _musicPosSub?.cancel();
    } catch (_) {}
    _musicPosSub = null;
    try {
      await _roarReleasePlayer?.dispose();
    } catch (_) {}
    try {
      await _koPlayer?.dispose();
    } catch (_) {}
    try {
      await _musicPlayer?.dispose();
    } catch (_) {}
    try {
      await _ambiencePlayer?.dispose();
    } catch (_) {}
    try {
      await _chargePlayer?.dispose();
    } catch (_) {}
    try {
      await _resultPlayer?.dispose();
    } catch (_) {}
  }
}
