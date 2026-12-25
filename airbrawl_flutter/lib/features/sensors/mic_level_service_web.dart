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
  final StreamController<MicFrameFeatures> _featuresController =
      StreamController<MicFrameFeatures>.broadcast();

  web.MediaStream? _mediaStream;
  web.AudioContext? _audioContext;
  web.AnalyserNode? _analyser;
  Timer? _pollTimer;
  bool _isListening = false;
  int _sampleCount = 0;
  String? _lastError;
  MicPermissionState _permissionState = MicPermissionState.unknown;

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
      final constraints = web.MediaStreamConstraints(
        audio: web.MediaTrackConstraints(
          echoCancellation: false.toJS,
          noiseSuppression: false.toJS,
          autoGainControl: false.toJS,
        ),
      );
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
      _sampleCount = 0;
      _lastError = null;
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
          double peak = 0.0;
          int zeroCrossings = 0;
          double prev = 0.0;
          for (int i = 0; i < dartBytes.length; i++) {
            final normalized = (dartBytes[i] - 128) / 128.0;
            sumSq += normalized * normalized;
            final absN = normalized < 0 ? -normalized : normalized;
            if (absN > peak) peak = absN;
            if (i > 0 &&
                ((prev >= 0 && normalized < 0) ||
                    (prev < 0 && normalized >= 0))) {
              zeroCrossings++;
            }
            prev = normalized;
          }
          final rms = math.sqrt(sumSq / dartBytes.length).clamp(0.0, 1.0);
          final zcr = dartBytes.length <= 1
              ? 0.0
              : (zeroCrossings / (dartBytes.length - 1)).clamp(0.0, 1.0);
          final crest = rms > 1e-5 ? (peak / rms).clamp(1.0, 20.0) : 1.0;
          _sampleCount++;
          if (!_featuresController.isClosed) {
            _featuresController.add(
              MicFrameFeatures(
                rms: rms,
                zcr: zcr,
                crestFactor: crest,
                peak: peak.clamp(0.0, 1.0),
              ),
            );
          }
          if (!_rmsController.isClosed) {
            _rmsController.add(rms);
          }
        },
      );

      return MicPermissionState.granted;
    } catch (e) {
      _lastError = 'Web mic error: $e';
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
    await _featuresController.close();
    await _rmsController.close();
  }
}
