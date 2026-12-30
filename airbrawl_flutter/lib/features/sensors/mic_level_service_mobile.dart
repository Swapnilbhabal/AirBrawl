import 'dart:async';
import 'dart:math' as math;

import 'package:airbrawl/core/config/sensor_config.dart';
import 'package:airbrawl/features/sensors/mic_level_interface.dart';
import 'package:flutter/foundation.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:record/record.dart';

/// Creates the mobile [MicLevelService] backed by `record` + `permission_handler`.
MicLevelService createMicLevelService() => MobileMicLevelService();

/// Streams raw PCM16 chunks in memory, computes RMS loudness, and immediately
/// discards the audio bytes. Nothing is ever written to disk or uploaded.
class MobileMicLevelService implements MicLevelService {
  final AudioRecorder _recorder = AudioRecorder();
  final StreamController<double> _rmsController =
      StreamController<double>.broadcast();
  final StreamController<MicFrameFeatures> _featuresController =
      StreamController<MicFrameFeatures>.broadcast();

  StreamSubscription<Uint8List>? _audioSub;
  bool _isListening = false;
  int _sampleCount = 0;
  int _sessionGen = 0;
  String? _lastError;

  @override
  Stream<double> get rawRmsStream => _rmsController.stream;

  @override
  Stream<MicFrameFeatures> get frameFeaturesStream =>
      _featuresController.stream;

  @override
  bool get isListening => _isListening;

  @override
  int get sampleCount => _sampleCount;

  @override
  String? get lastError => _lastError;

  void _log(String msg) {
    // Temporary release-visible diagnostic logging for Android adb logcat.
    debugPrint('[AirBrawlMicDiag][android] $msg');
  }

  @override
  Future<MicPermissionState> checkPermission() async {
    try {
      final status = await Permission.microphone.status;
      final mapped = _mapStatus(status);
      _log('checkPermission -> $mapped (raw=$status)');
      return mapped;
    } catch (e) {
      _lastError = 'Permission check failed: $e';
      _log(_lastError!);
      return MicPermissionState.unavailable;
    }
  }

  @override
  Future<MicPermissionState> requestPermission() async {
    try {
      final status = await Permission.microphone.request();
      final mapped = _mapStatus(status);
      _log('requestPermission -> $mapped (raw=$status)');
      if (mapped != MicPermissionState.granted) {
        _lastError = 'Microphone permission $mapped';
      } else {
        _lastError = null;
      }
      return mapped;
    } catch (e) {
      _lastError = 'Permission request failed: $e';
      _log(_lastError!);
      return MicPermissionState.unavailable;
    }
  }

  RecordConfig _buildConfig({required bool echoCancel}) {
    return RecordConfig(
      encoder: AudioEncoder.pcm16bits,
      sampleRate: SensorConfig.micSampleRate,
      numChannels: SensorConfig.micNumChannels,
      autoGain: false,
      echoCancel: echoCancel,
      noiseSuppress: false,
      // Critical on Android: prevent `record` from requesting AudioFocus and
      // pausing the microphone stream when `audioplayers` plays BGM/SFX!
      audioInterruption: AudioInterruptionMode.none,
      androidConfig: const AndroidRecordConfig(
        audioSource: AndroidAudioSource.mic,
        audioManagerMode: AudioManagerMode.modeNormal,
      ),
    );
  }

  @override
  Future<MicPermissionState> start() async {
    if (_isListening && _audioSub != null) {
      _log('start skipped: already listening (samples=$_sampleCount)');
      return MicPermissionState.granted;
    }

    final gen = ++_sessionGen;
    _log('start(gen=$gen) checking permission...');
    final perm = await checkPermission();
    if (gen != _sessionGen) {
      _log('start(gen=$gen) superseded after checkPermission');
      return MicPermissionState.denied;
    }
    if (perm != MicPermissionState.granted) {
      _lastError = 'Cannot start mic: permission is $perm';
      _log(_lastError!);
      return perm;
    }

    // Ensure no stale native recorder stream lingers from an earlier match.
    await _stopInternal(expectGen: gen);
    if (gen != _sessionGen) {
      _log('start(gen=$gen) superseded during stale cleanup');
      return MicPermissionState.denied;
    }
    _sampleCount = 0;
    _lastError = null;

    try {
      final hasMic = await _recorder.hasPermission(request: false);
      if (gen != _sessionGen) {
        _log('start(gen=$gen) superseded after hasPermission');
        return MicPermissionState.denied;
      }
      if (!hasMic) {
        _lastError = 'Recorder reported hasPermission=false';
        _log(_lastError!);
        return MicPermissionState.denied;
      }

      Stream<Uint8List> stream;
      try {
        stream = await _recorder.startStream(_buildConfig(echoCancel: true));
        _log(
          'started(gen=$gen) PCM16 stream (echoCancel=true, interruption=none)',
        );
      } catch (firstErr) {
        _log(
          'echoCancel=true failed(gen=$gen) ($firstErr); retrying echoCancel=false',
        );
        stream = await _recorder.startStream(_buildConfig(echoCancel: false));
        _log(
          'started(gen=$gen) PCM16 stream (echoCancel=false, interruption=none)',
        );
      }
      if (gen != _sessionGen) {
        _log('start(gen=$gen) superseded after startStream; stopping recorder');
        try {
          if (await _recorder.isRecording()) await _recorder.stop();
        } catch (_) {}
        return MicPermissionState.denied;
      }

      _isListening = true;
      _audioSub = stream.listen(
        (chunk) {
          if (gen != _sessionGen) return;
          _sampleCount++;
          final features = computePcm16Features(chunk);
          if (_sampleCount == 1 ||
              _sampleCount == 5 ||
              _sampleCount == 25 ||
              _sampleCount % 50 == 0) {
            _log(
              'chunk #$_sampleCount(gen=$gen) bytes=${chunk.length} '
              'rms=${features.rms.toStringAsFixed(4)} '
              'peak=${features.peak.toStringAsFixed(4)} '
              'zcr=${features.zcr.toStringAsFixed(3)} '
              'crest=${features.crestFactor.toStringAsFixed(2)}',
            );
          }
          if (!_featuresController.isClosed) {
            _featuresController.add(features);
          }
          if (!_rmsController.isClosed) {
            _rmsController.add(features.rms);
          }
          // Chunk goes out of scope immediately — no audio is retained.
        },
        onError: (Object error) {
          if (gen != _sessionGen) return;
          _lastError = 'Mic stream error: $error';
          _log('onError(gen=$gen) $_lastError');
          unawaited(stop());
        },
        onDone: () {
          if (gen != _sessionGen) return;
          _log(
            'Mic stream closed (onDone gen=$gen after $_sampleCount chunks)',
          );
          _isListening = false;
          _audioSub = null;
        },
      );
      return MicPermissionState.granted;
    } catch (e) {
      if (gen == _sessionGen) {
        _isListening = false;
      }
      _lastError = 'Mic start failed: $e';
      _log('start(gen=$gen) FAILED: $_lastError');
      return MicPermissionState.unavailable;
    }
  }

  Future<void> _stopInternal({int? expectGen}) async {
    final prevSub = _audioSub;
    _audioSub = null;
    _isListening = false;
    await prevSub?.cancel();
    if (expectGen != null && expectGen != _sessionGen) return;
    try {
      if (await _recorder.isRecording()) {
        await _recorder.stop();
        _log('recorder.stop() done');
      }
    } catch (e) {
      _log('stop cleanup warning: $e');
    }
  }

  @override
  Future<void> stop() async {
    final gen = ++_sessionGen;
    _log('stop(gen=$gen) wasListening=$_isListening samples=$_sampleCount');
    await _stopInternal(expectGen: gen);
  }

  @override
  Future<bool> openSettings() async {
    try {
      return await openAppSettings();
    } catch (_) {
      return false;
    }
  }

  @override
  Future<void> dispose() async {
    await stop();
    try {
      await _recorder.dispose();
    } catch (_) {}
    await _featuresController.close();
    await _rmsController.close();
  }

  static MicPermissionState _mapStatus(PermissionStatus status) {
    if (status.isGranted || status.isLimited) {
      return MicPermissionState.granted;
    }
    if (status.isPermanentlyDenied || status.isRestricted) {
      return MicPermissionState.permanentlyDenied;
    }
    return MicPermissionState.denied;
  }

  /// Computes normalized linear RMS `[0.0, 1.0]` from little-endian PCM16 bytes.
  static double computePcm16Rms(Uint8List bytes) =>
      computePcm16Features(bytes).rms;

  /// Computes `rms`, zero-crossing rate (`zcr`), `peak`, and `crestFactor`
  /// in a single zero-allocation pass over signed little-endian PCM16 bytes.
  static MicFrameFeatures computePcm16Features(Uint8List bytes) {
    if (bytes.length < 2) return const MicFrameFeatures(rms: 0.0);
    final sampleCount = bytes.length ~/ 2;
    final data = ByteData.sublistView(bytes);
    double sumSq = 0.0;
    double peak = 0.0;
    int zeroCrossings = 0;
    double prevSample = 0.0;

    for (int i = 0; i < sampleCount; i++) {
      final sample = data.getInt16(i * 2, Endian.little) / 32768.0;
      sumSq += sample * sample;
      final absS = sample < 0 ? -sample : sample;
      if (absS > peak) peak = absS;
      if (i > 0 &&
          ((prevSample >= 0 && sample < 0) ||
              (prevSample < 0 && sample >= 0))) {
        zeroCrossings++;
      }
      prevSample = sample;
    }

    final rms = math.sqrt(sumSq / sampleCount).clamp(0.0, 1.0);
    final zcr = sampleCount <= 1
        ? 0.0
        : (zeroCrossings / (sampleCount - 1)).clamp(0.0, 1.0);
    final crest = rms > 1e-5 ? (peak / rms).clamp(1.0, 20.0) : 1.0;
    return MicFrameFeatures(
      rms: rms,
      zcr: zcr,
      crestFactor: crest,
      peak: peak.clamp(0.0, 1.0),
    );
  }
}
