/// Interruttore per gli screenshot destinati al pubblico.
///
/// Con `flutter build apk --dart-define=MASK_SENSITIVE=true` l'app nasconde i
/// dati personali che finirebbero nelle schermate (microchip e contatti del
/// veterinario). In una build normale, senza il define, non cambia nulla.
const maskSensitive = bool.fromEnvironment('MASK_SENSITIVE');
