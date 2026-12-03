/// Versione mostrata in home. Tenerla allineata a `version:` in pubspec.yaml.
const appVersion = '1.0.0';

class Release {
  final String version;
  final String date;
  final List<String> changes;
  const Release(this.version, this.date, this.changes);
}

/// Cronologia delle versioni, dalla più recente. Il testo resta in italiano.
const changelog = <Release>[
  Release('1.0.0', '3 dicembre 2026', [
    'Interfaccia in italiano, inglese, francese, spagnolo e tedesco, scelta dalla lingua del telefono.',
    'Assistente AI con provider multipli (Gemini, Groq, OpenRouter, Z.ai, NVIDIA, TokenHarbor, endpoint OpenAI generico) e cambio automatico del modello quando la quota finisce.',
    'L\'assistente legge lo storico del libretto, risponde alle domande e propone modifiche o eliminazioni da confermare.',
    'Backup con password, copia automatica giornaliera e ripristino delle chiavi API.',
    'Modelli AI modificabili per provider, con elenchi salvati nel backup.',
    'Promemoria ricorrenti: dopo la dose il richiamo successivo si programma da solo.',
    'Dose dei farmaci calcolata dal peso (mg/kg, mg/ml).',
    'Sverminazione come nuova voce, con richiamo predefinito e sezione nel PDF.',
    'Foto del cane con editor (sposta, ingrandisci, ritaglia), squadrata in home e scheda.',
    'Pillole delle scadenze in home, QR di riconoscimento, esportazione PDF e calendario.',
    'Pulsante per sostenere l\'app con una donazione.',
  ]),
  Release('0.9.0', '1 dicembre 2026', [
    'Prima versione completa: cani, vaccini, antiparassitari, pesi, analisi, terapie, visite e interventi.',
    'Backup e ripristino con foto e allegati.',
    'Promemoria delle scadenze e grafico del peso.',
  ]),
];
