# BauBook 🐾

**Il libretto sanitario dei tuoi animali (cani e gatti), sul telefono.** Vaccini, terapie, scadenze,
analisi, promemoria e un assistente AI che conosce lo storico di ogni animale. Offline, senza
account, senza server: i dati restano sul dispositivo.

[![Flutter](https://img.shields.io/badge/Flutter-3.50+-02569B?logo=flutter&logoColor=white)](https://flutter.dev)
[![Piattaforma](https://img.shields.io/badge/piattaforma-Android-3DDC84?logo=android&logoColor=white)](#installare-lapk)
[![Release](https://img.shields.io/github/v/release/gabrielecampisi/BauBook?label=ultima%20versione)](https://github.com/gabrielecampisi/BauBook/releases/latest)
[![Lingue](https://img.shields.io/badge/lingue-IT%20%C2%B7%20EN%20%C2%B7%20FR%20%C2%B7%20ES%20%C2%B7%20DE%20%C2%B7%20PT%20%C2%B7%20PT--PT-0E9AA7)](#sette-lingue)
[![Licenza](https://img.shields.io/badge/licenza-tutti%20i%20diritti%20riservati-B03A2E)](LICENSE)

## I problemi di tutti i giorni

- **Dimenticare un richiamo o un antiparassitario.** Il richiamo successivo lo propone BauBook, in
  base al tipo di voce, e il telefono ti avvisa il giorno stesso, il giorno prima e una settimana
  prima della visita. Con un tocco su "Somministrato" la scadenza si sposta avanti da sola.
- **Dover mostrare lo storico al veterinario, e farlo in fretta.** In ambulatorio non serve
  ricostruire a memoria: si apre la scheda, si tocca **Esporta libretto PDF** e il documento con
  anagrafica, vaccini, terapie e referti è pronto da mandare o stampare.
- **Un'emergenza per strada.** Ogni cane ha un **QR** con nome, microchip, gruppo sanguigno,
  allergie e i telefoni di proprietario e veterinario: si stampa e si attacca al collare o al
  trasportino, e chi lo trova ha subito quello che serve, anche senza il tuo telefono.

## Qualche schermata

| Home | Scheda del cane |
| --- | --- |
| ![Home: i cani, le scadenze e le azioni rapide](docs/screenshots/01-home.png) | ![Scheda di un cane: anagrafica, contatti e strumenti](docs/screenshots/02-scheda.png) |
| **Salute**, con le voci divise per tipo | Pannello **Altro**, con il QR per condividere l'app |
| ![Sezioni sanitarie: vaccini, antiparassitari, sverminazione, terapie](docs/screenshots/03-salute.png) | ![Pannello Altro con il QR di download e le utilità](docs/screenshots/04-altro.png) |

| Inserimento di una terapia | Peso | Analisi |
| --- | --- | --- |
| ![Nuova terapia: farmaco, posologia, periodo e proposta della dose dal peso](docs/screenshots/05-terapia.png) | ![Peso: andamento nel tempo e storico delle pesate](docs/screenshots/06-peso.png) | ![Analisi: referti per data, con esito e allegati](docs/screenshots/07-analisi.png) |

**L'assistente AI in azione.** Una domanda in italiano e la risposta costruita sui dati veri del
cane, con le date dei richiami:

![L'assistente AI risponde sulle prossime scadenze del cane](docs/screenshots/08-assistente.png)

> **📄 Il libretto in PDF, pronto per il veterinario**
>
> Dalla scheda del cane, **Esporta libretto PDF** compone in pochi secondi un documento impaginato:
> anagrafica e contatti in testa, poi tutte le voci in ordine di data con posologie, note, referti e
> prossime scadenze. Il PDF si condivide con un tocco dal menu di sistema — WhatsApp, email, Drive,
> la chat dello studio — oppure si stampa: al veterinario arriva un documento leggibile e completo,
> non una sfilza di foto. La generazione avviene sul telefono, senza connessione.

## Cosa fa

BauBook tiene un libretto per ogni cane: anagrafica completa, tutte le voci sanitarie in ordine di
data, la prossima scadenza calcolata da sola, promemoria sul telefono che arrivano anche a giorni di
distanza, un PDF pronto da mandare al veterinario e un assistente AI che legge lo storico per
rispondere alle domande.

### Libretto del cane

- **Otto tipi di voce**: vaccinazioni, antiparassitari, sverminazione, peso, analisi, terapie, visite
  e farmaci, sterilizzazione e interventi.
- **Anagrafica**: razza, microchip, data di nascita, sesso, mantello, gruppo sanguigno, allergie,
  patologie, note, foto del cane.
- **Contatti**: proprietario e veterinario con telefono (fisso e mobile/WhatsApp), pronti da
  condividere in caso di emergenza.
- **Specie**: supporto a cani e gatti, con gruppi sanguigni specifici per specie e icona dedicata
  (zampa) per ciascuno.
- **Contatti utili**: rubrica di veterinari, toelettatori, pensioni e numeri di emergenza, gestita
  dal pannello **Altro** e inclusa nel backup.
- **Storico in ordine**: ogni voce con data, dettagli, costo, note e allegati.

### Scadenze che si calcolano da sole

Quando registri una voce, il richiamo successivo viene proposto in base al tipo:

| Voce | Richiamo predefinito |
| --- | --- |
| Vaccinazione | 12 mesi |
| Sverminazione | 3 mesi |
| Antiparassitario — pasticca | 3 mesi |
| Antiparassitario — collare o iniezione | 6 mesi |
| Antiparassitario — altro | 1 mese |

- In home restano solo le cose che contano: le scadenze **già passate** e quelle **entro 7 giorni**.
- Con "Somministrato" la voce si sposta avanti di un periodo e il promemoria si riprogramma.
- **Promemoria locali** il giorno stesso, il giorno prima e (per le visite programmate) una settimana
  prima: funzionano senza connessione.
- **Aggiungi al calendario**: ogni scadenza si esporta come evento `.ics` da condividere con Google
  Calendar, Outlook o l'app di sistema.

### Terapie con la dose calcolata

- Periodo di somministrazione (dal/al) con **promemoria giornaliero** e avanzamento giorno per giorno.
- **Dose dal peso**: inserisci peso, mg/kg e concentrazione (mg/ml) e BauBook calcola millilitri e
  milligrammi, riportandoli nella posologia della voce.

### Analisi, foto e referti

- Allega **foto o PDF** a qualsiasi voce (lastina, emocromo, referto).
- Editor integrato per **ruotare e ritagliare** le immagini prima di salvarle.
- Apertura dei PDF con l'app di sistema.

### PDF e QR

- **Libretto PDF** completo, con anagrafica, contatti e tutte le voci: impaginato per essere letto o
  stampato, condivisibile con un tocco.
- **QR di emergenza**: un codice con nome, microchip, gruppo sanguigno, allergie e i telefoni di
  proprietario e veterinario, da stampare e attaccare alla medaglietta o al trasportino.
- Ogni QR si può condividere come immagine PNG pronta da stampare.

### Spese

- Ogni voce può avere un costo: BauBook somma l'anno in corso, così sai quanto spendi davvero in
  veterinario.

### Assistente AI

L'assistente conosce lo storico di tutti i cani e risponde in linguaggio naturale ("quando è stata
l'ultima vaccinazione di Remì?", "cosa devo dare a Maggie questa settimana?").

- **Sei provider pronti** — Gemini, Groq, OpenRouter, Z.ai (GLM), NVIDIA NIM, TokenHarbor — più
  qualsiasi endpoint compatibile OpenAI indicato a mano.
- **Fallback automatico**: se un modello esaurisce la quota o risponde con errore, si passa al
  successivo dell'elenco.
- **Elenco modelli modificabile** per ogni provider, dalla schermata dei modelli AI.
- **Modifiche proposte, mai silenziose**: quando l'assistente propone una nuova voce o una modifica,
  la mostri e la confermi tu prima che venga salvata.
- La chiave API è tua, resta nel telefono e non passa da nessun server nostro.

### Backup e ripristino

- **File JSON** con animali, voci, foto, allegati e contatti utili: si salva dove vuoi e si
  ripristina su un altro telefono.
- **Wizard di primo avvio**: guida iniziale per inserire i dati del proprietario, del veterinario
  (con scansione QR) e il primo animale; è possibile ripristinare un backup esistente o saltare
  ogni passaggio.
- **Cifratura con password**: AES-256-GCM con chiave derivata da PBKDF2-HMAC-SHA256 (120.000
  iterazioni). Senza la password il file non è leggibile.
- **Copia automatica** giornaliera delle ultime 7 nella cartella privata dell'app.
- Il ripristino recupera i modelli AI e le chiavi API presenti nei backup, inclusi quelli delle versioni precedenti. Le nuove copie senza password (anche automatiche) escludono le chiavi API; nei backup manuali protetti da password è possibile scegliere se includerle.

### Sette lingue

Italiano, inglese, francese, spagnolo, tedesco, portoghese (Brasile) e portoghese (Portogallo), scelti automaticamente dalla lingua del telefono;
per tutte le altre lingue l'app usa l'inglese. Sono tradotti anche i PDF, le notifiche e il changelog.

## Installare l'APK

L'app non è sul Play Store: si scarica dalle
[Release](https://github.com/gabrielecampisi/BauBook/releases/latest).

| File | Quando usarlo | Peso |
| --- | --- | --- |
| `BauBook-x.y.z-arm64-v8a.apk` | quasi tutti i telefoni Android recenti | ~30 MB |
| `BauBook-x.y.z-armeabi-v7a.apk` | telefoni più vecchi a 32 bit | ~27 MB |
| `BauBook-x.y.z-x86_64.apk` | emulatori e Chromebook | ~32 MB |
| `BauBook-x.y.z-universal.apk` | funziona su qualsiasi dispositivo | ~81 MB |

Va abilitata l'installazione da origini sconosciute. Gli aggiornamenti si installano sopra la
versione precedente senza perdere i dati.

### Aggiornamenti con Obtainium

[Obtainium](https://github.com/ImranR98/Obtainium) prende gli APK direttamente dalle Release e avvisa
quando ne esce una nuova: si installa una volta e non si torna più a scaricare il file a mano.

[![Aggiungi a Obtainium](https://img.shields.io/badge/Aggiungi%20a-Obtainium-1B5E20?logo=fdroid&logoColor=white)](https://apps.obtainium.imranr.dev/redirect?r=obtainium://add/https://github.com/gabrielecampisi/BauBook)

Il pulsante va toccato dal telefono: apre Obtainium con il repository già compilato, basta confermare.
Se l'app non è installata la pagina propone di scaricarla. In alternativa, dentro Obtainium:
**Aggiungi app** → `https://github.com/gabrielecampisi/BauBook`.

Nelle impostazioni dell'app conviene mettere come filtro APK
`BauBook-.*-(arm64-v8a|armeabi-v7a|x86_64)\.apk`, così non resta incerto tra l'APK universale e
quello della tua architettura.

## Privacy

- **Niente account, niente cloud**: i dati stanno nello storage dell'app; l'unica connessione è
  quella al provider AI scelto, e solo quando usi l'assistente.
- Le **chiavi API** stanno in `flutter_secure_storage` e sono esportabili solo nei backup manuali protetti da password.
- Il backup contiene dati personali e foto del cane: trattalo come un documento personale.
- Nessuna analytics, nessun tracciamento, nessuna pubblicità.
- 
## Build da sorgente

Serve Flutter 3.50+ e l'Android SDK.

```bash
flutter pub get
flutter run                                                        # debug su dispositivo
flutter build apk --release --no-tree-shake-icons
flutter build apk --release --split-per-abi --no-tree-shake-icons
```

`--no-tree-shake-icons` è necessario con le versioni di Flutter/AGP usate qui: senza, l'APK di
release può perdere le icone.

In alternativa `build_and_install.bat` (Windows) compila e installa con `adb install -r`, mantenendo
i dati dell'app.

## Struttura del progetto

```
lib/
  main.dart                 avvio, lingua, tema
  store.dart                stato, persistenza, backup/ripristino, notifiche
  models.dart               Dog, Entry, UsefulContact, tipi di voce
  utils.dart                date localizzate, ricorrenze, ICS
  gemini_service.dart       assistente AI, provider e fallback dei modelli
  ai_backup.dart            cifratura: backup con password, chiavi API
  l10n.dart                 accesso ai cataloghi generati e lingua attiva
  l10n/app_*.arb            cataloghi it/en/fr/es/de (gen_l10n)
  notifications.dart        promemoria locali
  pdf_export.dart           libretto PDF
  changelog.dart            versione e note di rilascio
  screens/
    dog_list_screen.dart    home: animali (cani/gatti), scadenze, azioni rapide
    wizard_screen.dart      wizard di primo avvio
    useful_contacts_screen.dart  contatti utili
    dog_detail_screen.dart  scheda del cane, storico, terapie, allegati
    dog_form_screen.dart    anagrafica
    assistant_screen.dart   assistente AI e conferma delle proposte
    ai_models_screen.dart   modelli per provider
    backup_screen.dart      backup e ripristino
    expenses_screen.dart    spese per anno
    qr_screen.dart          QR di emergenza
    more_sheet.dart         pannello utilità, QR per condividere l'app, contatti utili
```


## Sostieni il progetto

Se BauBook ti è utile puoi offrirmi un caffè:
[paypal.me/gabrielecampisi74](https://www.paypal.me/gabrielecampisi74) — oppure lascia una stella a
questo repository. 🐾

## Licenza

BauBook è un software **proprietario**: tutti i diritti riservati. Il codice, la grafica, il nome e il
logo sono di proprietà dell'autore. Non è consentito copiare, modificare o ridistribuire il codice
senza un permesso scritto.

Copyright © 2026 Gabriele Campisi — testo completo della licenza in [LICENSE](LICENSE).


### Traduzioni

I cataloghi ufficiali sono in `lib/l10n/app_{it,en,fr,es,de}.arb`.
Per nuove stringhe usa una chiave semantica stabile (non il testo italiano)
e aggiungi la traduzione in tutte e sei le lingue. Non rinominare una
chiave quando cambia il testo. Usa i metadati ICU per parametri, plurali e date.
Non modificare a mano i file Dart generati. Le associazioni legacy servono
solo per etichette dinamiche e valori predefiniti già salvati; non tradurre
nomi, note, razze o altri testi liberi.

```sh
flutter gen-l10n
flutter test test/translations_audit_test.dart
```

Il test verifica anche la parità delle chiavi e il report dei messaggi mancanti.
