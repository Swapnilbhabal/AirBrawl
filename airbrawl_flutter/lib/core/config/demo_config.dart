/// Demo-friendly toggles for live hackathon stage presentations.
class DemoConfig {
  const DemoConfig._();

  /// When true, matches run 1 round of 30 seconds instead of best-of-3 x 40s.
  static const bool quickMatch = false;
  static const int quickMatchRoundsToWin = 1;
  static const int quickMatchDurationSeconds = 30;
}
