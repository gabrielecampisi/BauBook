import 'dart:math';

final _random = Random.secure();

/// Identificativo opaco a 128 bit, indipendente dall'orologio e dalle sessioni.
String newRecordId() => List.generate(
  16,
  (_) => _random.nextInt(256).toRadixString(16).padLeft(2, '0'),
).join();
