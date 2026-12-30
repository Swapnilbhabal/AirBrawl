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
      'prevents localhost, empty, or placeholder apiUrl from leaking into production',
      () {
        final prodPage = Uri.parse('https://airbrawl.serverpod.space/#/arena');
        expect(
          LanUrlHelper.resolveEffectiveApiUrl(
            configuredApiUrl: 'http://localhost:8080/',
            pageUri: prodPage,
            isWeb: true,
          ),
          'https://airbrawl.api.serverpod.space/',
        );
        expect(
          LanUrlHelper.resolveEffectiveApiUrl(
            configuredApiUrl: 'http://127.0.0.1:8080/',
            pageUri: prodPage,
            isWeb: true,
          ),
          'https://airbrawl.api.serverpod.space/',
        );
        expect(
          LanUrlHelper.resolveEffectiveApiUrl(
            configuredApiUrl: 'https://api.examplepod.com/',
            pageUri: prodPage,
            isWeb: true,
          ),
          'https://airbrawl.api.serverpod.space/',
        );
        expect(
          LanUrlHelper.resolveEffectiveApiUrl(
            configuredApiUrl: '',
            pageUri: prodPage,
            isWeb: true,
          ),
          'https://airbrawl.api.serverpod.space/',
        );

        final customProdPage = Uri.parse('https://play.customarena.gg/#/arena');
        expect(
          () => LanUrlHelper.resolveEffectiveApiUrl(
            configuredApiUrl: 'http://localhost:8080/',
            pageUri: customProdPage,
            isWeb: true,
          ),
          throwsStateError,
        );
        expect(
          () => LanUrlHelper.resolveEffectiveApiUrl(
            configuredApiUrl: 'https://api.examplepod.com/',
            pageUri: customProdPage,
            isWeb: true,
          ),
          throwsStateError,
        );
        expect(
          LanUrlHelper.resolveEffectiveApiUrl(
            configuredApiUrl: 'https://api.customarena.gg/',
            pageUri: customProdPage,
            isWeb: true,
          ),
          'https://api.customarena.gg/',
        );
      },
    );

    test('validates 4-character alphanumeric room codes strictly', () {
      expect(LanUrlHelper.isValidRoomCode('ABCD'), isTrue);
      expect(LanUrlHelper.isValidRoomCode('x7k2'), isTrue);
      expect(LanUrlHelper.isValidRoomCode('----'), isFalse);
      expect(LanUrlHelper.isValidRoomCode(''), isFalse);
      expect(LanUrlHelper.isValidRoomCode('   '), isFalse);
      expect(LanUrlHelper.isValidRoomCode('AB'), isFalse);
      expect(LanUrlHelper.isValidRoomCode('ABCDE'), isFalse);
      expect(LanUrlHelper.isValidRoomCode(null), isFalse);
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
        expect(result.isValid, isTrue);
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
        expect(lan.isValid, isTrue);

        final cloud = LanUrlHelper.buildArenaJoinUrl(
          pageUri: Uri.parse('https://airbrawl.serverpod.space/#/arena'),
          roomCode: 'WXYZ',
          detectedLanIp: '192.168.1.50', // must be ignored in production
          isDevelopment: false,
        );
        expect(cloud.url, 'https://airbrawl.serverpod.space/#/join?code=WXYZ');
        expect(cloud.url.contains('localhost'), isFalse);
        expect(cloud.url.contains('127.0.0.1'), isFalse);
        expect(cloud.usesLocalhostFallback, isFalse);
        expect(cloud.isValid, isTrue);
      },
    );

    test(
      'buildArenaJoinUrl rejects missing or placeholder room code so QR never shows ----',
      () {
        for (final bad in <String?>[null, '', '   ', '----', 'AB']) {
          final result = LanUrlHelper.buildArenaJoinUrl(
            pageUri: Uri.parse('https://airbrawl.serverpod.space/#/arena'),
            roomCode: bad,
            isDevelopment: false,
          );
          expect(result.isValid, isFalse);
          expect(result.url, isEmpty);
        }
      },
    );

    test(
      'buildArenaJoinUrl refuses localhost link when isDevelopment is false',
      () {
        final prodNoOrigin = LanUrlHelper.buildArenaJoinUrl(
          pageUri: Uri.parse('http://localhost:8082/#/arena'),
          roomCode: 'QWER',
          isDevelopment: false,
        );
        expect(prodNoOrigin.isValid, isFalse);
        expect(prodNoOrigin.url, isEmpty);
        expect(prodNoOrigin.usesLocalhostFallback, isTrue);

        final prodWithFallback = LanUrlHelper.buildArenaJoinUrl(
          pageUri: Uri.parse('http://localhost:8082/#/arena'),
          roomCode: 'QWER',
          isDevelopment: false,
          fallbackWebOrigin: 'https://airbrawl.serverpod.space/',
        );
        expect(prodWithFallback.isValid, isTrue);
        expect(
          prodWithFallback.url,
          'https://airbrawl.serverpod.space/#/join?code=QWER',
        );
        expect(prodWithFallback.usesLocalhostFallback, isFalse);
      },
    );

    test(
      'buildArenaJoinUrl flags usesLocalhostFallback when LAN IP is unavailable in dev',
      () {
        final result = LanUrlHelper.buildArenaJoinUrl(
          pageUri: Uri.parse('http://localhost:8082/#/arena'),
          roomCode: 'QWER',
          detectedLanIp: null,
          isDevelopment: true,
        );
        expect(result.url, 'http://localhost:8082/#/join?code=QWER');
        expect(result.usesLocalhostFallback, isTrue);
        expect(result.isValid, isTrue);
      },
    );

    test('ServerLanInfo.tryParseJson parses server response safely', () {
      final parsed = ServerLanInfo.tryParseJson(
        '{"lanIp":"192.168.29.245","apiScheme":"http","apiPort":8080,"webScheme":"http","webPort":8082,"webOrigin":"https://airbrawl.serverpod.space","apiUrl":"http://192.168.29.245:8080","isDevelopment":true}',
      );
      expect(parsed, isNotNull);
      expect(parsed!.lanIp, '192.168.29.245');
      expect(parsed.apiPort, 8080);
      expect(parsed.webPort, 8082);
      expect(parsed.webOrigin, 'https://airbrawl.serverpod.space');
      expect(parsed.isDevelopment, isTrue);
      expect(ServerLanInfo.tryParseJson('not-json'), isNull);
    });

    test(
      'Android APK host with file:/// pageUri uses valid production webOrigin and never emits file:// or localhost',
      () {
        final apkUri = Uri.parse(
          'file:///data/user/0/space.serverpod.airbrawl/',
        );
        final valid = LanUrlHelper.buildArenaJoinUrl(
          pageUri: apkUri,
          roomCode: 'APK9',
          isDevelopment: false,
          fallbackWebOrigin: 'https://airbrawl.serverpod.space',
        );
        expect(valid.isValid, isTrue);
        expect(valid.usesLocalhostFallback, isFalse);
        expect(valid.url, 'https://airbrawl.serverpod.space/#/join?code=APK9');
        expect(valid.url.contains('localhost'), isFalse);
        expect(valid.url.contains('127.0.0.1'), isFalse);
        expect(valid.url.contains('file:'), isFalse);

        final derived = LanUrlHelper.deriveServerpodCloudWebOrigin(
          'https://airbrawl.api.serverpod.space/',
        );
        expect(derived, 'https://airbrawl.serverpod.space');
        expect(
          LanUrlHelper.deriveServerpodCloudWebOrigin('https://api.custom.gg/'),
          isNull,
        );

        for (final badOrigin in <String?>[
          null,
          '',
          'http://localhost:8082',
          'http://127.0.0.1:8082',
          'http://192.168.1.20:8082',
          'https://app.examplepod.com',
          'file:///',
        ]) {
          final invalid = LanUrlHelper.buildArenaJoinUrl(
            pageUri: apkUri,
            roomCode: 'APK9',
            isDevelopment: false,
            fallbackWebOrigin: badOrigin,
          );
          expect(invalid.isValid, isFalse);
          expect(invalid.url, isEmpty);
        }
      },
    );
  });
}
