import 'l10n.dart';

/// Versione mostrata in home. Tenerla allineata a `version:` in pubspec.yaml.
const appVersion = '1.0.5';

class Release {
  final String version;
  final String date;
  final List<String> changes;
  const Release(this.version, this.date, this.changes);
}

/// Cronologia delle versioni, dalla più recente. Le voci passano da tr().
final changelog = <Release>[
  Release('1.0.5', '10 dicembre 2026', [
    tr(
      'Aggiunto il pacchetto di 30 sticker di Muffin per WhatsApp, con anteprima e download ZIP.',
    ),
    tr('Impostazioni e sottopagine adattive su smartphone, tablet e browser.'),
  ]),
  Release('1.0.4', '9 dicembre 2026', [
    tr('Salvataggi più rapidi e affidabili, con protezione dai duplicati.'),
    tr('Migliorata la gestione dei promemoria e delle notifiche.'),
    tr('Backup automatici e ripristino dei dati più sicuri.'),
    tr('Migliorate la privacy e la precisione dell\'Assistente AI.'),
    tr('Corretti il calcolo delle posologie e la gestione delle scadenze.'),
    tr('Migliorata la gestione di immagini, allegati e PDF.'),
    tr('Correzioni di errori e ottimizzazioni delle prestazioni.'),
  ]),
  Release('1.0.3', '9 dicembre 2026', [
    tr('Nuovo stile grafico della Home esteso a tutte le pagine e ai popup.'),
    tr('Il QR di emergenza non include i dati del veterinario.'),
    tr('Con più animali, il totale delle spese è raggruppato per tipologia.'),
    tr(
      'Dopo il ripristino si torna subito alla Home e l\'assistente propone le chiavi API se mancano.',
    ),
    tr(
      'L\'assistente risponde a «Cosa posso fare?» con l\'elenco completo delle richieste.',
    ),
    tr(
      'Nella scheda animale il mobile non viene duplicato quando coincide con il fisso.',
    ),
  ]),
  Release('1.0.2', '3 dicembre 2026', [
    tr(
      'Copia automatica configurabile: cartella, periodicità e numero di copie.',
    ),
    tr('Il link per le donazioni punta al profilo PayPal corretto.'),
  ]),
  Release('1.0.1', '3 dicembre 2026', [
    tr('Le pagine degli allegati PDF entrano nel libretto.'),
  ]),
  Release('1.0.0', '3 dicembre 2026', [
    tr('Interfaccia in italiano, inglese, francese, spagnolo e tedesco.'),
    tr('Assistente AI con provider multipli e cambio automatico del modello.'),
    tr(
      'L\'assistente legge lo storico, risponde alle domande e propone modifiche da confermare.',
    ),
    tr('Backup con password, copia automatica e chiavi API ripristinate.'),
    tr('Promemoria ricorrenti: il richiamo successivo si programma da solo.'),
    tr('Dose dei farmaci calcolata dal peso.'),
    tr('Sverminazione con richiamo predefinito.'),
    tr('Modelli AI modificabili per provider.'),
    tr('Numero di versione in home con changelog.'),
    tr('Pulsante per sostenere l\'app con una donazione.'),
  ]),
];
