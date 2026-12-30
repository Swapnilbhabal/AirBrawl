import 'package:airbrawl_server/src/services/lan_network.dart';
import 'package:test/test.dart';

void main() {
  group('LanNetwork', () {
    test(
      'prefers physical Wi-Fi 192.168.x.x over virtual WSL / APIPA / loopback',
      () {
        final picked = LanNetwork.selectBestLanCandidate([
          (name: 'Loopback Pseudo-Interface 1', address: '127.0.0.1'),
          (name: 'vEthernet (WSL (Hyper-V firewall))', address: '172.29.224.1'),
          (name: 'Ethernet', address: '169.254.100.213'),
          (name: 'McAfee VPN', address: '169.254.113.196'),
          (name: 'Bluetooth Network Connection', address: '169.254.37.47'),
          (name: 'Wi-Fi', address: '192.168.29.245'),
        ]);

        expect(picked, '192.168.29.245');
      },
    );

    test('returns null when only loopback or APIPA addresses exist', () {
      final picked = LanNetwork.selectBestLanCandidate([
        (name: 'Loopback', address: '127.0.0.1'),
        (name: 'Ethernet', address: '169.254.10.20'),
      ]);

      expect(picked, isNull);
    });

    test('classifies private LAN IPv4 and localhost accurately', () {
      expect(LanNetwork.isPrivateLanIpv4('192.168.1.42'), isTrue);
      expect(LanNetwork.isPrivateLanIpv4('10.0.0.8'), isTrue);
      expect(LanNetwork.isPrivateLanIpv4('172.16.0.5'), isTrue);
      expect(LanNetwork.isPrivateLanIpv4('172.32.0.5'), isFalse);
      expect(LanNetwork.isPrivateLanIpv4('8.8.8.8'), isFalse);
      expect(LanNetwork.isPrivateLanIpv4('localhost'), isFalse);

      expect(LanNetwork.isLocalhost('localhost'), isTrue);
      expect(LanNetwork.isLocalhost('127.0.0.1'), isTrue);
      expect(LanNetwork.isLocalhost('0.0.0.0'), isTrue);
      expect(LanNetwork.isLocalhost('192.168.1.42'), isFalse);
    });

    test(
      'rewrites localhost apiUrl only for LAN requests in development mode',
      () {
        expect(
          LanNetwork.resolveApiUrlForRequest(
            configuredApiUrl: 'http://localhost:8080',
            requestHost: '192.168.29.245:8082',
            isDevelopmentMode: true,
          ),
          'http://192.168.29.245:8080',
        );
        // Preserves localhost on laptop-only access
        expect(
          LanNetwork.resolveApiUrlForRequest(
            configuredApiUrl: 'http://localhost:8080',
            requestHost: 'localhost:8082',
            isDevelopmentMode: true,
          ),
          'http://localhost:8080',
        );
        // Never rewrites in production/cloud
        expect(
          LanNetwork.resolveApiUrlForRequest(
            configuredApiUrl: 'https://airbrawl.api.serverpod.space',
            requestHost: '192.168.29.245:8082',
            isDevelopmentMode: false,
          ),
          'https://airbrawl.api.serverpod.space',
        );
      },
    );

    test(
      'prevents localhost or examplepod placeholder from leaking in production',
      () {
        expect(
          LanNetwork.resolveApiUrlForRequest(
            configuredApiUrl: 'http://localhost:8080/',
            requestHost: 'airbrawl.serverpod.space',
            isDevelopmentMode: false,
          ),
          'https://airbrawl.api.serverpod.space/',
        );
        expect(
          LanNetwork.resolveApiUrlForRequest(
            configuredApiUrl: 'http://127.0.0.1:8080/',
            requestHost: 'airbrawl.serverpod.space',
            isDevelopmentMode: false,
          ),
          'https://airbrawl.api.serverpod.space/',
        );
        expect(
          LanNetwork.resolveApiUrlForRequest(
            configuredApiUrl: 'https://api.examplepod.com/',
            requestHost: 'airbrawl.serverpod.space',
            isDevelopmentMode: false,
          ),
          'https://airbrawl.api.serverpod.space/',
        );
        expect(
          LanNetwork.resolveApiUrlForRequest(
            configuredApiUrl: 'https://airbrawl.api.serverpod.space/',
            requestHost: 'airbrawl.serverpod.space',
            isDevelopmentMode: false,
          ),
          'https://airbrawl.api.serverpod.space/',
        );
        // Custom non-serverpod.space domains never silently return localhost or placeholder
        expect(
          LanNetwork.resolveApiUrlForRequest(
            configuredApiUrl: 'http://localhost:8080/',
            requestHost: 'play.customarena.gg',
            isDevelopmentMode: false,
          ),
          isEmpty,
        );
        expect(
          LanNetwork.resolveApiUrlForRequest(
            configuredApiUrl: 'https://api.examplepod.com/',
            requestHost: 'play.customarena.gg',
            isDevelopmentMode: false,
          ),
          isEmpty,
        );
        expect(
          LanNetwork.resolveApiUrlForRequest(
            configuredApiUrl: 'https://api.customarena.gg/',
            requestHost: 'play.customarena.gg',
            isDevelopmentMode: false,
          ),
          'https://api.customarena.gg/',
        );
      },
    );

    test(
      'resolveWebOriginForRequest prefers valid webServer origin and derives Serverpod Cloud origin safely',
      () {
        expect(
          LanNetwork.resolveWebOriginForRequest(
            configuredWebOrigin: 'https://airbrawl.serverpod.space/',
            apiHost: 'airbrawl.api.serverpod.space',
            isDevelopmentMode: false,
          ),
          'https://airbrawl.serverpod.space',
        );
        expect(
          LanNetwork.resolveWebOriginForRequest(
            configuredWebOrigin: 'https://app.examplepod.com',
            apiHost: 'airbrawl.api.serverpod.space',
            isDevelopmentMode: false,
          ),
          'https://airbrawl.serverpod.space',
        );
        expect(
          LanNetwork.resolveWebOriginForRequest(
            configuredWebOrigin: 'http://localhost:8082',
            apiHost: 'api.customarena.gg',
            isDevelopmentMode: false,
          ),
          isNull,
        );
        expect(
          LanNetwork.resolveWebOriginForRequest(
            configuredWebOrigin: 'http://192.168.1.42:8082',
            apiHost: 'api.customarena.gg',
            isDevelopmentMode: false,
          ),
          isNull,
        );
        expect(
          LanNetwork.resolveWebOriginForRequest(
            configuredWebOrigin: 'https://airbrawl.serverpod.space',
            apiHost: 'airbrawl.api.serverpod.space',
            isDevelopmentMode: true,
          ),
          isNull,
        );
      },
    );
  });
}
