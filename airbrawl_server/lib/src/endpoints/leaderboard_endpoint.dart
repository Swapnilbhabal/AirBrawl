import 'package:serverpod/serverpod.dart';

import '../generated/protocol.dart';

/// Public Hall of Fame endpoint returning top player scores from PostgreSQL.
class LeaderboardEndpoint extends Endpoint {
  Future<List<LeaderboardEntry>> topScores(
    Session session, {
    int limit = 10,
  }) async {
    final safeLimit = limit.clamp(1, 50);
    final records = await MatchRecord.db.find(
      session,
      orderBy: (t) => t.score.desc(),
      limit: 500,
    );

    final byToken = <String, ({String name, int best, int wins, int count})>{};
    for (final r in records) {
      final isWin = r.winnerSide == 'left';
      final prev = byToken[r.playerToken];
      if (prev == null) {
        byToken[r.playerToken] = (
          name: r.leftName,
          best: r.score,
          wins: isWin ? 1 : 0,
          count: 1,
        );
      } else {
        byToken[r.playerToken] = (
          name: prev.name,
          best: r.score > prev.best ? r.score : prev.best,
          wins: prev.wins + (isWin ? 1 : 0),
          count: prev.count + 1,
        );
      }
    }

    final entries =
        byToken.values
            .map(
              (v) => LeaderboardEntry(
                playerName: v.name,
                bestScore: v.best,
                wins: v.wins,
                matches: v.count,
              ),
            )
            .toList()
          ..sort((a, b) => b.bestScore.compareTo(a.bestScore));

    return entries.take(safeLimit).toList(growable: false);
  }
}
