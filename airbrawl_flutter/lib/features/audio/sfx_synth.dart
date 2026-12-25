import 'dart:math' as math;
import 'dart:typed_data';

/// Every sound effect and music loop used across AirBrawl.
enum SfxId {
  uiClick('ui_click'),
  uiConfirm('ui_confirm'),
  startupSting('startup_sting'),
  menuMusic('menu_music'),
  battleMusic('battle_music'),
  countdownBeep('countdown_beep'),
  fightBellHorn('fight_bell_horn'),
  whoosh1('whoosh_1'),
  whoosh2('whoosh_2'),
  whoosh3('whoosh_3'),
  hitLight('hit_light'),
  hitMedium('hit_medium'),
  hitHeavy('hit_heavy'),
  guardBlock('guard_block'),
  counterSting('counter_sting'),
  koBoom('ko_boom'),
  roundWin('round_win'),
  victoryTheme('victory_theme'),
  defeatTheme('defeat_theme'),
  matchWin('match_win'),
  defeatSting('defeat_sting'),
  crowdAmbience('crowd_ambience'),
  crowdOoh('crowd_ooh'),
  roarChargeLoop('roar_charge_loop'),
  roarRelease('roar_release'),
  impactRumble('impact_rumble'),
  scoreTick('score_tick');

  const SfxId(this.fileKey);
  final String fileKey;
}

/// Pure Dart procedural WAV synthesizer (22.05 kHz, mono, 16-bit PCM).
///
/// Deterministic and cached externally by `AudioService`. Zero external files
/// required, works identically on Android and Web.
class SfxSynth {
  const SfxSynth._();

  static const int sampleRate = 22050;

  static Uint8List synthesize(SfxId id) {
    final samples = switch (id) {
      SfxId.uiClick => _uiClick(),
      SfxId.uiConfirm => _uiConfirm(),
      SfxId.startupSting => _startupSting(),
      SfxId.menuMusic => _menuMusic(),
      SfxId.battleMusic => _battleMusic(),
      SfxId.countdownBeep => _countdownBeep(),
      SfxId.fightBellHorn => _fightBellHorn(),
      SfxId.whoosh1 => _whoosh(0.11, 220, 780, 11),
      SfxId.whoosh2 => _whoosh(0.12, 260, 620, 29),
      SfxId.whoosh3 => _whoosh(0.14, 180, 920, 47),
      SfxId.hitLight => _hit(0.11, 160, 0.55, 101),
      SfxId.hitMedium => _hit(0.17, 125, 0.78, 202),
      SfxId.hitHeavy => _hit(0.28, 88, 0.96, 303),
      SfxId.guardBlock => _guardBlock(),
      SfxId.counterSting => _counterSting(),
      SfxId.koBoom => _koBoom(),
      SfxId.roundWin => _jingle(const <double>[523.25, 659.25, 783.99], 0.11),
      SfxId.victoryTheme => _victoryTheme(),
      SfxId.defeatTheme => _defeatTheme(),
      SfxId.matchWin => _jingle(const <double>[
        523.25,
        659.25,
        783.99,
        1046.5,
      ], 0.13),
      SfxId.defeatSting => _defeatSting(),
      SfxId.crowdAmbience => _crowdAmbience(),
      SfxId.crowdOoh => _crowdOoh(),
      SfxId.roarChargeLoop => _roarChargeLoop(),
      SfxId.roarRelease => _roarRelease(),
      SfxId.impactRumble => _impactRumble(),
      SfxId.scoreTick => _scoreTick(),
    };
    return encodeWavPcm16(samples, sampleRate: sampleRate);
  }

  /// Encodes normalized mono samples `[-1.0, 1.0]` into a valid RIFF WAV byte buffer.
  static Uint8List encodeWavPcm16(
    Float32List samples, {
    int sampleRate = sampleRate,
  }) {
    final dataSize = samples.length * 2;
    final buffer = Uint8List(44 + dataSize);
    final bd = ByteData.sublistView(buffer);

    void writeAscii(int offset, String s) {
      for (int i = 0; i < s.length; i++) {
        bd.setUint8(offset + i, s.codeUnitAt(i));
      }
    }

    writeAscii(0, 'RIFF');
    bd.setUint32(4, 36 + dataSize, Endian.little);
    writeAscii(8, 'WAVE');
    writeAscii(12, 'fmt ');
    bd.setUint32(16, 16, Endian.little); // PCM chunk size
    bd.setUint16(20, 1, Endian.little); // PCM format
    bd.setUint16(22, 1, Endian.little); // Mono
    bd.setUint32(24, sampleRate, Endian.little);
    bd.setUint32(28, sampleRate * 2, Endian.little); // Byte rate
    bd.setUint16(32, 2, Endian.little); // Block align
    bd.setUint16(34, 16, Endian.little); // Bits per sample
    writeAscii(36, 'data');
    bd.setUint32(40, dataSize, Endian.little);

    for (int i = 0; i < samples.length; i++) {
      final s = samples[i].isFinite ? samples[i].clamp(-1.0, 1.0) : 0.0;
      bd.setInt16(44 + i * 2, (s * 32767.0).round(), Endian.little);
    }
    return buffer;
  }

  static Float32List _alloc(double seconds) =>
      Float32List((seconds * sampleRate).round());

  static double _noise(int seed) {
    final x = (seed * 1103515245 + 12345) & 0x7FFFFFFF;
    return (x / 0x3FFFFFFF) - 1.0;
  }

  static Float32List _uiClick() {
    final out = _alloc(0.045);
    for (int i = 0; i < out.length; i++) {
      final t = i / sampleRate;
      final env = math.exp(-t * 95.0);
      out[i] = math.sin(2 * math.pi * (1100 - t * 6000) * t) * env * 0.45;
    }
    return out;
  }

  static Float32List _uiConfirm() {
    final out = _alloc(0.14);
    for (int i = 0; i < out.length; i++) {
      final t = i / sampleRate;
      final freq = t < 0.06 ? 660.0 : 990.0;
      final env = math.exp(-t * 18.0);
      out[i] = math.sin(2 * math.pi * freq * t) * env * 0.5;
    }
    return out;
  }

  static Float32List _startupSting() {
    final out = _alloc(0.85);
    final notes = <double>[220, 329.63, 440, 659.25];
    for (int i = 0; i < out.length; i++) {
      final t = i / sampleRate;
      final env = (t < 0.04 ? t / 0.04 : 1.0) * math.exp(-t * 3.1);
      double v = 0.0;
      for (int n = 0; n < notes.length; n++) {
        final start = n * 0.055;
        if (t >= start) {
          final nt = t - start;
          v += math.sin(2 * math.pi * notes[n] * nt) * 0.24;
          v += math.sin(2 * math.pi * notes[n] * 2.0 * nt) * 0.06;
        }
      }
      // Sub punch at start
      v +=
          math.sin(2 * math.pi * (110 - t * 40) * t) *
          math.exp(-t * 8.0) *
          0.35;
      out[i] = (v * env).clamp(-1.0, 1.0);
    }
    return out;
  }

  static Float32List _countdownBeep() {
    final out = _alloc(0.18);
    for (int i = 0; i < out.length; i++) {
      final t = i / sampleRate;
      final env = (t < 0.01 ? t / 0.01 : 1.0) * math.exp(-t * 14.0);
      out[i] = math.sin(2 * math.pi * 880.0 * t) * env * 0.55;
    }
    return out;
  }

  static Float32List _fightBellHorn() {
    final out = _alloc(0.95);
    for (int i = 0; i < out.length; i++) {
      final t = i / sampleRate;
      // Metallic boxing bell harmonics (repeated strike feel)
      final bellEnv = math.exp(-t * 4.2);
      final bell =
          math.sin(2 * math.pi * 1046 * t) * 0.30 +
          math.sin(2 * math.pi * 1568 * t) * 0.20 +
          math.sin(2 * math.pi * 2480 * t) * 0.14;
      // Low stadium horn swell
      final hornEnv = (t < 0.06 ? t / 0.06 : 1.0) * math.exp(-t * 2.6);
      final horn =
          math.sin(2 * math.pi * 220 * t) * 0.24 +
          math.sin(2 * math.pi * 277.18 * t) * 0.16;
      out[i] = (bell * bellEnv + horn * hornEnv).clamp(-1.0, 1.0);
    }
    return out;
  }

  static Float32List _whoosh(
    double duration,
    double startFreq,
    double endFreq,
    int seed,
  ) {
    final out = _alloc(duration);
    int rng = seed;
    double lp = 0.0;
    for (int i = 0; i < out.length; i++) {
      final p = i / out.length;
      final env = math.sin(p * math.pi);
      rng = (rng * 1103515245 + 12345) & 0x7FFFFFFF;
      final n = _noise(rng);
      final cutoff = ((startFreq + (endFreq - startFreq) * p) / sampleRate)
          .clamp(0.01, 0.45);
      lp += cutoff * (n - lp);
      out[i] = lp * env * 1.15;
    }
    return out;
  }

  static Float32List _hit(
    double duration,
    double baseFreq,
    double gain,
    int seed,
  ) {
    final out = _alloc(duration);
    int rng = seed;
    for (int i = 0; i < out.length; i++) {
      final t = i / sampleRate;
      final freq = baseFreq * math.exp(-t * 9.0) + 32.0;
      final thump = math.sin(2 * math.pi * freq * t) * math.exp(-t * 16.0);
      rng = (rng * 1103515245 + 12345) & 0x7FFFFFFF;
      final crack = _noise(rng) * math.exp(-t * 55.0) * 0.55;
      out[i] = ((thump + crack) * gain).clamp(-1.0, 1.0);
    }
    return out;
  }

  static Float32List _guardBlock() {
    final out = _alloc(0.11);
    for (int i = 0; i < out.length; i++) {
      final t = i / sampleRate;
      final env = math.exp(-t * 36.0);
      final v =
          math.sin(2 * math.pi * 520 * t) * 0.55 +
          math.sin(2 * math.pi * 1180 * t) * 0.35;
      out[i] = (v * env).clamp(-1.0, 1.0);
    }
    return out;
  }

  static Float32List _counterSting() {
    final out = _alloc(0.28);
    for (int i = 0; i < out.length; i++) {
      final t = i / sampleRate;
      final env = math.exp(-t * 11.0);
      final v =
          math.sin(2 * math.pi * 1480 * t) * 0.38 +
          math.sin(2 * math.pi * 2217 * t) * 0.28 +
          math.sin(2 * math.pi * 180 * t) * 0.34;
      out[i] = (v * env).clamp(-1.0, 1.0);
    }
    return out;
  }

  static Float32List _koBoom() {
    final out = _alloc(1.25);
    int rng = 909;
    double lp = 0.0;
    for (int i = 0; i < out.length; i++) {
      final t = i / sampleRate;
      final p = i / out.length;
      final subFreq = 130.0 * math.exp(-t * 2.4) + 28.0;
      final boom =
          math.sin(2 * math.pi * subFreq * t) * math.exp(-t * 2.2) * 0.8;
      rng = (rng * 1103515245 + 12345) & 0x7FFFFFFF;
      lp += 0.08 * (_noise(rng) - lp);
      final crowdEnv = math.sin(p * math.pi) * 0.45;
      out[i] = (boom + lp * crowdEnv).clamp(-1.0, 1.0);
    }
    return out;
  }

  static Float32List _jingle(List<double> notes, double noteSec) {
    final out = _alloc(notes.length * noteSec + 0.25);
    for (int i = 0; i < out.length; i++) {
      final t = i / sampleRate;
      final idx = (t / noteSec).floor().clamp(0, notes.length - 1);
      final localT = t - idx * noteSec;
      final env =
          math.exp(-localT * 6.5) *
          (t > notes.length * noteSec
              ? math.exp(-(t - notes.length * noteSec) * 6.0)
              : 1.0);
      final f = notes[idx];
      out[i] =
          (math.sin(2 * math.pi * f * t) * 0.42 +
              math.sin(2 * math.pi * f * 1.5 * t) * 0.14) *
          env;
    }
    return out;
  }

  static Float32List _defeatSting() {
    return _jingle(const <double>[392.0, 349.23, 311.13, 261.63], 0.16);
  }

  /// Energetic triumphant victory fanfare with bright brass-like chords & crowd cheer (~3.4 s).
  static Float32List _victoryTheme() {
    final out = _alloc(3.4);
    int rng = 1207;
    double lp = 0.0;
    const melody = <double>[
      523.25,
      659.25,
      783.99,
      1046.5,
      987.77,
      1046.5,
      1318.5,
    ];
    const times = <double>[0.0, 0.14, 0.28, 0.44, 0.82, 0.98, 1.18];
    const durs = <double>[0.13, 0.13, 0.15, 0.34, 0.14, 0.18, 1.45];

    for (int i = 0; i < out.length; i++) {
      final t = i / sampleRate;
      double val = 0.0;
      for (int n = 0; n < melody.length; n++) {
        final st = times[n];
        final dur = durs[n];
        if (t >= st && t <= st + dur + 0.35) {
          final lt = t - st;
          final att = (lt / 0.015).clamp(0.0, 1.0);
          final dec = math.exp(-lt / (dur * 0.72));
          final f = melody[n];
          val +=
              (math.sin(2 * math.pi * f * lt) * 0.24 +
                  math.sin(2 * math.pi * f * 2.0 * lt) * 0.08 +
                  math.sin(2 * math.pi * (f * 0.5) * lt) * 0.14) *
              att *
              dec;
        }
      }
      // Subtle celebratory stadium cheer swell
      rng = (rng * 1103515245 + 12345) & 0x7FFFFFFF;
      lp += 0.06 * (_noise(rng) - lp);
      final cheerEnv =
          (t < 0.35 ? t / 0.35 : 1.0) * math.exp(-math.max(0.0, t - 1.2) * 1.1);
      val += lp * cheerEnv * 0.26;
      out[i] = val.clamp(-1.0, 1.0);
    }
    return out;
  }

  /// Dramatic lower descending defeat motif with moody ambience (~3.0 s).
  static Float32List _defeatTheme() {
    final out = _alloc(3.0);
    int rng = 3109;
    double lp = 0.0;
    const notes = <double>[293.66, 261.63, 233.08, 196.0];
    const starts = <double>[0.0, 0.42, 0.84, 1.28];
    const durs = <double>[0.48, 0.48, 0.52, 1.4];

    for (int i = 0; i < out.length; i++) {
      final t = i / sampleRate;
      double val = 0.0;
      for (int n = 0; n < notes.length; n++) {
        final st = starts[n];
        final dur = durs[n];
        if (t >= st && t <= st + dur + 0.4) {
          final lt = t - st;
          final att = (lt / 0.04).clamp(0.0, 1.0);
          final dec = math.exp(-lt / (dur * 0.85));
          final f = notes[n];
          val +=
              (math.sin(2 * math.pi * f * lt) * 0.28 +
                  math.sin(2 * math.pi * (f * 0.5) * lt) * 0.22) *
              att *
              dec;
        }
      }
      // Subtle low wind/room ambience
      rng = (rng * 1103515245 + 12345) & 0x7FFFFFFF;
      lp += 0.025 * (_noise(rng) - lp);
      val += lp * math.exp(-t * 0.6) * 0.18;
      out[i] = val.clamp(-1.0, 1.0);
    }
    return out;
  }

  static Float32List _crowdAmbience() {
    final out = _alloc(2.4);
    int rng = 555;
    double lp = 0.0;
    for (int i = 0; i < out.length; i++) {
      final p = i / out.length;
      rng = (rng * 1103515245 + 12345) & 0x7FFFFFFF;
      lp += 0.035 * (_noise(rng) - lp);
      // Gentle breathing loop crossfade at boundaries
      final mod = 0.72 + 0.28 * math.sin(p * math.pi * 2);
      out[i] = (lp * mod * 0.45).clamp(-1.0, 1.0);
    }
    return out;
  }

  static Float32List _crowdOoh() {
    final out = _alloc(0.55);
    int rng = 777;
    double lp = 0.0;
    for (int i = 0; i < out.length; i++) {
      final p = i / out.length;
      final env = math.sin(p * math.pi);
      rng = (rng * 1103515245 + 12345) & 0x7FFFFFFF;
      lp += 0.09 * (_noise(rng) - lp);
      final vowel =
          math.sin(2 * math.pi * (340 - p * 120) * (i / sampleRate)) * 0.12;
      out[i] = ((lp * 0.65 + vowel) * env).clamp(-1.0, 1.0);
    }
    return out;
  }

  static Float32List _roarChargeLoop() {
    final out = _alloc(0.8);
    for (int i = 0; i < out.length; i++) {
      final t = i / sampleRate;
      final vib = math.sin(2 * math.pi * 12.0 * t) * 18.0;
      final freq = 260.0 + vib;
      final v =
          math.sin(2 * math.pi * freq * t) * 0.36 +
          math.sin(2 * math.pi * freq * 2.0 * t) * 0.20 +
          math.sin(2 * math.pi * freq * 0.5 * t) * 0.18;
      out[i] = v.clamp(-1.0, 1.0);
    }
    return out;
  }

  static Float32List _roarRelease() {
    final out = _alloc(0.85);
    int rng = 4242;
    double lp = 0.0;
    for (int i = 0; i < out.length; i++) {
      final t = i / sampleRate;
      final sub =
          math.sin(2 * math.pi * (160 * math.exp(-t * 3.2) + 34) * t) *
          math.exp(-t * 2.6) *
          0.65;
      rng = (rng * 1103515245 + 12345) & 0x7FFFFFFF;
      lp += (0.28 - t * 0.20).clamp(0.04, 0.28) * (_noise(rng) - lp);
      final shimmer =
          math.sin(2 * math.pi * (980 + math.sin(t * 28) * 120) * t) *
          math.exp(-t * 4.0) *
          0.22;
      out[i] = (sub + lp * math.exp(-t * 2.2) * 0.75 + shimmer).clamp(
        -1.0,
        1.0,
      );
    }
    return out;
  }

  static Float32List _impactRumble() {
    final out = _alloc(0.55);
    int rng = 888;
    double lp = 0.0;
    for (int i = 0; i < out.length; i++) {
      final t = i / sampleRate;
      rng = (rng * 1103515245 + 12345) & 0x7FFFFFFF;
      lp += 0.06 * (_noise(rng) - lp);
      final sub = math.sin(2 * math.pi * (75 - t * 35) * t) * 0.7;
      out[i] = ((sub + lp * 0.9) * math.exp(-t * 3.4)).clamp(-1.0, 1.0);
    }
    return out;
  }

  static Float32List _scoreTick() {
    final out = _alloc(0.035);
    for (int i = 0; i < out.length; i++) {
      final t = i / sampleRate;
      out[i] = math.sin(2 * math.pi * 1320 * t) * math.exp(-t * 110) * 0.32;
    }
    return out;
  }

  static Float32List _menuMusic() {
    // 4-second chill neon synth loop (120 BPM, Am-F-C-G bass + pulse arp)
    final out = _alloc(4.0);
    const chords = <double>[110.0, 87.31, 130.81, 98.0];
    const arp = <double>[440.0, 523.25, 659.25, 523.25];
    for (int i = 0; i < out.length; i++) {
      final t = i / sampleRate;
      final bar = t.floor().clamp(0, 3);
      final beat = (t * 2.0) % 1.0;
      final bassEnv = math.exp(-beat * 3.5);
      final bass = math.sin(2 * math.pi * chords[bar] * t) * 0.24 * bassEnv;

      final arpStep = (t * 4.0).floor() % arp.length;
      final arpLocal = (t * 4.0) % 1.0;
      final pad =
          math.sin(2 * math.pi * arp[arpStep] * t) *
          math.exp(-arpLocal * 5.0) *
          0.08;
      out[i] = (bass + pad).clamp(-1.0, 1.0);
    }
    return out;
  }

  static Float32List _battleMusic() {
    // 2-second energetic boxing pulse loop (120 BPM kick + driving bass)
    final out = _alloc(2.0);
    const bassNotes = <double>[110.0, 110.0, 130.81, 98.0];
    for (int i = 0; i < out.length; i++) {
      final t = i / sampleRate;
      final beatIdx = (t * 2.0).floor().clamp(0, 3);
      final beat = (t * 2.0) % 1.0;
      final kickFreq = 120.0 * math.exp(-beat * 20.0) + 38.0;
      final kick =
          math.sin(2 * math.pi * kickFreq * beat) *
          math.exp(-beat * 9.0) *
          0.36;

      final eighth = (t * 4.0) % 1.0;
      final bass =
          math.sin(2 * math.pi * bassNotes[beatIdx] * t) *
          math.exp(-eighth * 4.5) *
          0.22;
      final hat = ((i * 73) % 19 == 0 && eighth < 0.08) ? 0.06 : 0.0;
      out[i] = (kick + bass + hat).clamp(-1.0, 1.0);
    }
    return out;
  }
}
