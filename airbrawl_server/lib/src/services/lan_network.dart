import 'dart:io';

/// Pure helper for detecting the laptop's active LAN IPv4 address and
/// rewriting localhost API URLs when requests arrive over a private LAN IP.
///
/// Zero hardcoded IP addresses or ports.
class LanNetwork {
  LanNetwork._();

  static final List<String> _virtualAdapterTokens = <String>[
    'vethernet',
    'wsl',
    'hyper-v',
    'docker',
    'vmware',
    'virtualbox',
    'vbox',
    'loopback',
    'vpn',
    'bluetooth',
    'local area connection*',
    'tun',
    'tap',
    'tailscale',
    'zerotier',
  ];

  static final List<String> _preferredAdapterTokens = <String>[
    'wi-fi',
    'wifi',
    'wlan',
    'wireless',
    'ethernet',
    'en0',
    'en1',
  ];

  /// Detects the active LAN IPv4 address on this machine, or `null` when
  /// offline / no usable interface is available.
  static Future<String?> detectActiveIpv4() async {
    try {
      final interfaces = await NetworkInterface.list(
        type: InternetAddressType.IPv4,
        includeLoopback: false,
      );
      final candidates = <({String name, String address})>[];
      for (final iface in interfaces) {
        for (final addr in iface.addresses) {
          candidates.add((name: iface.name, address: addr.address));
        }
      }
      return selectBestLanCandidate(candidates);
    } catch (_) {
      return null;
    }
  }

  /// Pure scoring function (exported for unit tests).
  ///
  /// Rejects loopback (`127.*`) and link-local APIPA (`169.254.*`), strongly
  /// prefers real Wi-Fi / Ethernet adapters over virtual switches (WSL, Hyper-V,
  /// Docker, VPNs), and prefers `192.168.*` > `10.*` > `172.16-31.*`.
  static String? selectBestLanCandidate(
    Iterable<({String name, String address})> candidates,
  ) {
    String? bestAddress;
    int bestScore = -100000;

    for (final c in candidates) {
      final ip = c.address.trim();
      if (!_isUsableIpv4(ip)) continue;

      final score = _scoreCandidate(name: c.name, address: ip);
      if (score > bestScore) {
        bestScore = score;
        bestAddress = ip;
      }
    }
    return bestAddress;
  }

  static bool _isUsableIpv4(String ip) {
    final parts = _parseIpv4(ip);
    if (parts == null) return false;
    // Ignore loopback (127.0.0.0/8), unspecified (0.0.0.0), and link-local APIPA (169.254.0.0/16).
    if (parts[0] == 127 || parts[0] == 0) return false;
    if (parts[0] == 169 && parts[1] == 254) return false;
    return true;
  }

  static int _scoreCandidate({required String name, required String address}) {
    final lowerName = name.toLowerCase();
    int score = 0;

    final isVirtual = _virtualAdapterTokens.any(lowerName.contains);
    if (isVirtual) {
      score -= 100;
    }
    if (_preferredAdapterTokens.any(lowerName.contains)) {
      score += 40;
    }
    if (lowerName.contains('wi-fi') ||
        lowerName.contains('wifi') ||
        lowerName.contains('wlan')) {
      score += 10;
    }

    final parts = _parseIpv4(address)!;
    if (parts[0] == 192 && parts[1] == 168) {
      score += 30;
    } else if (parts[0] == 10) {
      score += 20;
    } else if (parts[0] == 172 && parts[1] >= 16 && parts[1] <= 31) {
      score += 10;
    }

    return score;
  }

  /// Returns `true` for RFC 1918 private LAN IPv4 addresses.
  static bool isPrivateLanIpv4(String host) {
    final parts = _parseIpv4(host.trim());
    if (parts == null) return false;
    if (parts[0] == 10) return true;
    if (parts[0] == 192 && parts[1] == 168) return true;
    if (parts[0] == 172 && parts[1] >= 16 && parts[1] <= 31) return true;
    return false;
  }

  /// Returns `true` for localhost / loopback / unspecified hostnames.
  static bool isLocalhost(String host) {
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

  /// Derives `https://<project>.api.serverpod.space/` from a Serverpod Cloud
  /// host such as `airbrawl.serverpod.space`. Returns `null` for other hosts.
  static String? deriveServerpodCloudApiUrl(String? rawHost) {
    final host = extractHostHeaderName(rawHost)?.toLowerCase();
    if (host == null || host.isEmpty) return null;
    const suffix = '.serverpod.space';
    if (!host.endsWith(suffix)) return null;
    if (host.endsWith('.api$suffix')) {
      return 'https://$host/';
    }
    final prefix = host.substring(0, host.length - suffix.length);
    if (prefix.isEmpty || prefix.contains('.')) return null;
    return 'https://$prefix.api$suffix/';
  }

  /// Derives `https://<project>.serverpod.space` from a Serverpod Cloud API
  /// host such as `airbrawl.api.serverpod.space`. Returns `null` otherwise.
  static String? deriveServerpodCloudWebOrigin(String? rawApiHost) {
    final host = extractHostHeaderName(rawApiHost)?.toLowerCase();
    if (host == null || host.isEmpty) return null;
    const apiSuffix = '.api.serverpod.space';
    if (!host.endsWith(apiSuffix)) return null;
    final prefix = host.substring(0, host.length - apiSuffix.length);
    if (prefix.isEmpty || prefix.contains('.')) return null;
    return 'https://$prefix.serverpod.space';
  }

  /// Resolves the public web origin for non-development `player.lanInfo()`.
  ///
  /// Prefers the configured Serverpod `webServer` origin when it is a valid
  /// public non-localhost/non-placeholder host. Otherwise derives the Serverpod
  /// Cloud web origin from `apiHost` when hosted on `*.api.serverpod.space`.
  /// Returns `null` in development mode or when no valid public origin exists.
  static String? resolveWebOriginForRequest({
    required String? configuredWebOrigin,
    required String? apiHost,
    required bool isDevelopmentMode,
  }) {
    if (isDevelopmentMode) return null;
    final clean = configuredWebOrigin?.trim();
    if (clean != null && clean.isNotEmpty) {
      final parsed = Uri.tryParse(clean);
      if (parsed != null &&
          (parsed.scheme == 'https' || parsed.scheme == 'http') &&
          parsed.host.isNotEmpty &&
          !isLocalhost(parsed.host) &&
          !isPlaceholderHost(parsed.host) &&
          !isPrivateLanIpv4(parsed.host)) {
        return parsed.origin;
      }
    }
    return deriveServerpodCloudWebOrigin(apiHost);
  }

  /// Extracts the hostname portion of an HTTP `Host` header (stripping port).
  static String? extractHostHeaderName(String? rawHostHeader) {
    if (rawHostHeader == null) return null;
    final trimmed = rawHostHeader.trim();
    if (trimmed.isEmpty) return null;
    if (trimmed.startsWith('[')) {
      final end = trimmed.indexOf(']');
      return end > 1 ? trimmed.substring(1, end) : trimmed;
    }
    final colon = trimmed.lastIndexOf(':');
    if (colon > 0 && trimmed.indexOf(':') == colon) {
      return trimmed.substring(0, colon);
    }
    return trimmed;
  }

  /// Resolves the API URL served by `AppConfigRoute`:
  ///
  /// - In development mode (`isDevelopmentMode == true`), if a browser loaded
  ///   the app from a private LAN IPv4 host (e.g. `192.168.1.42:8082`) while
  ///   `configuredApiUrl` points to `localhost`, rewrite only the API host to
  ///   match `requestHost` (keeping scheme and port from config). Localhost
  ///   laptop browsing stays untouched.
  /// - In non-development mode (`isDevelopmentMode == false`), never rewrite to
  ///   a private LAN IP. Keeps valid non-localhost/non-placeholder production
  ///   URLs untouched, and prevents `localhost` or `examplepod.com` leaks by
  ///   deriving `https://<project>.api.serverpod.space/` from `requestHost`
  ///   when hosted on Serverpod Cloud.
  static String resolveApiUrlForRequest({
    required String configuredApiUrl,
    required String? requestHost,
    required bool isDevelopmentMode,
  }) {
    if (!isDevelopmentMode) {
      final parsed = Uri.tryParse(configuredApiUrl.trim());
      final isValidProdUrl =
          parsed != null &&
          parsed.hasScheme &&
          parsed.host.isNotEmpty &&
          !isLocalhost(parsed.host) &&
          !isPlaceholderHost(parsed.host) &&
          !isPrivateLanIpv4(parsed.host);
      if (isValidProdUrl) {
        return configuredApiUrl;
      }
      final derived = deriveServerpodCloudApiUrl(requestHost);
      if (derived != null) {
        return derived;
      }
      return '';
    }

    if (requestHost == null || requestHost.isEmpty) {
      return configuredApiUrl;
    }
    final cleanHost = extractHostHeaderName(requestHost);
    if (cleanHost == null || !isPrivateLanIpv4(cleanHost)) {
      return configuredApiUrl;
    }
    final parsed = Uri.tryParse(configuredApiUrl);
    if (parsed == null || !isLocalhost(parsed.host)) {
      return configuredApiUrl;
    }
    return parsed.replace(host: cleanHost).toString();
  }

  static List<int>? _parseIpv4(String ip) {
    final segments = ip.split('.');
    if (segments.length != 4) return null;
    final out = <int>[];
    for (final s in segments) {
      final value = int.tryParse(s);
      if (value == null || value < 0 || value > 255) return null;
      out.add(value);
    }
    return out;
  }
}
