import 'dart:async';
import 'dart:js_interop';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:airbrawl/features/sensors/mic_level_interface.dart';
import 'package:flutter/foundation.dart' show debugPrint;
import 'package:web/web.dart' as web;

/// Creates the browser [MicLevelService] backed by Web Audio `AnalyserNode`.
MicLevelService createMicLevelService() => WebMicLevelService();

/// Uses `getUserMedia` + `AudioContext` + `AnalyserNode` to measure loudness
/// directly in the browser without recording or uploading any audio.
class WebMicLevelService implements MicLevelService {
  static const Duration _resumeTimeout = Duration(seconds: 2);

  final StreamController<double> _rmsController =
      StreamController<double>.broadcast();
  final StreamController<MicFrameFeatures> _featuresController =
      StreamController<MicFrameFeatures>.broadcast();

  web.MediaStream? _mediaStream;
  web.AudioContext? _audioContext;
  web.AnalyserNode? _analyser;
  web.GainNode? _silentSink;
  Timer? _pollTimer;
  bool _isListening = false;
  int _sampleCount = 0;
  int _sessionGen = 0;
  String? _lastError;
  MicPermissionState _permissionState = MicPermissionState.unknown;

  void _log(String msg) {
    // Temporary release-visible diagnostic logging for Chrome DevTools console.
    debugPrint('[AirBrawlMicDiag][web] $msg');
  }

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
    _log('checkPermission -> $_permissionState (isListening=$_isListening)');
    return _permissionState;
  }

  @override
  Future<MicPermissionState> requestPermission() async {
    _log('requestPermission -> calling start()');
    return start();
  }

  @override
  Future<MicPermissionState> start() async {
    if (_isListening && _analyser != null) {
      _log('start skipped: already listening (samples=$_sampleCount)');
      return MicPermissionState.granted;
    }

    final gen = ++_sessionGen;
    _log('start(gen=$gen) requesting getUserMedia...');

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
      if (gen != _sessionGen) {
        _log('start(gen=$gen) superseded after getUserMedia; stopping stream');
        for (final track in stream.getTracks().toDart) {
          track.stop();
        }
        return MicPermissionState.denied;
      }
      _mediaStream = stream;

      final tracks = stream.getTracks().toDart;
      for (int i = 0; i < tracks.length; i++) {
        final t = tracks[i];
        _log(
          'track[$i] kind=${t.kind} readyState=${t.readyState} '
          'enabled=${t.enabled} muted=${t.muted} label="${t.label}"',
        );
      }

      final context = web.AudioContext();
      _audioContext = context;
      _log('AudioContext created state=${context.state}');
      if (context.state == 'suspended') {
        try {
          await context.resume().toDart.timeout(_resumeTimeout);
          _log('AudioContext resumed state=${context.state}');
        } on TimeoutException {
          _log(
            'WARNING: AudioContext.resume() timed out after '
            '${_resumeTimeout.inMilliseconds}ms (state=${context.state})',
          );
        } catch (resumeErr) {
          _log(
            'WARNING: AudioContext.resume() failed: $resumeErr '
            '(state=${context.state})',
          );
        }
      }
      if (gen != _sessionGen) {
        _log('start(gen=$gen) superseded after AudioContext resume');
        try {
          await context.close().toDart;
        } catch (_) {}
        return MicPermissionState.denied;
      }

      final source = context.createMediaStreamSource(stream);
      final analyser = context.createAnalyser();
      analyser.fftSize = 256;
      source.connect(analyser);
      // Keep the Web Audio pull graph active on mobile Chromium without
      // routing microphone audio to the speakers (gain = 0).
      final silentSink = context.createGain();
      silentSink.gain.value = 0.0;
      analyser.connect(silentSink);
      silentSink.connect(context.destination);

      _analyser = analyser;
      _silentSink = silentSink;

      final jsBuffer = Uint8List(analyser.fftSize).toJS;
      _isListening = true;
      _sampleCount = 0;
      _lastError = null;
      _permissionState = MicPermissionState.granted;
      _log(
        'start(gen=$gen) OK fftSize=${analyser.fftSize} '
        'ctxState=${context.state} sampleRate=${context.sampleRate}',
      );

      _pollTimer?.cancel();
      _pollTimer = Timer.periodic(
        const Duration(milliseconds: 33),
        (_) {
          final currentAnalyser = _analyser;
          if (!_isListening || gen != _sessionGen || currentAnalyser == null) {
            return;
          }
          currentAnalyser.getByteTimeDomainData(jsBuffer);
          final dartBytes = jsBuffer.toDart;
          double sumSq = 0.0;
          double peak = 0.0;
          int zeroCrossings = 0;
          double prev = 0.0;
          int minByte = 255;
          int maxByte = 0;
          for (int i = 0; i < dartBytes.length; i++) {
            final b = dartBytes[i];
            if (b < minByte) minByte = b;
            if (b > maxByte) maxByte = b;
            final normalized = (b - 128) / 128.0;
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
          if (_sampleCount == 1 ||
              _sampleCount == 5 ||
              _sampleCount == 25 ||
              _sampleCount % 50 == 0) {
            final currentTracks = _mediaStream?.getTracks().toDart;
            final trackState =
                (currentTracks != null && currentTracks.isNotEmpty)
                ? '${currentTracks.first.readyState}/muted=${currentTracks.first.muted}'
                : 'none';
            _log(
              'chunk #$_sampleCount len=${dartBytes.length} '
              'bytes=[$minByte..$maxByte] '
              'rms=${rms.toStringAsFixed(4)} '
              'peak=${peak.toStringAsFixed(4)} '
              'zcr=${zcr.toStringAsFixed(3)} '
              'crest=${crest.toStringAsFixed(2)} '
              'ctx=${_audioContext?.state} track=$trackState',
            );
          }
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
      _log('start(gen=$gen) FAILED: $_lastError');
      if (gen == _sessionGen) {
        _isListening = false;
        await stop();
      }
      return MicPermissionState.denied;
    }
  }

  @override
  Future<void> stop() async {
    final gen = ++_sessionGen;
    final hadStream = _mediaStream != null || _audioContext != null;
    if (hadStream || _isListening) {
      _log('stop(gen=$gen) wasListening=$_isListening samples=$_sampleCount');
    }
    _isListening = false;
    _pollTimer?.cancel();
    _pollTimer = null;

    final stream = _mediaStream;
    final ctx = _audioContext;
    _mediaStream = null;
    _audioContext = null;
    _analyser = null;
    _silentSink?.disconnect();
    _silentSink = null;

    if (stream != null) {
      final tracks = stream.getTracks().toDart;
      for (final track in tracks) {
        track.stop();
      }
    }

    if (ctx != null) {
      try {
        await ctx.close().toDart;
      } catch (e) {
        _log('stop(gen=$gen) close warning: $e');
      }
    }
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
