import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:cryptography/cryptography.dart';

import 'package:baubook/family/family_account.dart';
import 'package:baubook/family/family_api.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

class _Vault implements FamilySessionVault {
  String? token;
  @override
  Future<String?> read() async => token;
  @override
  Future<void> write(String value) async => token = value;
  @override
  Future<void> clear() async => token = null;
}

void main() {
  final origin = Uri.parse('https://family.example.invalid');
  final nonce = 'n' * 43, token = 's' * 43, account = 'a' * 32;
  final expiry = DateTime.utc(2027).millisecondsSinceEpoch;
  late _Vault vault;
  late FamilyAccountController controller;
  late List<String> calls;
  bool revoked = false, offline = false;
  setUp(() {
    vault = _Vault();
    calls = [];
    revoked = false;
    offline = false;
    final client = MockClient((request) async {
      final action = request.url.path.split('/').last;
      calls.add(action);
      expect(request.url.origin, origin.origin);
      expect(request.followRedirects, false);
      if (offline) throw const SocketException('synthetic offline');
      http.Response ok(Object? data) =>
          http.Response(jsonEncode({'ok': true, 'data': data}), 200);
      if (action == 'challenge') {
        expect(request.headers['authorization'], isNull);
        return ok({'nonce': nonce, 'expiresAt': expiry});
      }
      if (action == 'complete') {
        expect(jsonDecode(request.body), {
          'provider': 'google',
          'nonce': nonce,
          'idToken': 'synthetic-id-token',
        });
        return ok({
          'accountId': account,
          'session': token,
          'expiresAt': expiry,
        });
      }
      expect(request.headers['authorization'], 'Bearer $token');
      if (revoked) {
        return http.Response('{"ok":false,"error":"UNAUTHENTICATED"}', 401);
      }
      if (action == 'logout') {
        revoked = true;
        return ok(null);
      }
      if (action == 'session') {
        return ok({'accountId': account, 'expiresAt': expiry});
      }
      throw StateError(action);
    });
    controller = FamilyAccountController(
      FamilyAuthClient(origin, client: client),
      vault,
    );
  });
  tearDown(() => controller.dispose());
  test('staging group calls use only the verified account session', () async {
    final key = 'b' * 64;
    final groupsVault = _Vault();
    bool denied = false;
    final groups = FamilyAccountController(
      FamilyAuthClient(
        origin,
        testerKey: key,
        client: MockClient((request) async {
          expect(request.headers['x-baubook-tester'], key);
          final action = request.url.path;
          Object? data;
          if (action.endsWith('/challenge')) {
            data = {'nonce': nonce};
          } else if (action.endsWith('/complete')) {
            data = {
              'accountId': account,
              'expiresAt': expiry,
              'session': token,
            };
          } else {
            expect(action, '/v1/auth/groups/list');
            expect(request.headers['authorization'], 'Bearer $token');
            expect(jsonDecode(request.body), {});
            if (denied) {
              return http.Response(
                '{"ok":false,"error":"UNAUTHENTICATED"}',
                401,
              );
            }
            data = {'families': [], 'testEntitled': false, 'canCreate': false};
          }
          return http.Response(jsonEncode({'ok': true, 'data': data}), 200);
        }),
      ),
      groupsVault,
    );
    try {
      await expectLater(
        groups.groupCall('list'),
        throwsA(isA<FamilyApiException>()),
      );
      expect(
        await groups.signIn(
          FamilyIdentityProvider.google,
          (_, _) async => 'synthetic',
        ),
        true,
      );
      expect((await groups.groupCall('list'))['canCreate'], false);
      await expectLater(groups.groupCall('../session'), throwsArgumentError);
      denied = true;
      await expectLater(
        groups.groupCall('list'),
        throwsA(isA<FamilyApiException>()),
      );
      expect(groups.accountId, isNull);
      expect(groupsVault.token, isNull);
    } finally {
      groups.dispose();
    }
  });
  test('diagnostics distinguish errors without exposing sensitive details', () {
    expect(
      familyAccountDiagnostic(const FamilyApiException('HTTP_ERROR', 404)),
      'HTTP_ERROR HTTP 404',
    );
    expect(
      familyAccountDiagnostic(
        const FamilyApiException('SESSION_STORAGE_READ', 0),
      ),
      'SESSION_STORAGE_READ',
    );
    expect(
      familyAccountDiagnostic(const FamilyApiException('secret-token', 500)),
      'HTTP_ERROR HTTP 500',
    );
    expect(
      familyAccountDiagnostic(http.ClientException('secret-token')),
      'NETWORK_ERROR',
    );
    expect(
      familyAccountDiagnostic(
        http.ClientException('Failed host lookup: secret-host'),
      ),
      'NETWORK_DNS',
    );
    expect(
      familyAccountDiagnostic(
        http.ClientException(
          'Connection closed before full header was received',
        ),
      ),
      'NETWORK_CLOSED',
    );
    expect(
      familyAccountDiagnostic(TimeoutException('secret-token')),
      'NETWORK_TIMEOUT',
    );
    expect(
      familyAccountDiagnostic(PlatformException(code: 'secret-token')),
      'PLATFORM_ERROR',
    );
    expect(
      familyAccountDiagnostic(const FormatException('secret-token')),
      'INVALID_RESPONSE',
    );
    expect(
      familyAccountDiagnostic(StateError('secret-token')),
      'ACCOUNT_STATE',
    );
  });
  test(
    'browser login reports the failing request without disclosing details',
    () async {
      final client = FamilyAuthClient(
        origin,
        client: MockClient((_) async {
          throw http.ClientException('Failed host lookup: secret-host');
        }),
      );
      try {
        await expectLater(
          client.signInGoogleBrowser(
            (_) async => fail('Browser must not open'),
          ),
          throwsA(
            isA<FamilyApiException>().having(
              (e) => e.code,
              'code',
              'GOOGLE_START_NETWORK_DNS',
            ),
          ),
        );
      } finally {
        client.close();
      }
    },
  );
  test(
    'nonce-bound sign in, secure persistence, server restore and logout',
    () async {
      expect(
        await controller.signIn(FamilyIdentityProvider.google, (
          provider,
          n,
        ) async {
          expect(n, nonce);
          return 'synthetic-id-token';
        }),
        true,
      );
      expect(vault.token, token);
      expect(controller.accountId, account);
      expect(calls, ['challenge', 'complete']);
      await controller.restore();
      expect(calls.last, 'session');
      expect(controller.accountId, account);
      await controller.signOut();
      expect(controller.accountId, isNull);
      expect(vault.token, isNull);
      expect(revoked, true);
    },
  );
  test('cancel does not complete login or persist credentials', () async {
    expect(
      await controller.signIn(
        FamilyIdentityProvider.apple,
        (_, _) async => null,
      ),
      false,
    );
    expect(calls, ['challenge']);
    expect(vault.token, isNull);
    expect(controller.accountId, isNull);
  });
  test(
    'offline restore, revoked token and failed logout fail closed',
    () async {
      vault.token = token;
      offline = true;
      await expectLater(controller.restore(), throwsA(isA<SocketException>()));
      expect(controller.accountId, isNull);
      expect(vault.token, token);
      await expectLater(controller.signOut(), throwsA(isA<SocketException>()));
      expect(vault.token, token);
      offline = false;
      revoked = true;
      await controller.restore();
      expect(vault.token, isNull);
      expect(controller.accountId, isNull);
    },
  );
  test(
    'invalid origin rejected and cached account cannot be switched silently',
    () async {
      expect(
        () => FamilyAuthClient(Uri.parse('http://family.example.invalid')),
        throwsArgumentError,
      );
      vault.token = token;
      await expectLater(
        controller.signIn(
          FamilyIdentityProvider.google,
          (_, _) async => 'fake',
        ),
        throwsStateError,
      );
      expect(calls, isEmpty);
    },
  );
  test('browser login uses PKCE proof, waits for return and keeps verifier out of browser URL', () async {
    final key = 'b' * 64;
    var requestedProof = '', polls = 0;
    var foreground = true, backgroundWaits = 0;
    final state = 't' * 43;
    final browser = MockClient((request) async {
      expect(request.headers['x-baubook-tester'], key);
      expect(request.persistentConnection, false);
      final body = jsonDecode(request.body) as Map;
      final action = request.url.path.split('/').last;
      Object? data;
      if (action == 'start') {
        requestedProof = body['proof'] as String;
        expect(requestedProof, hasLength(43));
        data = {
          'state': state,
          'authorizationUrl': Uri.https(
            'accounts.google.com',
            '/o/oauth2/v2/auth',
            {
              'state': state,
              'code_challenge': requestedProof,
              'code_challenge_method': 'S256',
              'scope': 'openid',
              'redirect_uri': origin
                  .resolve('/v1/auth/google/callback')
                  .toString(),
            },
          ).toString(),
        };
      } else {
        expect(action, 'finish');
        expect(foreground, true);
        expect(body['state'], state);
        final verifier = body['verifier'] as String;
        expect(
          base64Url
              .encode((await Sha256().hash(utf8.encode(verifier))).bytes)
              .replaceAll('=', ''),
          requestedProof,
        );
        if (polls++ == 0) {
          data = {'state': 'pending'};
        } else {
          data = {
            'state': 'connected',
            'accountId': account,
            'session': token,
            'expiresAt': expiry,
          };
        }
      }
      return http.Response(jsonEncode({'ok': true, 'data': data}), 200);
    });
    final client = FamilyAuthClient(origin, client: browser, testerKey: key);
    try {
      final result = await client.signInGoogleBrowser(
        (url) async {
          expect(url.host, 'accounts.google.com');
          expect(url.queryParameters['code_challenge'], requestedProof);
          expect(url.queryParameters.containsKey('verifier'), false);
          expect(url.toString().contains(key), false);
          foreground = false;
          return true;
        },
        canPoll: () => foreground,
        delay: (_) async {
          if (!foreground) {
            expect(polls, 0);
            if (++backgroundWaits == 3) foreground = true;
          }
        },
      );
      expect(result?.accountId, account);
      expect(polls, 2);
      expect(backgroundWaits, 3);
    } finally {
      client.close();
    }
  });
}
