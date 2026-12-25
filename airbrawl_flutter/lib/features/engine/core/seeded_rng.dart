/// Deterministic integer PRNG (LCG) safe on both Dart VM and JS/Web.
///
/// Always masks to 31 bits so arithmetic never diverges between 64-bit native
/// ints and 53-bit JavaScript doubles.
class SeededRng {
  SeededRng(int seed)
    : _state = (seed & 0x7FFFFFFF) == 0 ? 1 : (seed & 0x7FFFFFFF);

  int _state;

  int get state => _state;

  /// Returns a deterministic integer in `[0, 0x7FFFFFFF]`.
  int nextInt31() {
    _state = ((_state * 1103515245) + 12345) & 0x7FFFFFFF;
    return _state;
  }

  /// Returns a deterministic integer in `[0, max)`.
  int nextInt(int max) {
    if (max <= 1) return 0;
    return nextInt31() % max;
  }

  /// Returns a deterministic double in `[0.0, 1.0)`.
  double nextDouble() => nextInt31() / 0x80000000;

  /// Returns a deterministic double in `[min, max)`.
  double nextRange(double min, double max) => min + (max - min) * nextDouble();
}
