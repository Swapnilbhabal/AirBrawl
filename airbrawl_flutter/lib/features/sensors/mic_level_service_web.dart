import 'dart:async';
import 'dart:js_interop';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:airbrawl/features/sensors/mic_level_interface.dart';
import 'package:web/web.dart' as web;

/// Creates the browser [MicLevelService] backed by Web Audio `AnalyserNode`.
MicLevelService createMicLevelService() => WebMicLevelService();

/// Uses `getUserMedia` + `AudioContext` + `AnalyserNode` to measure loudness
/// directly in the browser without recording or uploading any audio.
class WebMicLevelService implements MicLevelService {
  final StreamController<double> _rmsController =
      StreamController<double>.broadcast();

  web.MediaStream? _mediaStream;
  web.AudioContext? _audioContext;
  web.AnalyserNode? _analyser;
  Timer? _pollTimer;
  bool _isListening = false;
  MicPermissionState _permissionState = MicPermissionState.unknown;

  @override
  Stream<double> get rawRmsStream => _rmsController.stream;

  @override
  bool get isListening => _isListening;

  @override
  Future<MicPermissionState> checkPermission() async {
    return _permissionState;
  }

  @override
  Future<MicPermissionState> requestPermission() async {
    return start();
  }

  @override
  Future<MicPermissionState> start() async {
    if (_isListening) return MicPermissionState.granted;

    try {
      final constraints = web.MediaStreamConstraints(audio: true.toJS);
      final stream = await web.window.navigator.mediaDevices
          .getUserMedia(constraints)
          .toDart;
      _mediaStream = stream;

      final context = web.AudioContext();
      _audioContext = context;
      if (context.state == 'suspended') {
        await context.resume().toDart;
      }

      final source = context.createMediaStreamSource(stream);
      final analyser = context.createAnalyser();
      analyser.fftSize = 256;
      source.connect(analyser);
      _analyser = analyser;

      final buffer = Uint8List(analyser.fftSize);
      _isListening = true;
      _permissionState = MicPermissionState.granted;

      _pollTimer = Timer.periodic(
        const Duration(milliseconds: 33),
        (_) {
          final currentAnalyser = _analyser;
          if (!_isListening || currentAnalyser == null) return;
          final jsBuffer = buffer.toJS;
          currentAnalyser.getByteTimeDomainData(jsBuffer);
          final dartBytes = jsBuffer.toDart;
          double sumSq = 0.0;
          for (int i = 0; i < dartBytes.length; i++) {
            final normalized = (dartBytes[i] - 128) / 128.0;
            sumSq += normalized * normalized;
          }
          final rms = math.sqrt(sumSq / dartBytes.length).clamp(0.0, 1.0);
          if (!_rmsController.isClosed) {
            _rmsController.add(rms);
          }
        },
      );

      return MicPermissionState.granted;
    } catch (_) {
      _permissionState = MicPermissionState.denied;
      _isListening = false;
      await stop();
      return MicPermissionState.denied;
    }
  }

  @override
  Future<void> stop() async {
    _isListening = false;
    _pollTimer?.cancel();
    _pollTimer = null;

    final stream = _mediaStream;
    if (stream != null) {
      final tracks = stream.getTracks().toDart;
      for (final track in tracks) {
        track.stop();
      }
      _mediaStream = null;
    }

    final ctx = _audioContext;
    if (ctx != null) {
      try {
        await ctx.close().toDart;
      } catch (_) {}
      _audioContext = null;
    }
    _analyser = null;
  }

  @override
  Future<bool> openSettings() async => false;

  @override
  Future<void> dispose() async {
    await stop();
    await _rmsController.close();
  }
}
