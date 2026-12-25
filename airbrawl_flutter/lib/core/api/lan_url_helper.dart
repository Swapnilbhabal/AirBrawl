import 'dart:convert';

/// Parsed LAN discovery info returned by `client.player.lanInfo()`.
class ServerLanInfo {
  const ServerLanInfo({
    this.lanIp,
    this.apiScheme = 'http',
    this.apiPort,
    this.webScheme = 'http',
    this.webPort,
    this.apiUrl,
    this.isDevelopment = false,
  });

  final String? lanIp;
  final String apiScheme;
  final int? apiPort;
  final String webScheme;
  final int? webPort;
  final String? apiUrl;
  final bool isDevelopment;

  static ServerLanInfo? tryParseJson(String raw) {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return null;
      return ServerLanInfo(
        lanIp: (decoded['lanIp'] as String?)?.trim(),
        apiScheme: (decoded['apiScheme'] as String?)?.trim() ?? 'http',
        apiPort: (decoded['apiPort'] as num?)?.toInt(),
        webScheme: (decoded['webScheme'] as String?)?.trim() ?? 'http',
        webPort: (decoded['webPort'] as num?)?.toInt(),
        apiUrl: (decoded['apiUrl'] as String?)?.trim(),
        isDevelopment: decoded['isDevelopment'] == true,
      );
    } catch (_) {
      return null;
    }
  }
}

/// Pure URL helper for LAN development mode (zero Flutter imports, zero
/// hardcoded IP addresses or ports).
class LanUrlHelper {
  LanUrlHelper._();

  /// Returns `true` for localhost / loopback / unspecified hostnames.
  static bool isLocalhostHost(String host) {
    final lower = host.trim().toLowerCase();
    return lower == 'localhost' ||
        lower == '127.0.0.1' ||
        lower == '::1' ||
        lower == '[::1]' ||
        lower == '0.0.0.0';
  }

  /// Returns `true` for RFC 1918 private LAN IPv4 addresses.
  static bool isPrivateLanIpv4(String host) {
    final segments = host.trim().split('.');
    if (segments.length != 4) return false;
    final parts = <int>[];
    for (final s in segments) {
      final v = int.tryParse(s);
      if (v == null || v < 0 || v > 255) return false;
      parts.add(v);
    }
    if (parts[0] == 10) return true;
    if (parts[0] == 192 && parts[1] == 168) return true;
    if (parts[0] == 172 && parts[1] >= 16 && parts[1] <= 31) return true;
    return false;
  }

  /// Resolves the effective Serverpod API base URL (which Serverpod's [Client]
  /// also uses for WebSocket `roomChannel` connections).
  ///
  /// On Flutter Web, if the browser opened the app via a private LAN IPv4
  /// (e.g. `http://192.168.1.42:55123/`) while `configuredApiUrl` still points
  /// to `localhost`, swap only the host to `pageUri.host` so HTTP RPC and
  /// WebSocket traffic reach the laptop instead of the phone itself.
  /// Localhost-only laptop dev and Cloud URLs remain untouched.
  static String resolveEffectiveApiUrl({
    required String configuredApiUrl,
    required Uri pageUri,
    required bool isWeb,
  }) {
    if (!isWeb) return configuredApiUrl;
    if (!pageUri.hasScheme || pageUri.host.isEmpty) return configuredApiUrl;
    if (!isPrivateLanIpv4(pageUri.host)) return configuredApiUrl;

    final parsed = Uri.tryParse(configuredApiUrl);
    if (parsed == null || !isLocalhostHost(parsed.host)) {
      return configuredApiUrl;
    }
    return parsed.replace(host: pageUri.host).toString();
  }

  /// Builds the Arena Host QR / join URL dynamically using the active web port
  /// and detected LAN IPv4 address (never hardcoded).
  ///
  /// - If the browser is already opened on a LAN IP or Cloud domain, keep
  ///   `pageUri.origin` untouched.
  /// - If the browser is opened on `localhost` and `detectedLanIp` is known,
  ///   replace only the host with `detectedLanIp` while preserving the exact
  ///   scheme and active port from `pageUri` (or `fallbackWebPort`).
  /// - Returns `usesLocalhostFallback: true` when no reachable LAN IP is known
  ///   so the UI can display a clear warning instead of a broken QR silently.
  static ({String url, bool usesLocalhostFallback}) buildArenaJoinUrl({
    required Uri pageUri,
    required String roomCode,
    String? detectedLanIp,
    int? fallbackWebPort,
    String? fallbackWebScheme,
  }) {
    final safeCode = roomCode.trim().isEmpty
        ? '----'
        : roomCode.trim().toUpperCase();
    final hasPageHost = pageUri.hasScheme && pageUri.host.isNotEmpty;
    final cleanLanIp = detectedLanIp?.trim();
    final hasLanIp = cleanLanIp != null && cleanLanIp.isNotEmpty;

    if (hasPageHost && !isLocalhostHost(pageUri.host)) {
      return (
        url: '${pageUri.origin}/#/join?code=$safeCode',
        usesLocalhostFallback: false,
      );
    }

    final scheme = hasPageHost ? pageUri.scheme : (fallbackWebScheme ?? 'http');
    final port = (hasPageHost && pageUri.hasPort)
        ? pageUri.port
        : fallbackWebPort;

    if (hasLanIp) {
      final hostUri = Uri(scheme: scheme, host: cleanLanIp, port: port);
      return (
        url: '$hostUri/#/join?code=$safeCode',
        usesLocalhostFallback: false,
      );
    }

    final fallbackHost = hasPageHost ? pageUri.host : 'localhost';
    final fallbackUri = Uri(scheme: scheme, host: fallbackHost, port: port);
    return (
      url: '$fallbackUri/#/join?code=$safeCode',
      usesLocalhostFallback: true,
    );
  }
}
