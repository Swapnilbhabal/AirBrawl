import 'dart:async';
import 'dart:math' as math;

import '../generated/protocol.dart';

/// Pure-logic authorization, room-code generation, and 100 ms Crowd Roar
/// aggregator for active Arena rooms.
class RoomHub {
  RoomHub._();

  static final RoomHub instance = RoomHub._();

  /// Ambiguous characters (`0`, `O`, `1`, `I`, `L`) intentionally omitted.
  static const String _codeAlphabet = 'ABCDEFGHJKMNPQRSTUVWXYZ23456789';
  static final math.Random _rng = math.Random.secure();

  final Map<String, RoomRoarAggregator> _aggregators =
      <String, RoomRoarAggregator>{};

  static String generateRoomCode() {
    final buf = StringBuffer();
    for (int i = 0; i < 4; i++) {
      buf.write(_codeAlphabet[_rng.nextInt(_codeAlphabet.length)]);
    }
    return buf.toString();
  }

  static String normalizeCode(String raw) => raw.trim().toUpperCase();

  /// Server-side stream authorization rule (SPEC_V2 section 4):
  /// - Controller (`player1` / `player2`): ONLY `input` / `guard` for ITS side, or `ping`.
  /// - Spectator: ONLY `roar`, or `ping`.
  /// - Host: ONLY `hit` / `roomState` / `matchEvent`, or `ping`.
  static bool isMessageAllowed({
    required ParticipantRole senderRole,
    required RoomMessage message,
  }) {
    if (message.type == RoomMessageType.ping) return true;

    switch (senderRole) {
      case ParticipantRole.host:
        return message.type == RoomMessageType.hit ||
            message.type == RoomMessageType.roomState ||
            message.type == RoomMessageType.matchEvent;
      case ParticipantRole.player1:
        if (message.type != RoomMessageType.input &&
            message.type != RoomMessageType.guard) {
          return false;
        }
        return message.side == null || message.side == 'left';
      case ParticipantRole.player2:
        if (message.type != RoomMessageType.input &&
            message.type != RoomMessageType.guard) {
          return false;
        }
        return message.side == null || message.side == 'right';
      case ParticipantRole.spectator:
        return message.type == RoomMessageType.roar;
    }
  }

  RoomRoarAggregator aggregatorFor(String roomCode) {
    return _aggregators.putIfAbsent(
      roomCode,
      () => RoomRoarAggregator(roomCode: roomCode),
    );
  }

  void ensureAggregatorTimer({
    required String roomCode,
    required void Function(RoomMessage roarUpdate) onUpdate,
  }) {
    aggregatorFor(roomCode).startTimer(onUpdate);
  }

  void disposeRoom(String roomCode) {
    final agg = _aggregators.remove(roomCode);
    agg?.dispose();
  }
}

/// Aggregates incoming spectator `roar` samples every 100 ms into smoothed
/// per-side `roarUpdate` levels (weighted average capped cleanly at `1.0`).
class RoomRoarAggregator {
  RoomRoarAggregator({
    required this.roomCode,
    this.smoothingAlpha = 0.35,
  });

  final String roomCode;
  final double smoothingAlpha;

  final Map<String, ({double level, String side, int tsMs})> _latestByToken =
      <String, ({double level, String side, int tsMs})>{};

  double _smoothedLeft = 0.0;
  double _smoothedRight = 0.0;
  int _seq = 0;
  Timer? _timer;

  double get smoothedLeft => _smoothedLeft;
  double get smoothedRight => _smoothedRight;
  int get activeCrowdCount => _latestByToken.length;

  void recordRoar({
    required String token,
    required String side,
    required double level,
    int? nowMs,
  }) {
    if (side != 'left' && side != 'right') return;
    final clamped = level.isFinite ? level.clamp(0.0, 1.0) : 0.0;
    _latestByToken[token] = (
      level: clamped,
      side: side,
      tsMs: nowMs ?? DateTime.now().millisecondsSinceEpoch,
    );
  }

  /// Computes one 100 ms aggregation step (exported for unit tests).
  RoomMessage step({int? nowMs}) {
    final now = nowMs ?? DateTime.now().millisecondsSinceEpoch;
    // Drop stale spectator samples older than 1.5 s
    _latestByToken.removeWhere((_, sample) => (now - sample.tsMs) > 1500);

    double leftSum = 0.0;
    int leftCount = 0;
    double rightSum = 0.0;
    int rightCount = 0;

    for (final s in _latestByToken.values) {
      if (s.side == 'left') {
        leftSum += s.level;
        leftCount++;
      } else {
        rightSum += s.level;
        rightCount++;
      }
    }

    // Average boosted slightly by crowd participation factor (capped at 1.0)
    double combine(double sum, int count) {
      if (count == 0) return 0.0;
      final avg = sum / count;
      final weight = math.min(1.5, 1.0 + (count - 1) * 0.12);
      return (avg * weight).clamp(0.0, 1.0);
    }

    final targetL = combine(leftSum, leftCount);
    final targetR = combine(rightSum, rightCount);
    _smoothedLeft = (_smoothedLeft + smoothingAlpha * (targetL - _smoothedLeft))
        .clamp(0.0, 1.0);
    _smoothedRight =
        (_smoothedRight + smoothingAlpha * (targetR - _smoothedRight)).clamp(
          0.0,
          1.0,
        );

    return RoomMessage(
      type: RoomMessageType.roarUpdate,
      roomCode: roomCode,
      senderRole: ParticipantRole.host,
      seq: ++_seq,
      leftRoar: _smoothedLeft,
      rightRoar: _smoothedRight,
      crowdCount: _latestByToken.length,
      sentAtMs: now,
    );
  }

  void startTimer(void Function(RoomMessage update) onUpdate) {
    if (_timer != null) return;
    _timer = Timer.periodic(const Duration(milliseconds: 100), (_) {
      onUpdate(step());
    });
  }

  void dispose() {
    _timer?.cancel();
    _timer = null;
    _latestByToken.clear();
  }
}
