import 'dart:convert';

/// Parsed LAN discovery info returned by `client.player.lanInfo()`.
class ServerLanInfo {
  const ServerLanInfo({
    this.lanIp,
    this.apiScheme = 'http',
    this.apiPort,
    this.webScheme = 'http',
    this.webPort,
    this.webOrigin,
    this.apiUrl,
    this.isDevelopment = false,
  });

  final String? lanIp;
  final String apiScheme;
  final int? apiPort;
  final String webScheme;
  final int? webPort;
  final String? webOrigin;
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
        webOrigin: (decoded['webOrigin'] as String?)?.trim(),
        apiUrl: (decoded['apiUrl'] as String?)?.trim(),
        isDevelopment: decoded['isDevelopment'] == true,
      );
    } catch (_) {
      return null;
    }
  }
}

/// Pure URL helper for LAN development mode and production origin safety
/// (zero Flutter imports, zero hardcoded IP addresses or ports).
class LanUrlHelper {
  LanUrlHelper._();

  static final RegExp _roomCodePattern = RegExp(r'^[A-Z0-9]{4}$');

  /// Returns `true` only for a real 4-character alphanumeric room code
  /// (rejects empty strings, `----`, whitespace, or partial codes).
  static bool isValidRoomCode(String? code) {
    if (code == null) return false;
    final clean = code.trim().toUpperCase();
    return _roomCodePattern.hasMatch(clean);
  }

  /// Returns `true` for localhost / loopback / unspecified hostnames.
  static bool isLocalhostHost(String host) {
    final lower = host.trim().toLowerCase();
    return lower == 'localhost' ||
        lower == '127.0.0.1' ||
        lower == '::1' ||
        lower == '[::1]' ||
        lower == '0.0.0.0';
  }

  /// Returns `true` for unconfigured template placeholder domains
  /// (e.g. `api.examplepod.com`).
  static bool isPlaceholderHost(String host) {
    final lower = host.trim().toLowerCase();
    return lower == 'examplepod.com' || lower.endsWith('.examplepod.com');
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

  /// Returns `true` when [pageUri] is a deployed public origin (not localhost,
  /// loopback, or a private RFC 1918 LAN IPv4).
  static bool isDeployedOrigin(Uri pageUri) {
    if (!pageUri.hasScheme || pageUri.host.isEmpty) return false;
    final scheme = pageUri.scheme.toLowerCase();
    if (scheme != 'http' && scheme != 'https') return false;
    return !isLocalhostHost(pageUri.host) && !isPrivateLanIpv4(pageUri.host);
  }

  /// Derives the Serverpod Cloud API URL (`https://<project>.api.serverpod.space/`)
  /// from a Serverpod Cloud web app URI (`https://<project>.serverpod.space/`).
  /// Returns `null` if [pageUri] does not match a Serverpod Cloud host.
  static String? deriveServerpodCloudApiUrl(Uri pageUri) {
    if (!pageUri.hasScheme || pageUri.host.isEmpty) return null;
    final host = pageUri.host.trim().toLowerCase();
    const suffix = '.serverpod.space';
    if (!host.endsWith(suffix)) return null;
    if (host.endsWith('.api$suffix')) {
      return 'https://$host/';
    }
    final prefix = host.substring(0, host.length - suffix.length);
    if (prefix.isEmpty || prefix.contains('.')) return null;
    return 'https://$prefix.api$suffix/';
  }

  /// Derives the Serverpod Cloud web origin (`https://<project>.serverpod.space`)
  /// from a Serverpod Cloud API URL (`https://<project>.api.serverpod.space/`).
  /// Returns `null` if [rawApiUrl] is not a Serverpod Cloud API host.
  static String? deriveServerpodCloudWebOrigin(String? rawApiUrl) {
    if (rawApiUrl == null) return null;
    final parsed = Uri.tryParse(rawApiUrl.trim());
    if (parsed == null || !parsed.hasScheme || parsed.host.isEmpty) {
      return null;
    }
    final host = parsed.host.trim().toLowerCase();
    const apiSuffix = '.api.serverpod.space';
    if (!host.endsWith(apiSuffix)) return null;
    final prefix = host.substring(0, host.length - apiSuffix.length);
    if (prefix.isEmpty || prefix.contains('.')) return null;
    return 'https://$prefix.serverpod.space';
  }

  /// Resolves the effective Serverpod API base URL (which Serverpod's [Client]
  /// also uses for WebSocket `roomChannel` connections).
  ///
  /// - On Flutter Web over a private LAN IPv4 (`http://192.168.x.x:port/`),
  ///   rewrites a `localhost` API URL host to `pageUri.host` so HTTP RPC and
  ///   WebSocket traffic reach the laptop instead of the phone itself.
  /// - On localhost laptop dev (`http://localhost:port/`), keeps
  ///   `configuredApiUrl` untouched.
  /// - On a deployed web origin (e.g. `https://airbrawl.serverpod.space/`),
  ///   keeps a valid configured non-localhost/non-placeholder API URL untouched,
  ///   and prevents `localhost`, empty, invalid, or `examplepod.com` URLs from
  ///   leaking into production by deriving the deployed Serverpod Cloud API URL.
  static String resolveEffectiveApiUrl({
    required String configuredApiUrl,
    required Uri pageUri,
    required bool isWeb,
  }) {
    if (!isWeb) return configuredApiUrl;
    if (!pageUri.hasScheme || pageUri.host.isEmpty) return configuredApiUrl;

    if (isPrivateLanIpv4(pageUri.host)) {
      final parsed = Uri.tryParse(configuredApiUrl);
      if (parsed == null || !isLocalhostHost(parsed.host)) {
        return configuredApiUrl;
      }
      return parsed.replace(host: pageUri.host).toString();
    }

    if (isLocalhostHost(pageUri.host)) {
      return configuredApiUrl;
    }

    final parsed = Uri.tryParse(configuredApiUrl.trim());
    final hasValidProductionUrl =
        parsed != null &&
        parsed.hasScheme &&
        parsed.host.isNotEmpty &&
        !isLocalhostHost(parsed.host) &&
        !isPlaceholderHost(parsed.host) &&
        !isPrivateLanIpv4(parsed.host);

    if (hasValidProductionUrl) {
      return configuredApiUrl;
    }

    final derived = deriveServerpodCloudApiUrl(pageUri);
    if (derived != null) {
      return derived;
    }
    throw StateError(
      'Invalid production API URL "$configuredApiUrl" for deployed origin '
      '"${pageUri.origin}". Configure a valid HTTPS API endpoint instead of '
      'localhost, a private IP, or examplepod.com.',
    );
  }

  /// Builds the Arena Host QR / join URL dynamically.
  ///
  /// - Requires a valid 4-character alphanumeric [roomCode]; returns
  ///   `isValid: false` and an empty `url` when the room code is missing or
  ///   invalid so a broken `code=----` QR is never generated.
  /// - On a deployed domain (e.g. `https://airbrawl.serverpod.space/`) or LAN
  ///   IP, uses `pageUri.origin` untouched — never depends on laptop LAN IP
  ///   detection and never produces `localhost`.
  /// - On `localhost` in local development (`isDevelopment != false`), replaces
  ///   the host with `detectedLanIp` while preserving scheme and active port,
  ///   or flags `usesLocalhostFallback: true` when no LAN IP is detected.
  /// - When `isDevelopment == false` (production) and `pageUri` is somehow
  ///   localhost/empty without a non-localhost `fallbackWebOrigin`, refuses to
  ///   emit a localhost link (`url: ''`, `isValid: false`).
  static ({String url, bool usesLocalhostFallback, bool isValid})
  buildArenaJoinUrl({
    required Uri pageUri,
    required String? roomCode,
    String? detectedLanIp,
    int? fallbackWebPort,
    String? fallbackWebScheme,
    bool? isDevelopment,
    String? fallbackWebOrigin,
  }) {
    final cleanCode = roomCode?.trim().toUpperCase() ?? '';
    if (!isValidRoomCode(cleanCode)) {
      return (url: '', usesLocalhostFallback: false, isValid: false);
    }

    final pageScheme = pageUri.scheme.toLowerCase();
    final hasPageHost =
        (pageScheme == 'http' || pageScheme == 'https') &&
        pageUri.host.isNotEmpty;
    if (hasPageHost && !isLocalhostHost(pageUri.host)) {
      return (
        url: '${pageUri.origin}/#/join?code=$cleanCode',
        usesLocalhostFallback: false,
        isValid: true,
      );
    }

    final cleanFallbackOrigin = fallbackWebOrigin?.trim();
    if (cleanFallbackOrigin != null && cleanFallbackOrigin.isNotEmpty) {
      final parsedFallback = Uri.tryParse(cleanFallbackOrigin);
      final fbScheme = parsedFallback?.scheme.toLowerCase();
      final hasValidScheme = fbScheme == 'http' || fbScheme == 'https';
      if (parsedFallback != null &&
          hasValidScheme &&
          parsedFallback.host.isNotEmpty &&
          !isLocalhostHost(parsedFallback.host) &&
          !isPlaceholderHost(parsedFallback.host) &&
          (isDevelopment != false || !isPrivateLanIpv4(parsedFallback.host))) {
        return (
          url: '${parsedFallback.origin}/#/join?code=$cleanCode',
          usesLocalhostFallback: false,
          isValid: true,
        );
      }
    }

    if (isDevelopment == false) {
      return (url: '', usesLocalhostFallback: true, isValid: false);
    }

    final cleanLanIp = detectedLanIp?.trim();
    final hasLanIp =
        cleanLanIp != null &&
        cleanLanIp.isNotEmpty &&
        !isLocalhostHost(cleanLanIp);
    final scheme = hasPageHost ? pageUri.scheme : (fallbackWebScheme ?? 'http');
    final port = (hasPageHost && pageUri.hasPort)
        ? pageUri.port
        : fallbackWebPort;

    if (hasLanIp) {
      final hostUri = Uri(scheme: scheme, host: cleanLanIp, port: port);
      return (
        url: '$hostUri/#/join?code=$cleanCode',
        usesLocalhostFallback: false,
        isValid: true,
      );
    }

    final fallbackHost = hasPageHost ? pageUri.host : 'localhost';
    final fallbackUri = Uri(scheme: scheme, host: fallbackHost, port: port);
    return (
      url: '$fallbackUri/#/join?code=$cleanCode',
      usesLocalhostFallback: true,
      isValid: true,
    );
  }
}
