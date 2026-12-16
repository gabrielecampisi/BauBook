import 'dart:convert';

import 'package:cryptography/cryptography.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../record_id.dart';

/// Account-scoped installation identifier, independent of animal and family
/// binding. No hardware identifiers, device name, or personal data collected.
/// Registration/revocation and device reception receipts are future server work.
class FamilyDeviceIdentity {
  static const _secure = FlutterSecureStorage(
    aOptions: AndroidOptions(resetOnError: false),
  );
  static final _loading = <String, Future<String>>{};

  static Future<String> load(String accountId) {
    if (accountId.isEmpty || accountId.length > 256) {
      throw ArgumentError('Invalid account id');
    }
    return _loading.putIfAbsent(accountId, () async {
      try {
        final hash = await Sha256().hash(utf8.encode(accountId));
        final key =
            'baubook_family_installation_v1_${base64Url.encode(hash.bytes)}';
        final old = await _secure.read(key: key);
        if (old != null) {
          if (!RegExp(r'^[a-f0-9]{32}$').hasMatch(old)) {
            throw StateError('family_invalid_device_id');
          }
          return old;
        }
        final id = newRecordId();
        await _secure.write(key: key, value: id);
        if (await _secure.read(key: key) != id) {
          throw StateError('family_device_id_not_persisted');
        }
        return id;
      } finally {
        _loading.remove(accountId);
      }
    });
  }
}
