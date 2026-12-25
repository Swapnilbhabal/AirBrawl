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

  // --- Adaptive dBFS voice + air-blow ROAR detection (calibrated on SM_M315F) ---
  /// Automatic room+speaker calibration window when a motion match starts.
  static const int micStartupCalibrationMs = 600;

  /// Hard timeout ensuring calibration never gets stuck even if frames lag.
  static const int micCalibrationMaxMs = 950;

  /// Fallback noise floor (dBFS) before calibration completes.
  static const double micDefaultNoiseFloorDbfs = -45.0;

  /// Bounds keeping calibrated noise floor sane even in silence or loud rooms.
  static const double micMinNoiseFloorDbfs = -62.0;
  static const double micMaxNoiseFloorDbfs = -28.0;

  /// Rolling window (max samples, ~2.5 s at 80 ms chunks) for continuous
  /// ambient+speaker floor estimation at the 55th percentile.
  static const int micRollingFloorMaxSamples = 32;

  /// Absolute minimum linear RMS gates (derived from live Galaxy M31 logs:
  /// quiet room 0.001–0.008, speaker BGM 0.01–0.06, blow 0.06–0.25, shout 0.10–0.37).
  static const double micMinTriggerRmsShout = 0.095; // ~ -20.4 dBFS
  static const double micMinTriggerRmsBlow = 0.055; // ~ -25.2 dBFS

  /// Margin above rolling ambient+speaker floor (dB).
  static const double micDetectionMarginDb = 10.5;
  static const double micBlowMarginDb = 8.5;

  /// Extra margin (dB) applied during loud game SFX / ROAR playback bursts so
  /// speaker output does not falsely charge ROAR.
  static const double micPlaybackBleedMarginDb = 5.0;

  /// Minimum zero-crossing rate (ZCR) distinguishing broadband air blowing
  /// from low-frequency hum, speaker bass, and handling rumble.
  static const double micBlowMinZcr = 0.14;

  /// Maximum peak/RMS crest factor allowed for sustained input (rejects sharp
  /// isolated clicks, taps, and claps).
  static const double micMaxClickCrestFactor = 5.2;

  /// Dynamic span (dB) mapped from detection threshold (0.0) to full intensity (1.0).
  static const double micDynamicSpanDb = 16.0;

  /// Gentle adaptive tracking rate when room is quiet and player is not charging.
  static const double micAdaptiveFloorAlpha = 0.02;

  /// Sustained normalized loudness needed to auto-start ROAR when super is full.
  static const double micRoarTriggerLevel = 0.25;

  /// Minimum sustained duration (ms) above BOTH absolute RMS and +dB margin
  /// to reject coughs, claps, punch thuds, and speaker pops.
  static const int micRoarTriggerHoldMs = 180;

  /// Delay (ms) after super meter reaches 100% before hands-free mic can arm,
  /// ensuring the hit SFX that filled the meter never auto-triggers ROAR.
  static const int micSuperReadyArmDelayMs = 500;

  /// Quiet duration (ms) during active charge window before auto-firing ROAR.
  static const int micRoarReleaseQuietMs = 650;

  /// Fraction of trigger level below which a charging player is considered quiet.
  static const double micRoarQuietFactor = 0.40;

  // --- Debug graph buffer ---
  static const int debugHistoryLength = 120;
}
