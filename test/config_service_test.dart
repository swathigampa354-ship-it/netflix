import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:netflix/services/config_service.dart';

void main() {
  const v3Key = 'cad7722e1ca44bd5f1ea46b59c8d54c8';

  group('looksLikeV3Key', () {
    test('accepts a 32-char hex key', () {
      expect(ConfigService.looksLikeV3Key(v3Key), isTrue);
    });
    test('rejects a v4 JWT-style token', () {
      expect(
        ConfigService.looksLikeV3Key('eyJhbGciOiJIUzI1NiJ9.payload.sig'),
        isFalse,
      );
    });
    test('rejects empty and short strings', () {
      expect(ConfigService.looksLikeV3Key(''), isFalse);
      expect(ConfigService.looksLikeV3Key('abc123'), isFalse);
    });
  });

  group('validateTmdbKey', () {
    test('empty key is rejected without network', () async {
      final err = await ConfigService.validateTmdbKey('   ');
      expect(err, isNotNull);
      expect(err, contains('Enter your TMDB API key'));
    });

    test('v3 key validated via api_key query param', () async {
      String? seenKey;
      final client = MockClient((request) async {
        seenKey = request.url.queryParameters['api_key'];
        return http.Response('{}', 200);
      });
      final err = await ConfigService.validateTmdbKey(v3Key, client: client);
      expect(err, isNull);
      expect(seenKey, v3Key);
    });

    test('token validated via Authorization Bearer header', () async {
      String? auth;
      final client = MockClient((request) async {
        auth = request.headers['Authorization'];
        return http.Response('{}', 200);
      });
      const token = 'my-read-access-token';
      final err = await ConfigService.validateTmdbKey(token, client: client);
      expect(err, isNull);
      expect(auth, 'Bearer $token');
    });

    test('401 on both key styles reports invalid key', () async {
      final client = MockClient((request) async => http.Response('', 401));
      final err = await ConfigService.validateTmdbKey(v3Key, client: client);
      expect(err, contains('Invalid TMDB API key'));
    });

    test('network failure reports connectivity problem', () async {
      final client = MockClient(
        (request) async => throw http.ClientException('connection refused'),
      );
      final err = await ConfigService.validateTmdbKey(v3Key, client: client);
      expect(err, contains('Could not reach TMDB'));
    });

    test('TMDB 5xx reports availability problem', () async {
      final client = MockClient((request) async => http.Response('', 503));
      final err = await ConfigService.validateTmdbKey(v3Key, client: client);
      expect(err, contains('unavailable'));
    });
  });

  group('validateBackend', () {
    test('200 from /validate passes', () async {
      final client =
          MockClient((request) async => http.Response('{"ok":true}', 200));
      final err = await ConfigService.validateBackend(
        'https://example.vercel.app/api',
        v3Key,
        client: client,
      );
      expect(err, isNull);
    });

    test('sends the TMDB key in X-TMDB-Key header', () async {
      String? sentKey;
      final client = MockClient((request) async {
        sentKey = request.headers['X-TMDB-Key'];
        return http.Response('{"ok":true}', 200);
      });
      await ConfigService.validateBackend(
        'https://example.vercel.app/api',
        v3Key,
        client: client,
      );
      expect(sentKey, v3Key);
    });

    test('401 invalid_tmdb_key is reported as rejected key', () async {
      final client = MockClient(
        (request) async => http.Response('{"error":"invalid_tmdb_key"}', 401),
      );
      final err = await ConfigService.validateBackend(
        'https://example.vercel.app/api',
        v3Key,
        client: client,
      );
      expect(err, contains('rejected your TMDB key'));
    });

    test('401 missing_api_key is reported as missing key', () async {
      final client = MockClient(
        (request) async => http.Response('{"error":"missing_api_key"}', 401),
      );
      final err = await ConfigService.validateBackend(
        'https://example.vercel.app/api',
        v3Key,
        client: client,
      );
      expect(err, contains('did not receive'));
    });

    test('404 is reported as missing backend', () async {
      final client = MockClient((request) async => http.Response('nope', 404));
      final err = await ConfigService.validateBackend(
        'https://example.vercel.app/api',
        v3Key,
        client: client,
      );
      expect(err, contains('No backend'));
    });

    test('unreachable backend reports connectivity problem', () async {
      final client = MockClient(
        (request) async => throw http.ClientException('refused'),
      );
      final err = await ConfigService.validateBackend(
        'https://example.vercel.app/api',
        v3Key,
        client: client,
      );
      expect(err, contains('Could not reach the backend'));
    });

    test('non-http scheme is rejected locally', () async {
      final err = await ConfigService.validateBackend('ftp://foo', v3Key);
      expect(err, contains('http'));
    });

    test('empty URL is rejected locally', () async {
      final err = await ConfigService.validateBackend('  ', v3Key);
      expect(err, contains('Enter the backend URL'));
    });
  });

  group('load()', () {
    test('falls back to defaults when secure storage is unavailable', () async {
      await ConfigService.load();
      expect(ConfigService.tmdbKey, '');
      expect(ConfigService.backendUrl, ConfigService.defaultBackendUrl);
      expect(ConfigService.isConfigured, isFalse);
    });
  });
}
