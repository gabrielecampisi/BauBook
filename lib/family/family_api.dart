import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import 'family_records.dart';

class FamilyApiException implements Exception {
  const FamilyApiException(this.code, this.status, {this.retryAfter});
  final String code;
  final int status;
  final Duration? retryAfter;
  bool get retryLimited =>
      status == 429 || code == 'FREE_TIER_LIMIT' || code == 'DRIVE_BUDGET';
  @override
  String toString() => 'FamilyApiException($code,$status)';
}

abstract interface class FamilyApi {
  Future<FamilyJson> call(String action, FamilyJson data);
}

abstract interface class FamilyTransferApi implements FamilyApi {
  Future<void> putChunk(
    String familyId,
    String transferId,
    int index,
    Uint8List bytes,
  );
  Future<Uint8List> getChunk(
    String familyId,
    String transferId,
    int index,
    int expectedBytes,
  );
}

abstract interface class FamilyDriveApi implements FamilyApi {
  Future<void> putDriveFile(FamilyJson binding, Uint8List bytes);
  Future<Uint8List> getDriveFile(FamilyJson binding, int expectedBytes);
}

/// Explicitly constructed only after a session is obtained. Never logs payloads
/// or persists credentials. Loopback HTTP is allowed only for developer tests.
class FamilyHttpApi implements FamilyTransferApi, FamilyDriveApi {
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
    'devices/register',
    'devices/heartbeat',
    'devices/list',
    'devices/unlink',
    'transfers/begin',
    'transfers/commit',
    'transfers/ack',
    'transfers/status',
    'transfers/changes',
    'transfers/quota',
    'drive/status',
    'drive/start',
    'drive/finish',
    'drive/disconnect',
    'drive/locate',
  };
  Duration? _retryAfter(http.StreamedResponse response) {
    final seconds = int.tryParse(response.headers['retry-after'] ?? '');
    if (seconds == null || seconds < 1 || seconds > 86400) return null;
    return Duration(seconds: seconds);
  }

  @override
  Future<FamilyJson> call(String action, FamilyJson data) async {
    if (!_allowed.contains(action)) {
      throw ArgumentError('Unknown Family API action');
    }
    final body = jsonEncode(data);
    if (utf8.encode(body).length > 128000) {
      throw const FamilyApiException('BODY_TOO_LARGE', 413);
    }
    final request =
        http.Request(
            'POST',
            origin.resolve(
              action.startsWith('devices/') ||
                      action.startsWith('transfers/') ||
                      action.startsWith('drive/')
                  ? '/v1/$action'
                  : '/v1/sync/$action',
            ),
          )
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
      if (response.statusCode == 429 || response.statusCode == 503) {
        throw FamilyApiException(
          'HTTP_ERROR',
          response.statusCode,
          retryAfter: _retryAfter(response),
        );
      }
      throw const FamilyApiException('INVALID_RESPONSE', 502);
    }
    if (response.statusCode != 200 || json['ok'] != true) {
      final code = json['error'];
      throw FamilyApiException(
        code is String && RegExp(r'^[A-Z_]{1,64}$').hasMatch(code)
            ? code
            : 'HTTP_ERROR',
        response.statusCode,
        retryAfter: _retryAfter(response),
      );
    }
    return familyMap(json['data']);
  }

  Uri _chunkUri(String family, String transfer, int index) {
    final valid = RegExp(r'^[A-Za-z0-9_-]{1,128}$');
    if (!valid.hasMatch(family) ||
        !valid.hasMatch(transfer) ||
        index < 0 ||
        index > 99999999) {
      throw ArgumentError('Invalid transfer chunk');
    }
    return origin.resolve('/v1/transfers/$family/$transfer/chunks/$index');
  }

  Future<http.StreamedResponse> _binary(
    String method,
    Uri uri, [
    Uint8List? bytes,
  ]) {
    final request = http.Request(method, uri)
      ..followRedirects = false
      ..headers['Authorization'] = 'Bearer $_session';
    if (bytes != null) {
      request.headers['Content-Type'] = 'application/octet-stream';
      request.bodyBytes = bytes;
    }
    return _client.send(request).timeout(const Duration(seconds: 20));
  }

  Future<Uint8List> _bounded(http.StreamedResponse response, int max) async {
    final out = BytesBuilder(copy: false);
    await for (final chunk in response.stream.timeout(
      const Duration(seconds: 20),
    )) {
      if (out.length + chunk.length > max) {
        throw const FamilyApiException('RESPONSE_TOO_LARGE', 502);
      }
      out.add(chunk);
    }
    return out.takeBytes();
  }

  Never _binaryError(http.StreamedResponse response, Uint8List bytes) {
    String code = 'HTTP_ERROR';
    try {
      final raw = familyMap(jsonDecode(utf8.decode(bytes)))['error'];
      if (raw is String && RegExp(r'^[A-Z_]{1,64}$').hasMatch(raw)) code = raw;
    } catch (_) {}
    throw FamilyApiException(
      code,
      response.statusCode,
      retryAfter: _retryAfter(response),
    );
  }

  @override
  Future<void> putChunk(
    String familyId,
    String transferId,
    int index,
    Uint8List bytes,
  ) async {
    if (bytes.isEmpty || bytes.length > 512000) {
      throw ArgumentError('Invalid chunk size');
    }
    final response = await _binary(
      'PUT',
      _chunkUri(familyId, transferId, index),
      bytes,
    );
    final data = await _bounded(response, 20000);
    if (response.statusCode != 200) _binaryError(response, data);
    if (familyMap(jsonDecode(utf8.decode(data)))['ok'] != true) {
      throw const FamilyApiException('INVALID_RESPONSE', 502);
    }
  }

  @override
  Future<Uint8List> getChunk(
    String familyId,
    String transferId,
    int index,
    int expectedBytes,
  ) async {
    if (expectedBytes < 1 || expectedBytes > 512000) {
      throw ArgumentError('Invalid chunk size');
    }
    final response = await _binary(
      'GET',
      _chunkUri(familyId, transferId, index),
    );
    if (response.statusCode != 200) {
      _binaryError(response, await _bounded(response, 20000));
    }
    if (response.headers['content-type']?.split(';').first !=
        'application/octet-stream') {
      throw const FamilyApiException('INVALID_RESPONSE', 502);
    }
    final bytes = await _bounded(response, expectedBytes);
    if (bytes.length != expectedBytes) {
      throw const FamilyApiException('INVALID_CHUNK', 502);
    }
    return bytes;
  }

  @override
  Future<void> putDriveFile(FamilyJson binding, Uint8List bytes) async {
    if (bytes.isEmpty ||
        bytes.length > 20000000 ||
        binding['bytes'] != bytes.length) {
      throw ArgumentError('Invalid Drive file size');
    }
    final encoded = base64Url
        .encode(utf8.encode(jsonEncode(binding)))
        .replaceAll('=', '');
    if (encoded.length > 4096) throw ArgumentError('Invalid Drive binding');
    final request = http.Request('POST', origin.resolve('/v1/drive/upload'))
      ..followRedirects = false
      ..headers.addAll({
        'Authorization': 'Bearer $_session',
        'Content-Type': 'application/octet-stream',
        'X-BauBook-Binding': encoded,
      })
      ..bodyBytes = bytes;
    final response = await _client
        .send(request)
        .timeout(const Duration(seconds: 120));
    final data = await _bounded(response, 20000);
    if (response.statusCode != 200) _binaryError(response, data);
    final raw = familyMap(jsonDecode(utf8.decode(data)));
    if (raw['ok'] != true || familyMap(raw['data'])['state'] != 'ready') {
      throw const FamilyApiException('INVALID_RESPONSE', 502);
    }
  }

  @override
  Future<Uint8List> getDriveFile(FamilyJson binding, int expectedBytes) async {
    if (expectedBytes < 1 ||
        expectedBytes > 20000000 ||
        binding['bytes'] != expectedBytes) {
      throw ArgumentError('Invalid Drive file size');
    }
    final request = http.Request('POST', origin.resolve('/v1/drive/download'))
      ..followRedirects = false
      ..headers.addAll({
        'Authorization': 'Bearer $_session',
        'Content-Type': 'application/json',
      })
      ..body = jsonEncode(binding);
    final response = await _client
        .send(request)
        .timeout(const Duration(seconds: 120));
    if (response.statusCode != 200) {
      _binaryError(response, await _bounded(response, 20000));
    }
    if (response.headers['content-type']?.split(';').first !=
        'application/octet-stream') {
      throw const FamilyApiException('INVALID_RESPONSE', 502);
    }
    final bytes = await _bounded(response, expectedBytes);
    if (bytes.length != expectedBytes) {
      throw const FamilyApiException('INVALID_CHUNK', 502);
    }
    return bytes;
  }

  void close() => _client.close();
}
