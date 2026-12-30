import 'dart:convert';

import 'package:serverpod/serverpod.dart';

import '../generated/protocol.dart';
import '../services/auth_guard.dart';
import '../services/lan_network.dart';
import '../services/rate_limiter.dart';

/// Anonymous identity & health-check endpoint.
class PlayerEndpoint extends Endpoint {
  static final RateLimiter _registerLimiter = RateLimiter(
    maxEvents: 30,
    window: const Duration(minutes: 1),
  );

  /// Cheap unauthenticated health check used by Settings -> Test Connection.
  Future<String> ping(Session session) async {
    return 'ok:${DateTime.now().toUtc().millisecondsSinceEpoch}';
  }

  /// Development-only LAN discovery endpoint returning the active IPv4 address
  /// and configured API / web server ports as compact JSON so the Arena Host
  /// QR code works seamlessly from phones on the same Wi-Fi without hardcoded
  /// IPs or ports. In non-development modes `lanIp` is always `null`.
  Future<String> lanInfo(Session session) async {
    final isDev = session.serverpod.runMode == ServerpodRunMode.development;
    final apiCfg = session.serverpod.config.apiServer;
    final webCfg = session.serverpod.config.webServer;
    final lanIp = isDev ? await LanNetwork.detectActiveIpv4() : null;
    final configuredApiUrl = Uri(
      scheme: apiCfg.publicScheme,
      host: apiCfg.publicHost,
      port: apiCfg.publicPort,
      path: '/',
    ).toString();
    final apiUrl = lanIp != null
        ? Uri(
            scheme: apiCfg.publicScheme,
            host: lanIp,
            port: apiCfg.publicPort,
          ).toString()
        : LanNetwork.resolveApiUrlForRequest(
            configuredApiUrl: configuredApiUrl,
            requestHost: webCfg?.publicHost,
            isDevelopmentMode: isDev,
          );
    final configuredWebOrigin = webCfg != null
        ? Uri(
            scheme: webCfg.publicScheme,
            host: webCfg.publicHost,
            port: webCfg.publicPort,
          ).origin
        : null;
    final webOrigin = LanNetwork.resolveWebOriginForRequest(
      configuredWebOrigin: configuredWebOrigin,
      apiHost: apiCfg.publicHost,
      isDevelopmentMode: isDev,
    );
    return jsonEncode(<String, Object?>{
      'lanIp': lanIp,
      'apiScheme': apiCfg.publicScheme,
      'apiPort': apiCfg.publicPort,
      'webScheme': webCfg?.publicScheme,
      'webPort': webCfg?.publicPort,
      'webOrigin': webOrigin,
      'apiUrl': apiUrl,
      'isDevelopment': isDev,
    });
  }

  /// Registers an anonymous player with a sanitized nickname and returns a
  /// random persisted session token.
  Future<PlayerSession> registerPlayer(
    Session session,
    String nickname,
  ) async {
    if (!_registerLimiter.allow('global')) {
      throw ApiException(
        message: 'Too many registrations, please try again shortly.',
        code: 'rate_limited',
      );
    }
    final cleanName = AuthGuard.sanitizeNickname(nickname);
    final now = DateTime.now().toUtc();
    final created = PlayerSession(
      token: AuthGuard.generateToken(),
      nickname: cleanName,
      createdAt: now,
      lastSeenAt: now,
    );
    return PlayerSession.db.insertRow(session, created);
  }

  /// Updates nickname / lastSeenAt for an existing authenticated player.
  Future<PlayerSession> touch(
    Session session,
    String token, {
    String? nickname,
  }) async {
    final player = await AuthGuard.requirePlayer(session, token);
    if (nickname != null && nickname.trim().isNotEmpty) {
      player.nickname = AuthGuard.sanitizeNickname(nickname);
    }
    player.lastSeenAt = DateTime.now().toUtc();
    return PlayerSession.db.updateRow(session, player);
  }
}
