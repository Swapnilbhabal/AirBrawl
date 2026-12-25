import 'dart:convert';
import 'dart:math' as math;

import 'package:serverpod/serverpod.dart';

import '../generated/protocol.dart';

/// Shared authorization, token validation, nickname sanitization, and TTL
/// cleanup helpers used across every AirBrawl endpoint.
class AuthGuard {
  const AuthGuard._();

  static final math.Random _rng = math.Random.secure();
  static const Duration roomTtl = Duration(hours: 2);

  static String generateToken() {
    final bytes = List<int>.generate(24, (_) => _rng.nextInt(256));
    return base64UrlEncode(bytes).replaceAll('=', '');
  }

  static String sanitizeNickname(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return 'Fighter';
    final cleaned = trimmed.replaceAll(RegExp(r'[\r\n\t]'), ' ');
    return cleaned.length > 20 ? cleaned.substring(0, 20) : cleaned;
  }

  /// Validates [token] against PostgreSQL and updates `lastSeenAt`.
  /// Throws [ApiException] if missing or unknown.
  static Future<PlayerSession> requirePlayer(
    Session session,
    String token,
  ) async {
    final clean = token.trim();
    if (clean.length < 16 || clean.length > 64) {
      throw ApiException(message: 'Invalid player token', code: 'unauthorized');
    }
    final player = await PlayerSession.db.findFirstRow(
      session,
      where: (t) => t.token.equals(clean),
    );
    if (player == null) {
      throw ApiException(
        message: 'Player session not found',
        code: 'unauthorized',
      );
    }
    final now = DateTime.now().toUtc();
    if (now.difference(player.lastSeenAt).inSeconds > 30) {
      player.lastSeenAt = now;
      await PlayerSession.db.updateRow(session, player);
    }
    return player;
  }

  /// Deletes expired rooms (cascading participants) older than [roomTtl].
  static Future<void> cleanupExpiredRooms(Session session) async {
    final cutoff = DateTime.now().toUtc().subtract(roomTtl);
    final stale = await Room.db.find(
      session,
      where: (t) => t.updatedAt < cutoff,
      limit: 20,
    );
    for (final room in stale) {
      await Room.db.deleteRow(session, room);
    }
  }
}
