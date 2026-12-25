import 'dart:typed_data';

import 'package:airbrawl/features/audio/sfx_synth.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('SfxSynth', () {
    test(
      'synthesizes valid deterministic mono 16-bit WAV bytes for every SfxId',
      () {
        for (final id in SfxId.values) {
          final wavA = SfxSynth.synthesize(id);
          final wavB = SfxSynth.synthesize(id);

          // Must be larger than the 44-byte RIFF header
          expect(wavA.length, greaterThan(44), reason: '$id wav too short');
          expect(
            wavA,
            orderedEquals(wavB),
            reason: '$id must be deterministic',
          );

          // Verify RIFF / WAVE header
          expect(String.fromCharCodes(wavA.sublist(0, 4)), 'RIFF');
          expect(String.fromCharCodes(wavA.sublist(8, 12)), 'WAVE');
          expect(String.fromCharCodes(wavA.sublist(36, 40)), 'data');

          // Verify sample rate (22050 Hz) and mono 16-bit
          final bd = ByteData.sublistView(wavA);
          expect(bd.getUint16(22, Endian.little), 1);
          expect(bd.getUint32(24, Endian.little), SfxSynth.sampleRate);
          expect(bd.getUint16(34, Endian.little), 16);

          // Verify non-silent audio
          bool hasNonZero = false;
          for (int i = 44; i < wavA.length; i++) {
            if (wavA[i] != 0) {
              hasNonZero = true;
              break;
            }
          }
          expect(hasNonZero, isTrue, reason: '$id should not be silent');
        }
      },
    );
  });
}
