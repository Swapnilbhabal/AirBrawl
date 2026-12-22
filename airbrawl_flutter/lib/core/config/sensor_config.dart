/// All tunable thresholds and timing constants for motion and microphone input.
class SensorConfig {
  const SensorConfig._();

  // --- Accelerometer smoothing & punch detection ---
  /// EMA smoothing factor for raw acceleration magnitude (0..1). Higher = snappier.
  static const double magnitudeEmaAlpha = 0.45;

  /// Minimum spike threshold (m/s^2) after removing gravity (`userAccelerometer`).
  static const double punchFloorThreshold = 11.0;

  /// Multiplier applied to measured baseline RMS vibration noise.
  static const double noiseMultiplier = 3.2;

  /// Commute mode multiplier applied on top of baseline noise.
  static const double commuteNoiseMultiplier = 4.6;

  /// Commute mode absolute threshold floor (m/s^2).
  static const double commuteFloorThreshold = 16.0;

  /// Minimum duration (ms) acceleration must stay above threshold in Commute mode.
  static const int commuteMinFlickMs = 45;

  /// Minimum duration (ms) in normal mode (prevents single-sample glitches).
  static const int normalMinFlickMs = 0;

  /// Refractory window (ms) after a detected punch to ignore ring-down echoes.
  static const int punchRefractoryMs = 250;

  /// Peak capture window (ms) after threshold crossing before emitting a punch.
  static const int punchPeakWindowMs = 80;

  // --- Punch intensity tiers (peak m/s^2) ---
  static const double tierMediumPeak = 18.0;
  static const double tierHeavyPeak = 26.0;

  // --- Template matching ---
  /// Number of reps requested per punch type during calibration.
  static const int templateRepsPerKind = 3;

  /// Minimum cosine similarity required to accept a calibrated template match.
  static const double minTemplateSimilarity = 0.45;

  // --- Guard detection (jerk = |d(mag)/dt| in m/s^3) ---
  /// Maximum jerk considered "still" enough to hold guard.
  static const double guardJerkThreshold = 18.0;

  /// Commute mode relaxes guard jerk tolerance slightly for bus/train hum.
  static const double commuteGuardJerkThreshold = 26.0;

  /// How long (ms) jerk must remain below threshold to activate guard.
  static const int guardHoldMs = 250;

  /// Instant spike multiplier relative to effective punch threshold that drops guard.
  static const double guardBreakSpikeFactor = 0.65;

  // --- Calibration windows ---
  static const int noiseCalibrationMs = 2000;
  static const int micAmbientCalibrationMs = 1000;
  static const int micBlowCalibrationMs = 1000;

  // --- Sensitivity slider range ---
  static const double minSensitivity = 0.5;
  static const double maxSensitivity = 1.8;
  static const double defaultSensitivity = 1.0;

  // --- Microphone normalization ---
  /// Default noise gate above ambient level (0..1 linear RMS).
  static const double micNoiseGate = 0.03;

  /// Default dynamic range above ambient+gate for SCREAM mode.
  static const double micScreamRange = 0.32;

  /// Default dynamic range above ambient+gate for BLOW mode before calibration.
  static const double micBlowDefaultRange = 0.22;

  /// Minimum valid range after blow calibration to avoid dividing by near-zero.
  static const double micMinRange = 0.05;

  /// Smoothing factors: fast attack, slow release.
  static const double micAttackAlpha = 0.65;
  static const double micReleaseAlpha = 0.14;

  /// Audio capture settings (PCM16 mono, processed in memory and discarded).
  static const int micSampleRate = 16000;
  static const int micNumChannels = 1;

  // --- Debug graph buffer ---
  static const int debugHistoryLength = 120;
}
