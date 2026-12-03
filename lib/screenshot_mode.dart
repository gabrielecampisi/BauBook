import 'dart:io';

/// Interruttore per gli screenshot destinati al pubblico.
///
/// Con `flutter build apk --dart-define=MASK_SENSITIVE=true` l'app nasconde i
/// dati personali che finirebbero nelle schermate (microchip e contatti del
/// veterinario). In una build normale, senza il define, non cambia nulla.
const maskSensitive = bool.fromEnvironment('MASK_SENSITIVE');

/// File della foto da mostrare: negli screenshot si usa il segnaposto (zampa),
/// così nessuna immagine personale finisce in un'immagine pubblica.
File? animalPhoto(String? path) {
  if (maskSensitive || path == null) return null;
  final file = File(path);
  return file.existsSync() ? file : null;
}
