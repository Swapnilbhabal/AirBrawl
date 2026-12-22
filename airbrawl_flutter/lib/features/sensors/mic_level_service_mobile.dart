import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:airbrawl/core/config/sensor_config.dart';
import 'package:airbrawl/features/sensors/mic_level_interface.dart';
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

  StreamSubscription<Uint8List>? _audioSub;
  bool _isListening = false;

  @override
  Stream<double> get rawRmsStream => _rmsController.stream;

  @override
  bool get isListening => _isListening;

  @override
  Future<MicPermissionState> checkPermission() async {
    try {
      final status = await Permission.microphone.status;
      return _mapStatus(status);
    } catch (_) {
      return MicPermissionState.unavailable;
    }
  }

  @override
  Future<MicPermissionState> requestPermission() async {
    try {
      final status = await Permission.microphone.request();
      return _mapStatus(status);
    } catch (_) {
      return MicPermissionState.unavailable;
    }
  }

  @override
  Future<MicPermissionState> start() async {
    if (_isListening) return MicPermissionState.granted;

    final perm = await checkPermission();
    if (perm != MicPermissionState.granted) {
      return perm;
    }

    try {
      final hasMic = await _recorder.hasPermission(request: false);
      if (!hasMic) {
        return MicPermissionState.denied;
      }

      const config = RecordConfig(
        encoder: AudioEncoder.pcm16bits,
        sampleRate: SensorConfig.micSampleRate,
        numChannels: SensorConfig.micNumChannels,
      );

      final stream = await _recorder.startStream(config);
      _isListening = true;
      _audioSub = stream.listen(
        (chunk) {
          final rms = computePcm16Rms(chunk);
          if (!_rmsController.isClosed) {
            _rmsController.add(rms);
          }
          // Chunk goes out of scope immediately — no audio is retained.
        },
        onError: (_) {
          // Stop cleanly without crashing the app if the mic drops out.
          unawaited(stop());
        },
        onDone: () {
          _isListening = false;
        },
      );
      return MicPermissionState.granted;
    } catch (_) {
      _isListening = false;
      return MicPermissionState.unavailable;
    }
  }

  @override
  Future<void> stop() async {
    _isListening = false;
    await _audioSub?.cancel();
    _audioSub = null;
    try {
      if (await _recorder.isRecording()) {
        await _recorder.stop();
      }
    } catch (_) {
      // Ignore cleanup errors on already-stopped native recorder.
    }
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
  static double computePcm16Rms(Uint8List bytes) {
    if (bytes.length < 2) return 0.0;
    final sampleCount = bytes.length ~/ 2;
    final data = ByteData.sublistView(bytes);
    double sumSq = 0.0;
    for (int i = 0; i < sampleCount; i++) {
      final sample = data.getInt16(i * 2, Endian.little) / 32768.0;
      sumSq += sample * sample;
    }
    return math.sqrt(sumSq / sampleCount).clamp(0.0, 1.0);
  }
}
