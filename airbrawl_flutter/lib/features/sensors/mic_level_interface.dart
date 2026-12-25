/// Status of microphone access across mobile and web platforms.
enum MicPermissionState {
  unknown,
  granted,
  denied,
  permanentlyDenied,
  unavailable,
}

/// Short-window acoustic features computed in memory from raw PCM samples.
/// Used to distinguish shouting/voice, deliberate air blowing, room noise,
/// and isolated impacts/clicks without storing or uploading any audio.
class MicFrameFeatures {
  const MicFrameFeatures({
    required this.rms,
    this.zcr = 0.0,
    this.crestFactor = 1.0,
    this.peak = 0.0,
  });

  /// Normalized linear RMS loudness in `[0.0, 1.0]`.
  final double rms;

  /// Zero-crossing rate in `[0.0, 1.0]` (elevated for broadband air blowing).
  final double zcr;

  /// Ratio of peak sample amplitude to RMS (`peak / rms`). Very high values
  /// (`> 5`) indicate sharp clicks/taps rather than sustained voice or airflow.
  final double crestFactor;

  /// Peak normalized sample amplitude in `[0.0, 1.0]`.
  final double peak;
}

/// Cross-platform microphone loudness interface.
///
/// Only numeric features leave the platform layer — zero audio is ever written
/// to disk, retained in memory, or sent to a server.
abstract class MicLevelService {
  /// Stream of raw linear RMS loudness values in `[0.0, 1.0]`.
  Stream<double> get rawRmsStream;

  /// Stream of short-window acoustic features (`rms`, `zcr`, `crestFactor`).
  Stream<MicFrameFeatures> get frameFeaturesStream;

  /// Whether the microphone stream is actively capturing.
  bool get isListening;

  /// Number of audio sample chunks processed since the latest [start].
  int get sampleCount;

  /// Last initialization or runtime error message, if any.
  String? get lastError;

  /// Checks current permission status without triggering a system prompt.
  Future<MicPermissionState> checkPermission();

  /// Triggers the OS/browser permission prompt (call ONLY after showing an
  /// on-screen rationale dialog).
  Future<MicPermissionState> requestPermission();

  /// Starts streaming raw RMS values in memory. Returns the resulting state.
  Future<MicPermissionState> start();

  /// Stops capturing and releases microphone hardware.
  Future<void> stop();

  /// Opens OS app settings when permission is permanently denied (mobile).
  Future<bool> openSettings();

  /// Releases all streams and native resources.
  Future<void> dispose();
}
