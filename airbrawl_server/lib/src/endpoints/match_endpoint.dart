import 'package:serverpod/serverpod.dart';

import '../generated/protocol.dart';
import '../services/auth_guard.dart';
import '../services/rate_limiter.dart';
import '../services/room_hub.dart';
import '../services/score_calculator.dart';

/// Persists completed Practice & Arena matches with authoritative server-side
/// validation, clamping, and score computation.
class MatchEndpoint extends Endpoint {
  static final RateLimiter _saveLimiter = RateLimiter(
    maxEvents: 20,
    window: const Duration(minutes: 1),
  );

  Future<MatchRecord> saveMatch(
    Session session,
    String token,
    MatchDraft draft,
  ) async {
    final player = await AuthGuard.requirePlayer(session, token);
    if (!_saveLimiter.allow(player.token)) {
      throw ApiException(
        message: 'Too many match saves, please slow down.',
        code: 'rate_limited',
      );
    }

    final safeDealt = ScoreCalculator.clampFinite(
      draft.damageDealt,
      0.0,
      ScoreCalculator.maxDamageAllowed,
    );
    final safeTaken = ScoreCalculator.clampFinite(
      draft.damageTaken,
      0.0,
      ScoreCalculator.maxDamageAllowed,
    );
    final safeCharge = ScoreCalculator.clampFinite(
      draft.maxChargeLevel,
      0.0,
      1.0,
    );
    final safeSupers = draft.superMovesLanded.clamp(
      0,
      ScoreCalculator.maxSupersAllowed,
    );
    final safeRoundsWon = draft.roundsWon.clamp(
      0,
      ScoreCalculator.maxRoundsAllowed,
    );
    final safeRoundsLost = draft.roundsLost.clamp(
      0,
      ScoreCalculator.maxRoundsAllowed,
    );
    final safeDuration = draft.durationSeconds.clamp(
      1,
      ScoreCalculator.maxDurationSeconds,
    );
    final winnerSide = draft.winnerSide == 'right' ? 'right' : 'left';
    final isWin = winnerSide == 'left';

    final computedScore = ScoreCalculator.computeScore(
      damageDealt: safeDealt,
      damageTaken: safeTaken,
      maxChargeLevel: safeCharge,
      superMovesLanded: safeSupers,
      durationSeconds: safeDuration,
      isWin: isWin,
    );

    final record = await MatchRecord.db.insertRow(
      session,
      MatchRecord(
        mode: draft.mode,
        roomCode: draft.roomCode != null
            ? RoomHub.normalizeCode(draft.roomCode!)
            : null,
        leftName: AuthGuard.sanitizeNickname(draft.leftName),
        rightName: AuthGuard.sanitizeNickname(draft.rightName),
        winnerSide: winnerSide,
        damageDealt: safeDealt,
        damageTaken: safeTaken,
        maxChargeLevel: safeCharge,
        superMovesLanded: safeSupers,
        roundsWon: safeRoundsWon,
        roundsLost: safeRoundsLost,
        durationSeconds: safeDuration,
        score: computedScore,
        playerToken: player.token,
        createdAt: DateTime.now().toUtc(),
      ),
    );

    // End room cleanly when an Arena match concludes.
    if (draft.mode == MatchMode.arena && draft.roomCode != null) {
      final cleanCode = RoomHub.normalizeCode(draft.roomCode!);
      final room = await Room.db.findFirstRow(
        session,
        where: (t) => t.code.equals(cleanCode),
      );
      if (room != null && room.hostToken == player.token) {
        room.state = RoomState.ended;
        room.updatedAt = DateTime.now().toUtc();
        await Room.db.updateRow(session, room);
        RoomHub.instance.disposeRoom(cleanCode);
      }
    }

    return record;
  }

  Future<List<MatchRecord>> getMyMatches(
    Session session,
    String token, {
    int limit = 20,
  }) async {
    final player = await AuthGuard.requirePlayer(session, token);
    final safeLimit = limit.clamp(1, 50);
    return MatchRecord.db.find(
      session,
      where: (t) => t.playerToken.equals(player.token),
      orderBy: (t) => t.createdAt.desc(),
      limit: safeLimit,
    );
  }
}
