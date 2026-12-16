import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:cryptography/cryptography.dart';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

import 'family_api.dart';
import 'family_records.dart';

enum FamilyIdentityProvider { google, apple }

/// Safe diagnostic for the debug account screen: never include exception
/// messages, URLs, credentials or platform error details.
String familyAccountDiagnostic(Object error) {
  if (error is FamilyApiException) {
    final code = RegExp(r'^[A-Z_]{1,64}$').hasMatch(error.code)
        ? error.code
        : 'HTTP_ERROR';
    return error.status >= 100 && error.status <= 599
        ? '$code HTTP ${error.status}'
        : code;
  }
  if (error is TimeoutException) return 'NETWORK_TIMEOUT';
  if (error is http.ClientException) {
    final message = error.message.toLowerCase();
    if (message.contains('failed host lookup') ||
        message.contains('name or service not known') ||
        message.contains('no address associated') ||
        message.contains('temporary failure in name resolution')) {
      return 'NETWORK_DNS';
    }
    if (message.contains('certificate') || message.contains('handshake')) {
      return 'NETWORK_TLS';
    }
    if (message.contains('connection refused')) return 'NETWORK_REFUSED';
    if (message.contains('connection reset') ||
        message.contains('connection closed') ||
        message.contains('broken pipe')) {
      return 'NETWORK_CLOSED';
    }
    if (message.contains('unreachable') || message.contains('no route')) {
      return 'NETWORK_UNREACHABLE';
    }
    if (message.contains('permission denied') ||
        message.contains('operation not permitted')) {
      return 'NETWORK_PERMISSION';
    }
    if (message.contains('timed out')) return 'NETWORK_TIMEOUT';
    return 'NETWORK_ERROR';
  }
  if (error is PlatformException || error is MissingPluginException) {
    return 'PLATFORM_ERROR';
  }
  if (error is FormatException) return 'INVALID_RESPONSE';
  if (error is StateError) return 'ACCOUNT_STATE';
  return 'UNEXPECTED_ERROR';
}

/// Provider adapter must obtain a fresh, nonce-bound ID token from the actual
/// identity provider. No fake provider or manual-token UI is shipped.
typedef FamilyTokenProvider = Future<String?> Function(
  FamilyIdentityProvider provider,
  String nonce,
);

class FamilyAccountSession {
  FamilyAccountSession._(this.accountId, this.expiresAt, this._token);
  final String accountId;
  final DateTime expiresAt;
  final String _token;
  static bool validToken(Object? value) =>
      value is String && RegExp(r'^[A-Za-z0-9_-]{43}$').hasMatch(value);

  static FamilyAccountSession parse(FamilyJson data, String token) {
    final account = data['accountId'], expiry = data['expiresAt'];
    if (account is! String ||
        !RegExp(r'^[a-f0-9]{32}$').hasMatch(account) ||
        expiry is! int ||
        expiry <= 0 ||
        expiry > 8640000000000000 ||
        !validToken(token)) {
      throw const FormatException('Invalid Family session');
    }
    return FamilyAccountSession._(
      account,
      DateTime.fromMillisecondsSinceEpoch(expiry, isUtc: true),
      token,
    );
  }
}

/// Explicit origin, HTTPS only, bounded replies, no redirects and no logging.
class FamilyAuthClient {
  FamilyAuthClient(this.origin, {http.Client? client, this.testerKey})
    : _client = client ?? http.Client() {
    if (origin.scheme != 'https' ||
        origin.host.isEmpty ||
        origin.userInfo.isNotEmpty ||
        origin.hasQuery ||
        origin.hasFragment ||
        !['', '/'].contains(origin.path)) {
      throw ArgumentError('Invalid Family auth origin');
    }
    if (testerKey != null && !RegExp(r'^[a-f0-9]{64}$').hasMatch(testerKey!)) {
      throw ArgumentError('Invalid Family tester key');
    }
  }

  final Uri origin;
  final String? testerKey;
  final http.Client _client;

  Future<FamilyJson> _call(
    String action,
    FamilyJson payload, {
    String? token,
  }) async {
    if (token != null && !FamilyAccountSession.validToken(token)) {
      throw ArgumentError('Invalid Family session token');
    }
    final request = http.Request('POST', origin.resolve('/v1/auth/$action'))
      ..followRedirects = false
      // Avoid reusing a socket left idle while the browser was open.
      ..persistentConnection = false
      ..headers['Content-Type'] = 'application/json'
      ..body = jsonEncode(payload);
    if (testerKey != null) request.headers['X-BauBook-Tester'] = testerKey!;
    if (token != null) request.headers['Authorization'] = 'Bearer $token';
    late final http.StreamedResponse response;
    final bytes = <int>[];
    final timeout = action == 'google/finish'
        ? const Duration(seconds: 35)
        : const Duration(seconds: 20);
    try {
      response = await _client.send(request).timeout(timeout);
      await for (final chunk in response.stream.timeout(timeout)) {
        if (bytes.length + chunk.length > 20000) {
          throw const FamilyApiException('RESPONSE_TOO_LARGE', 502);
        }
        bytes.addAll(chunk);
      }
    } on http.ClientException catch (error) {
      throw FamilyApiException(
        '${action.replaceAll(RegExp(r'[^a-zA-Z]'), '_').toUpperCase()}_${familyAccountDiagnostic(error)}',
        0,
      );
    } on TimeoutException catch (error) {
      throw FamilyApiException(
        '${action.replaceAll(RegExp(r'[^a-zA-Z]'), '_').toUpperCase()}_${familyAccountDiagnostic(error)}',
        0,
      );
    }
    FamilyJson body;
    try {
      body = familyMap(jsonDecode(utf8.decode(bytes)));
    } catch (_) {
      throw FamilyApiException('HTTP_ERROR', response.statusCode);
    }
    if (response.statusCode != 200 || body['ok'] != true) {
      final code = body['error'];
      throw FamilyApiException(
        code is String && RegExp(r'^[A-Z_]{1,64}$').hasMatch(code)
            ? code
            : 'HTTP_ERROR',
        response.statusCode,
      );
    }
    if (action == 'logout' && body['data'] == null) return {};
    return familyMap(body['data']);
  }

  Future<FamilyAccountSession?> signIn(
    FamilyIdentityProvider provider,
    FamilyTokenProvider obtainToken,
  ) async {
    final challenge = await _call('challenge', {'provider': provider.name});
    final nonce = challenge['nonce'];
    if (!FamilyAccountSession.validToken(nonce)) {
      throw const FormatException('Invalid Family challenge');
    }
    final idToken = await obtainToken(provider, nonce as String);
    if (idToken == null) return null; // user cancelled
    if (idToken.isEmpty || idToken.length > 16000) {
      throw const FormatException('Invalid identity token');
    }
    final data = await _call('complete', {
      'provider': provider.name,
      'nonce': nonce,
      'idToken': idToken,
    });
    final token = data['session'];
    if (!FamilyAccountSession.validToken(token)) {
      throw const FormatException('Invalid Family session');
    }
    return FamilyAccountSession.parse(data, token as String);
  }

  /// External browser flow. The verifier never appears in the browser URL.
  Future<FamilyAccountSession?> signInGoogleBrowser(
    Future<bool> Function(Uri url) openBrowser, {
    bool Function()? cancelled,
    bool Function()? canPoll,
    Future<void> Function(Duration)? delay,
  }) async {
    final random = Random.secure();
    final verifier = base64Url
        .encode(List.generate(32, (_) => random.nextInt(256)))
        .replaceAll('=', '');
    final proof = base64Url
        .encode((await Sha256().hash(utf8.encode(verifier))).bytes)
        .replaceAll('=', '');
    final start = await _call('google/start', {'proof': proof});
    final state = start['state'];
    final url = Uri.tryParse(
      start['authorizationUrl'] is String ? start['authorizationUrl'] : '',
    );
    if (!FamilyAccountSession.validToken(state) ||
        url == null ||
        url.scheme != 'https' ||
        url.host != 'accounts.google.com' ||
        url.port != 443 ||
        url.userInfo.isNotEmpty ||
        url.hasFragment ||
        url.path != '/o/oauth2/v2/auth' ||
        url.queryParameters['state'] != state ||
        url.queryParameters['code_challenge'] != proof ||
        url.queryParameters['code_challenge_method'] != 'S256' ||
        url.queryParameters['scope'] != 'openid' ||
        url.queryParameters['redirect_uri'] !=
            origin.resolve('/v1/auth/google/callback').toString()) {
      throw const FormatException('Invalid Google authorization URL');
    }
    final payload = {'state': state, 'verifier': verifier};
    var completed = false;
    try {
      if (cancelled?.call() == true || !await openBrowser(url)) return null;
      final clock = Stopwatch()..start();
      final wait = delay ?? Future<void>.delayed;
      // Let the browser take foreground before the first polling request.
      if (canPoll != null) await wait(const Duration(seconds: 2));
      for (
        var attempt = 0;
        attempt < 42 && clock.elapsed < const Duration(minutes: 5);
        attempt++
      ) {
        // Android may suspend app networking while another app is foreground.
        // Never retry an uncertain finish: its authorization code is one-use.
        while (canPoll?.call() == false &&
            clock.elapsed < const Duration(minutes: 5)) {
          if (cancelled?.call() == true) return null;
          await wait(const Duration(seconds: 1));
        }
        if (cancelled?.call() == true) return null;
        if (clock.elapsed >= const Duration(minutes: 5)) break;
        final data = await _call('google/finish', payload);
        if (data['state'] == 'denied') return null;
        if (data['state'] == 'connected') {
          final token = data['session'];
          if (!FamilyAccountSession.validToken(token)) {
            throw const FormatException('Invalid Family session');
          }
          final session = FamilyAccountSession.parse(data, token as String);
          completed = true;
          if (cancelled?.call() == true) {
            await revoke(token);
            return null;
          }
          return session;
        }
        if (data['state'] != 'pending') {
          throw const FormatException('Invalid Google login state');
        }
        await wait(const Duration(seconds: 7));
      }
      throw const FamilyApiException('LOGIN_TIMEOUT', 408);
    } finally {
      if (!completed) {
        try {
          await _call('google/cancel', payload);
        } catch (_) {
          // A lost network or closed client leaves only an expiring handoff.
        }
      }
    }
  }

  Future<FamilyAccountSession> revalidate(String token) async =>
      FamilyAccountSession.parse(
        await _call('session', {}, token: token),
        token,
      );

  Future<void> revoke(String token) async {
    try {
      await _call('logout', {}, token: token);
    } on FamilyApiException catch (error) {
      if (error.status != 401) rethrow;
    }
  }

  static const _groupActions = {
    'list',
    'create',
    'invite',
    'join',
    'revoke-invite',
    'revoke-invite-id',
    'remove',
    'device-register',
    'devices',
    'device-unlink',
    'share-list',
    'share-audit',
    'share-create',
    'share-remove',
    'share-grant',
    'share-defaults',
    'share-read',
    'share-edit',
  };

  Future<FamilyJson> _group(String token, String action, FamilyJson data) {
    if (!_groupActions.contains(action) || testerKey == null) {
      throw ArgumentError('Invalid staging group action');
    }
    return _call('groups/$action', data, token: token);
  }

  void close() => _client.close();
}

abstract interface class FamilySessionVault {
  Future<String?> read();
  Future<void> write(String token);
  Future<void> clear();
}

/// Native secure storage, isolated by origin. No browser token persistence.
class NativeFamilySessionVault implements FamilySessionVault {
  NativeFamilySessionVault(Uri origin)
    : _key =
          'baubook_family_session_v1_${base64Url.encode(utf8.encode(origin.origin))}' {
    if (kIsWeb) throw UnsupportedError('Native Family session storage only');
  }

  final String _key;
  // Do not let a failed Family read reset the app's shared secure storage.
  static const _secure = FlutterSecureStorage(
    aOptions: AndroidOptions(resetOnError: false),
  );
  @override
  Future<String?> read() async {
    try {
      return await _secure.read(key: _key);
    } catch (_) {
      throw const FamilyApiException('SESSION_STORAGE_READ', 0);
    }
  }

  @override
  Future<void> write(String token) async {
    if (!FamilyAccountSession.validToken(token)) {
      throw ArgumentError('Invalid token');
    }
    try {
      await _secure.write(key: _key, value: token);
      if (await read() != token) {
        throw StateError('Family session not persisted');
      }
    } catch (_) {
      throw const FamilyApiException('SESSION_STORAGE_WRITE', 0);
    }
  }

  @override
  Future<void> clear() async {
    try {
      await _secure.delete(key: _key);
    } catch (_) {
      throw const FamilyApiException('SESSION_STORAGE_DELETE', 0);
    }
  }
}

/// Account lifecycle only; no entitlement, archive or sync ownership changes.
/// An unverified cached token is never exposed as an authenticated session.
class FamilyAccountController extends ChangeNotifier {
  FamilyAccountController(this.client, this.vault);
  final FamilyAuthClient client;
  final FamilySessionVault vault;
  FamilyAccountSession? _session;
  bool _busy = false, _disposed = false;
  bool get busy => _busy;
  String? get accountId => _session?.accountId;
  DateTime? get expiresAt => _session?.expiresAt;

  Future<T> _run<T>(Future<T> Function() task) async {
    if (_busy || _disposed) {
      throw StateError('Family account unavailable or operation in progress');
    }
    _busy = true;
    notifyListeners();
    try {
      return await task();
    } finally {
      _busy = false;
      if (!_disposed) notifyListeners();
    }
  }

  Future<void> restore() => _run(() async {
    _session = null;
    final token = await vault.read();
    if (token == null) return;
    if (!FamilyAccountSession.validToken(token)) {
      await vault.clear();
      return;
    }
    try {
      _session = await client.revalidate(token);
    } on FamilyApiException catch (error) {
      if (error.status == 401) {
        await vault.clear();
        return;
      }
      rethrow; // offline/quota: retain token but don't expose it as verified
    }
  });

  /// Never expose the bearer token to widgets. All group operations use the
  /// verified active account and the same serialized controller lifecycle.
  Future<FamilyJson> groupCall(String action, [FamilyJson data = const {}]) =>
      _run(() async {
        final session = _session;
        if (session == null) {
          throw const FamilyApiException('UNAUTHENTICATED', 401);
        }
        try {
          return await client._group(session._token, action, data);
        } on FamilyApiException catch (error) {
          if (error.status == 401) {
            _session = null;
            await vault.clear();
          }
          rethrow;
        }
      });

  Future<bool> signIn(
    FamilyIdentityProvider provider,
    FamilyTokenProvider obtainToken,
  ) => _signIn(() => client.signIn(provider, obtainToken));

  Future<bool> signInGoogleBrowser(
    Future<bool> Function(Uri) openBrowser, {
    bool Function()? cancelled,
    bool Function()? canPoll,
  }) => _signIn(
    () => client.signInGoogleBrowser(
      openBrowser,
      cancelled: () => _disposed || (cancelled?.call() ?? false),
      canPoll: canPoll,
    ),
  );

  Future<bool> _signIn(
    Future<FamilyAccountSession?> Function() login,
  ) => _run(() async {
    if (_session != null || await vault.read() != null) {
      throw StateError('Sign out before switching accounts');
    }
    final created = await login();
    if (created == null) return false;
    try {
      if (_disposed) {
        await client.revoke(created._token);
        return false;
      }
      await vault.write(created._token);
    } catch (_) {
      try {
        await client.revoke(created._token);
      } catch (_) {
        // Best effort: never mark the local login verified after write failure.
      }
      rethrow;
    }
    if (!_disposed) _session = created;
    return !_disposed;
  });

  /// A failed remote logout is not reported as successful. The local token is
  /// retained for retry, but further Family access is blocked until revalidated.
  Future<void> signOut() => _run(() async {
    _session = null;
    final token = await vault.read();
    if (FamilyAccountSession.validToken(token)) await client.revoke(token!);
    await vault.clear();
  });

  @override
  void dispose() {
    _disposed = true;
    _session = null;
    client.close();
    super.dispose();
  }
}
