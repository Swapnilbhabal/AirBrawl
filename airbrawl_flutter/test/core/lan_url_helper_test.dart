import 'package:airbrawl/core/api/lan_url_helper.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('LanUrlHelper', () {
    test('rewrites localhost apiUrl when web page is opened via LAN IPv4', () {
      expect(
        LanUrlHelper.resolveEffectiveApiUrl(
          configuredApiUrl: 'http://localhost:8080',
          pageUri: Uri.parse('http://192.168.29.245:54321/#/join?code=ABCD'),
          isWeb: true,
        ),
        'http://192.168.29.245:8080',
      );
    });

    test('preserves localhost apiUrl on laptop-only localhost browsing', () {
      expect(
        LanUrlHelper.resolveEffectiveApiUrl(
          configuredApiUrl: 'http://localhost:8080',
          pageUri: Uri.parse('http://localhost:54321/#/arena'),
          isWeb: true,
        ),
        'http://localhost:8080',
      );
    });

    test('preserves Cloud apiUrl untouched', () {
      expect(
        LanUrlHelper.resolveEffectiveApiUrl(
          configuredApiUrl: 'https://airbrawl.api.serverpod.space/',
          pageUri: Uri.parse('https://airbrawl.serverpod.space/#/arena'),
          isWeb: true,
        ),
        'https://airbrawl.api.serverpod.space/',
      );
    });

    test(
      'buildArenaJoinUrl swaps localhost host for detected LAN IP and keeps active web port',
      () {
        final result = LanUrlHelper.buildArenaJoinUrl(
          pageUri: Uri.parse('http://localhost:54321/#/arena'),
          roomCode: 'abcd',
          detectedLanIp: '192.168.29.245',
        );
        expect(result.url, 'http://192.168.29.245:54321/#/join?code=ABCD');
        expect(result.usesLocalhostFallback, isFalse);
      },
    );

    test(
      'buildArenaJoinUrl preserves origin when already on LAN IP or Cloud',
      () {
        final lan = LanUrlHelper.buildArenaJoinUrl(
          pageUri: Uri.parse('http://10.0.0.15:8082/#/arena'),
          roomCode: 'WXYZ',
        );
        expect(lan.url, 'http://10.0.0.15:8082/#/join?code=WXYZ');
        expect(lan.usesLocalhostFallback, isFalse);

        final cloud = LanUrlHelper.buildArenaJoinUrl(
          pageUri: Uri.parse('https://airbrawl.serverpod.space/#/arena'),
          roomCode: 'WXYZ',
        );
        expect(cloud.url, 'https://airbrawl.serverpod.space/#/join?code=WXYZ');
        expect(cloud.usesLocalhostFallback, isFalse);
      },
    );

    test(
      'buildArenaJoinUrl flags usesLocalhostFallback when LAN IP is unavailable',
      () {
        final result = LanUrlHelper.buildArenaJoinUrl(
          pageUri: Uri.parse('http://localhost:8082/#/arena'),
          roomCode: 'QWER',
          detectedLanIp: null,
        );
        expect(result.url, 'http://localhost:8082/#/join?code=QWER');
        expect(result.usesLocalhostFallback, isTrue);
      },
    );

    test('ServerLanInfo.tryParseJson parses server response safely', () {
      final parsed = ServerLanInfo.tryParseJson(
        '{"lanIp":"192.168.29.245","apiScheme":"http","apiPort":8080,"webScheme":"http","webPort":8082,"apiUrl":"http://192.168.29.245:8080","isDevelopment":true}',
      );
      expect(parsed, isNotNull);
      expect(parsed!.lanIp, '192.168.29.245');
      expect(parsed.apiPort, 8080);
      expect(parsed.webPort, 8082);
      expect(parsed.isDevelopment, isTrue);
      expect(ServerLanInfo.tryParseJson('not-json'), isNull);
    });
  });
}
