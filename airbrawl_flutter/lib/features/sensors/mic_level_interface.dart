/// Status of microphone access across mobile and web platforms.
enum MicPermissionState {
  unknown,
  granted,
  denied,
  permanentlyDenied,
  unavailable,
}

/// Cross-platform microphone loudness interface.
///
/// Only normalized linear RMS samples (0..1) leave the platform layer — zero
/// audio is ever written to disk, retained in memory, or sent to a server.
abstract class MicLevelService {
  /// Stream of raw linear RMS loudness values in `[0.0, 1.0]`.
  Stream<double> get rawRmsStream;

  /// Whether the microphone stream is actively capturing.
  bool get isListening;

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
