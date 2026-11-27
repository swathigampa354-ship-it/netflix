import 'dart:async';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

/// Runtime credential store: TMDB API key + backend base URL.
/// Persisted in platform secure storage (Android Keystore / iOS Keychain).
class ConfigService {
  static const FlutterSecureStorage _storage = FlutterSecureStorage();
  static const String _kTmdbKey = 'tmdb_api_key';
  static const String _kBackendUrl = 'backend_base_url';

  /// Backend deployed for this app; overridable from the setup screen.
  static const String defaultBackendUrl =
      'https://netflix-backend-black.vercel.app/api';

  static String tmdbKey = '';
  static String backendUrl = defaultBackendUrl;

  static bool get isConfigured => tmdbKey.trim().isNotEmpty;

  static Future<void> load() async {
    try {
      final storedKey = await _storage.read(key: _kTmdbKey);
      final storedUrl = await _storage.read(key: _kBackendUrl);
      tmdbKey = storedKey ?? '';
      backendUrl = _normalize(storedUrl ?? '');
    } catch (_) {
      tmdbKey = '';
      backendUrl = defaultBackendUrl;
    }
    if (backendUrl.isEmpty) backendUrl = defaultBackendUrl;
  }

  static Future<void> save({
    required String key,
    required String backend,
  }) async {
    tmdbKey = key.trim();
    backendUrl = _normalize(backend);
    if (backendUrl.isEmpty) backendUrl = defaultBackendUrl;
    await _storage.write(key: _kTmdbKey, value: tmdbKey);
    await _storage.write(key: _kBackendUrl, value: backendUrl);
  }

  static String _normalize(String url) {
    var u = url.trim();
    while (u.endsWith('/')) {
      u = u.substring(0, u.length - 1);
    }
    return u;
  }

  /// TMDB v3 keys are 32 hex chars; v4 read-access tokens are JWTs.
  static bool looksLikeV3Key(String key) =>
      RegExp(r'^[a-fA-F0-9]{32}$').hasMatch(key.trim());

  /// Returns `null` when the key is valid, otherwise an error message.
  /// [client] is injectable for tests.
  static Future<String?> validateTmdbKey(String key, {http.Client? client}) async {
    key = key.trim();
    if (key.isEmpty) return 'Enter your TMDB API key.';
    final ownClient = client == null;
    client ??= http.Client();
    try {
      final uri = Uri.parse('https://api.themoviedb.org/3/configuration');
      final order =
          looksLikeV3Key(key) ? const [true, false] : const [false, true];
      var sawResponse = false;
      var sawNetworkError = false;
      for (final asV3 in order) {
        http.Response r;
        try {
          r = asV3
              ? await client
                  .get(uri.replace(queryParameters: {'api_key': key}))
                  .timeout(const Duration(seconds: 20))
              : await client
                  .get(uri, headers: {'Authorization': 'Bearer $key'})
                  .timeout(const Duration(seconds: 20));
        } on TimeoutException {
          return 'TMDB took too long to respond. Try again.';
        } catch (_) {
          sawNetworkError = true;
          continue;
        }
        sawResponse = true;
        if (r.statusCode == 200) return null;
        if (r.statusCode == 401 || r.statusCode == 403) continue;
        if (r.statusCode >= 500) {
          return 'TMDB is unavailable right now (HTTP ${r.statusCode}). Try again later.';
        }
      }
      if (!sawResponse && sawNetworkError) {
        return 'Could not reach TMDB. Check your internet connection.';
      }
      return 'Invalid TMDB API key. Get one free at themoviedb.org/settings/api.';
    } finally {
      if (ownClient) client.close();
    }
  }

  /// Returns `null` when backend + key work end-to-end (hits /validate).
  /// [client] is injectable for tests.
  static Future<String?> validateBackend(
      String backend, String key,
      {http.Client? client}) async {
    final base = _normalize(backend);
    if (base.isEmpty) return 'Enter the backend URL.';
    final Uri uri;
    try {
      uri = Uri.parse('$base/validate');
      if (!uri.isScheme('http') && !uri.isScheme('https')) {
        return 'Backend URL must start with http:// or https://';
      }
    } catch (_) {
      return 'Backend URL is not a valid URL.';
    }
    final ownClient = client == null;
    client ??= http.Client();
    try {
      http.Response r;
      try {
        r = await client
            .get(uri, headers: {'X-TMDB-Key': key.trim()})
            .timeout(const Duration(seconds: 25));
      } on TimeoutException {
        return 'Backend took too long to respond. Try again.';
      } catch (_) {
        return 'Could not reach the backend at $base';
      }
      if (r.statusCode == 200) return null;
      if (r.statusCode == 401) {
        if (r.body.contains('missing_api_key')) {
          return 'The backend did not receive your API key.';
        }
        return 'The backend rejected your TMDB key.';
      }
      if (r.statusCode == 404) {
        return 'No backend at this URL (404). The path should end with /api.';
      }
      return 'Backend error (HTTP ${r.statusCode}). Try again later.';
    } finally {
      if (ownClient) client.close();
    }
  }
}
