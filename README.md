# BauBook — libretto sanitario per cani

App Flutter (Android, con build web disponibile) per tenere il libretto sanitario del proprio cane:
vaccinazioni, antiparassitari, sverminazioni, terapie, pesi, analisi con allegati, visite e interventi,
con scadenze, promemoria, PDF e assistente AI. Italiano, inglese, francese, spagnolo e tedesco.

I dati restano sul dispositivo: nessun account, nessun server. Le chiavi API dei provider AI sono
salvate nello storage cifrato del telefono e finiscono nel backup cifrate.

## Funzioni

- **Anagrafica e storico** — dati del cane (razza, microchip, nascita, mantello, allergie, patologie,
  veterinario, proprietario) e voci divise per tipo.
- **Scadenze** — richiamo della prossima dose con promemoria locali (oggi, domani, 7 giorni prima per
  le visite programmate). Le pillole in home mostrano solo ciò che è scaduto o scade entro 10 giorni.
- **Ricorrenze** — vaccino 12 mesi, sverminazione 3 mesi, antiparassitario 1/3/6 mesi secondo il
  formato; con "Somministrato" il richiamo successivo si riprogramma da solo.
- **Terapie** — periodo di somministrazione, promemoria giornaliero, dose calcolata dal peso
  (mg/kg e mg/ml) e progresso giorno per giorno.
- **Analisi e allegati** — foto o PDF collegati alla voce, con editor per ruotare e ritagliare.
- **PDF e QR** — libretto completo in PDF condivisibile e QR di riconoscimento con i contatti di
  emergenza.
- **Spese** — totale per anno delle voci con costo.
- **Assistente AI** — legge lo storico, risponde a domande ("quando è stata l'ultima vaccinazione di
  Remì?"), propone nuove voci e modifiche da confermare. Provider: Gemini, Groq, OpenRouter, Z.ai,
  NVIDIA NIM, TokenHarbor o qualsiasi endpoint compatibile OpenAI; per ogni provider l'elenco dei
  modelli è modificabile e, se un modello esaurisce la quota, si passa al successivo.
- **Backup** — file JSON con foto e allegati, cifrabile con password (AES-256-GCM, PBKDF2), copia
  automatica giornaliera delle ultime 7 nella cartella privata dell'app, ripristino che recupera anche
  chiavi API e modelli AI.
- **Cinque lingue** — italiano, inglese, francese, spagnolo e tedesco, scelte dalla lingua del
  telefono; per le altre lingue si usa l'inglese.

## Requisiti

- Flutter 3.50+ / Dart 3.x
- Android SDK per la build APK

## Build

```bash
flutter pub get
flutter run                       # debug su dispositivo/emulatore
flutter build apk --release --no-tree-shake-icons
```

`--no-tree-shake-icons` è necessario con le versioni recenti di Flutter/AGP usate qui: senza,
l'APK di release può perdere le icone.

Lo script `build_and_install.bat` (Windows) compila la release e la installa con
`adb install -r`, mantenendo i dati dell'app.

### Firma

La release si firma con il keystore indicato in `android/key.properties`
(`storeFile`, `storePassword`, `keyAlias`, `keyPassword`), letti in
`android/app/build.gradle.kts`; senza quel file la build usa la chiave di debug.
Keystore e `key.properties` non sono nel repository: vanno conservati a parte,
perché senza la stessa chiave non si possono pubblicare aggiornamenti
installabili sopra la versione precedente.

## Installare l'APK

Nelle [Release](https://github.com/gabrielecampisi/BauBook/releases) c'è l'APK
firmato: `arm64-v8a` per quasi tutti i telefoni, `armeabi-v7a` per quelli a 32
bit, `x86_64` per emulatori e Chromebook, `universal` per ogni dispositivo.
Va installato abilitando l'installazione da origini sconosciute: l'app non è
sul Play Store. Gli aggiornamenti si installano sopra la versione precedente
senza perdere i dati.

## Struttura

```
lib/
  main.dart              avvio, lingua, tema
  store.dart             stato, persistenza, backup/ripristino, notifiche
  models.dart            Dog, Entry, tipi di voce
  gemini_service.dart    assistente AI, provider e fallback dei modelli
  ai_backup.dart         cifratura (chiavi nel backup, backup con password)
  l10n.dart, l10n_extra.dart  traduzioni
  changelog.dart         versione e note di rilascio
  pdf_export.dart        libretto PDF
  notifications.dart     promemoria locali
  screens/               home, scheda cane, form, assistente, backup, QR, spese, modelli AI
```

## Privacy

- Nessun dato inviato a server propri: l'app funziona offline, tranne le chiamate al provider AI
  scelto quando usi l'assistente.
- Chiavi API in `flutter_secure_storage`; nel backup sono cifrate (le chiavi con un segreto
  applicativo, l'intero file se scegli una password).
- Il backup contiene dati personali e foto: trattalo come tale.

## Sostieni il progetto

Se l'app ti è utile puoi offrirmi un caffè: [paypal.me/gabrielecampisi](https://www.paypal.me/gabrielecampisi).
