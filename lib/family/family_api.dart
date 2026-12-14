import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import 'family_records.dart';

class FamilyApiException implements Exception {
  const FamilyApiException(this.code, this.status);
  final String code;
  final int status;
  @override
  String toString() => 'FamilyApiException($code,$status)';
}

abstract interface class FamilyApi {
  Future<FamilyJson> call(String action, FamilyJson data);
}

/// Explicitly constructed only after a session is obtained. Never logs payloads
/// or persists credentials. Loopback HTTP is allowed only for developer tests.
class FamilyHttpApi implements FamilyApi {
  FamilyHttpApi(
    this.origin,
    this._session, {
    http.Client? client,
    bool allowLoopback = false,
  }) : _client = client ?? http.Client() {
    final loopback = ['127.0.0.1', 'localhost', '::1'].contains(origin.host);
    if ((origin.scheme != 'https' &&
            !(allowLoopback && loopback && origin.scheme == 'http')) ||
        origin.userInfo.isNotEmpty ||
        origin.hasQuery ||
        origin.hasFragment ||
        !['', '/'].contains(origin.path) ||
        !RegExp(r'^[A-Za-z0-9_-]{43}$').hasMatch(_session)) {
      throw ArgumentError('Invalid Family API configuration');
    }
  }
  final Uri origin;
  final String _session;
  final http.Client _client;
  static const _allowed = {
    'manifest',
    'snapshot',
    'pull',
    'push',
    'preview',
    'publish',
    'audit',
  };
  @override
  Future<FamilyJson> call(String action, FamilyJson data) async {
    if (!_allowed.contains(action)) {
      throw ArgumentError('Unknown Family API action');
    }
    final body = jsonEncode(data);
    if (utf8.encode(body).length > 128000) {
      throw const FamilyApiException('BODY_TOO_LARGE', 413);
    }
    final request = http.Request('POST', origin.resolve('/v1/sync/$action'))
      ..followRedirects = false
      ..headers.addAll({
        'Authorization': 'Bearer $_session',
        'Content-Type': 'application/json',
      })
      ..body = body;
    final response = await _client
        .send(request)
        .timeout(const Duration(seconds: 20));
    final bytes = <int>[];
    await for (final chunk in response.stream.timeout(
      const Duration(seconds: 20),
    )) {
      bytes.addAll(chunk);
      if (bytes.length > 2000000) {
        throw const FamilyApiException('RESPONSE_TOO_LARGE', 502);
      }
    }
    FamilyJson json;
    try {
      json = familyMap(jsonDecode(utf8.decode(bytes)));
    } catch (_) {
      throw const FamilyApiException('INVALID_RESPONSE', 502);
    }
    if (response.statusCode != 200 || json['ok'] != true) {
      final code = json['error'];
      throw FamilyApiException(
        code is String && RegExp(r'^[A-Z_]{1,64}$').hasMatch(code)
            ? code
            : 'HTTP_ERROR',
        response.statusCode,
      );
    }
    return familyMap(json['data']);
  }

  void close() => _client.close();
}
