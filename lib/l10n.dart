import 'package:flutter/widgets.dart' show WidgetsBinding, Locale;

import 'l10n/app_localizations.dart';
import 'l10n/legacy_messages.dart';

export 'l10n/app_localizations.dart';

/// Synchronous generated locale, also available to PDF and notifications.
final _locales = <String, AppLocalizations>{};

AppLocalizations get l10n {
  final code = L10n.supported.contains(L10n.code) ? L10n.code : 'en';
  return _locales.putIfAbsent(code, () => lookupAppLocalizations(Locale(code)));
}

/// Preferenza di lingua condivisa fra UI, PDF, notifiche e processi senza context.
///
/// Lingua scelta all'avvio da quella del telefono: italiano, inglese, francese,
/// spagnolo o tedesco. Qualsiasi altra lingua → inglese.
class L10n {
  static const supported = ['it', 'en', 'fr', 'es', 'de'];

  static String code = 'it';

  /// Scelta dell'utente: 'system' (predefinita) oppure un codice di [supported].
  static const system = 'system';
  static String preference = system;

  static String systemCode() {
    final locales = WidgetsBinding.instance.platformDispatcher.locales;
    final lang = locales.isEmpty
        ? 'en'
        : locales.first.languageCode.toLowerCase();
    return supported.contains(lang) ? lang : 'en';
  }

  static void init() => code = systemCode();

  /// Applica la preferenza; valori sconosciuti equivalgono a 'system'.
  static void apply(String? pref) {
    preference = supported.contains(pref) ? pref! : system;
    code = preference == system ? systemCode() : preference;
  }

  /// Nomi nella rispettiva lingua, così restano riconoscibili.
  static const nativeNames = {
    'it': 'Italiano',
    'en': 'English',
    'fr': 'Français',
    'es': 'Español',
    'de': 'Deutsch',
  };

  static String t(String it) {
    return lookupLegacyMessage(l10n, it, const {}) ?? it;
  }
}

/// Traduzione: `tr('Salva')`.
String tr(String it) => L10n.t(it);

/// Traduzione con segnaposto: `trp('Prossima: {d}', {'d': '12/03/2027'})`.
String trp(String template, Map<String, String> args) {
  return lookupLegacyMessage(l10n, template, args) ??
      template.replaceAllMapped(
        RegExp(r'\{(\w+)\}'),
        (m) => args[m[1]] ?? m[0]!,
      );
}
