import 'dart:async';

import 'package:flutter/services.dart';

import 'vet_location_native.dart'
    if (dart.library.js_interop) 'vet_location_web.dart'
    as platform;

Future<(double, double)> currentVetLocation() =>
    platform.currentLocation().timeout(
      const Duration(seconds: 30),
      onTimeout: () => throw PlatformException(code: 'location_timeout'),
    );

/// Messaggio l10n (chiave italiana) per un errore di ricerca veterinari.
String vetSearchErrorKey(Object error, {required bool byLocation}) {
  if (!byLocation && error is PlatformException) {
    switch (error.code) {
      case 'permission_denied':
        return 'Permesso di posizione negato. Consentilo nelle impostazioni del dispositivo oppure cerca per località o CAP.';
      case 'location_disabled':
        return 'La localizzazione del dispositivo è disattivata. Attivala oppure cerca per località o CAP.';
      case 'location_timeout':
        return 'Posizione non ottenuta in tempo. Riprova o cerca per località o CAP.';
      default:
        return 'Impossibile ottenere la posizione. Riprova o cerca per località o CAP.';
    }
  }
  if (!byLocation && error is TimeoutException) {
    return 'Posizione non ottenuta in tempo. Riprova o cerca per località o CAP.';
  }
  if (!byLocation) {
    return 'Impossibile ottenere la posizione. Riprova o cerca per località o CAP.';
  }
  if (error is StateError && error.message == 'Locality not found') {
    return 'Località non trovata. Controlla il nome o il CAP.';
  }
  return 'Ricerca non disponibile. Verifica la connessione e riprova.';
}

bool vetErrorIsPermission(Object error) =>
    error is PlatformException && error.code == 'permission_denied';
