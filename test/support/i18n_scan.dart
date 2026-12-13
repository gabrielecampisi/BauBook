import 'dart:convert';
import 'dart:io';

import 'package:baubook/l10n.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Parole italiane che non esistono (come parole) in en/fr/es/de.
final _strictIt = RegExp(
  r'\b(aggiungi|aggiunto|salva|annulla|elimina|scheda|animale|animali|prossim[aeio]|richiam[oi]|vaccinazion[ei]|vaccini|nessun[ao]?|inserisci|impossibile|riprova|scadenz[ae]|promemoria|sverminazione|antiparassitar\w+|allegat[oi]|opzionale|giorni|oggi|domani|seleziona|scegli|gatto|cane|ricerca|impostazioni|lingua|spese|libretto|proprietario|toelettatori|pensioni|dispositivo|conferma|chiudi|apri|ripristina|scarica|condividi|errore|disponibile|attenzione)\b|[a-z][àèìòù](?![a-zà-ÿ])',
  caseSensitive: false,
);
final _commonIt = RegExp(
  r'\b(il|lo|gli|dei|della|delle|nel|nella|per|con|che|non|una|uno|più|sono|del|dal|alla|alle|tuo|tuoi|tua|questo|questa|quando|oppure|già|sul|sulla)\b',
  caseSensitive: false,
);

List<String> visibleTexts(WidgetTester t) {
  final out = <String>[];
  void add(String? s) {
    if (s != null && s.trim().isNotEmpty) out.add(s.trim());
  }

  for (final w in t.allWidgets) {
    if (w is Text) {
      add(w.data ?? w.textSpan?.toPlainText());
    } else if (w is RichText) {
      add(w.text.toPlainText());
    } else if (w is InputDecorator) {
      final d = w.decoration;
      add(d.labelText);
      add(d.hintText);
      add(d.helperText);
      add(d.errorText);
    } else if (w is Tooltip) {
      add(w.message);
    } else if (w is Semantics) {
      add(w.properties.label);
      add(w.properties.hint);
      add(w.properties.tooltip);
    }
  }
  return out;
}

/// Testi visibili che sembrano non tradotti in [lang]; [allow] elenca i
/// frammenti dei dati di prova inseriti dall'utente, che non vanno tradotti.
List<String> leaks(
  WidgetTester t,
  String lang, {
  Set<String> allow = const {},
}) {
  final found = <String>{};
  for (final raw in visibleTexts(t)) {
    for (final s in raw.split('\n')) {
      if (s.trim().length < 3 || allow.any(s.contains)) continue;
      if (lang == 'it') continue;
      final saved = L10n.code;
      L10n.code = lang;
      final translated = L10n.t(s);
      L10n.code = saved;
      if (translated != s ||
          _strictIt.hasMatch(s) ||
          ((lang == 'en' || lang == 'de') && _commonIt.hasMatch(s))) {
        found.add(s);
      }
    }
  }
  return found.toList()..sort();
}

// Exact catalog comparison, ignoring terms legitimately shared by languages.
List<String> catalogLeaks(WidgetTester t, String lang) {
  if (lang == 'it') return [];
  final source = jsonDecode(
    File('lib/l10n/app_it.arb').readAsStringSync(),
  ) as Map<String, dynamic>;
  final italian = source.entries
      .where(
        (e) =>
            !e.key.startsWith('@') &&
            e.value is String &&
            !(e.value as String).contains('{'),
      )
      .map((e) => (e.value as String).replaceAll("''", "'"))
      .toSet();
  final translated = jsonDecode(
    File('lib/l10n/app_$lang.arb').readAsStringSync(),
  ) as Map<String, dynamic>;
  final localizedValues = translated.entries
      .where((e) => !e.key.startsWith('@'))
      .map((e) => e.value.toString().replaceAll("''", "'"))
      .toSet();
  return visibleTexts(t)
      .where((s) {
        return italian.contains(s) && !localizedValues.contains(s);
      })
      .toSet()
      .toList()
    ..sort();
}
