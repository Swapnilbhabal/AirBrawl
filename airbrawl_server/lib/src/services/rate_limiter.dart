import 'dart:collection';

/// Simple in-memory per-key sliding-window rate limiter.
class RateLimiter {
  RateLimiter({
    required this.maxEvents,
    required this.window,
  });

  final int maxEvents;
  final Duration window;
  final Map<String, ListQueue<int>> _buckets = <String, ListQueue<int>>{};

  /// Returns `true` if the event is allowed, `false` if rate-limited.
  bool allow(String key, {int? nowMs}) {
    final now = nowMs ?? DateTime.now().millisecondsSinceEpoch;
    final cutoff = now - window.inMilliseconds;
    final queue = _buckets.putIfAbsent(key, () => ListQueue<int>());

    while (queue.isNotEmpty && queue.first < cutoff) {
      queue.removeFirst();
    }
    if (queue.length >= maxEvents) {
      return false;
    }
    queue.addLast(now);
    return true;
  }

  void clear(String key) => _buckets.remove(key);

  /// Prunes idle buckets periodically to avoid unbounded memory growth.
  void prune({int? nowMs}) {
    final now = nowMs ?? DateTime.now().millisecondsSinceEpoch;
    final cutoff = now - window.inMilliseconds;
    _buckets.removeWhere((_, queue) {
      while (queue.isNotEmpty && queue.first < cutoff) {
        queue.removeFirst();
      }
      return queue.isEmpty;
    });
  }
}
