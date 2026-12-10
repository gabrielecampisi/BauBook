# Pubblicazione su Google Play — cosa fare, in ordine

Tutto quello che si poteva preparare è pronto. Restano i passi che solo tu puoi fare,
perché servono il tuo account Google, il pagamento e la tua identità.

---

## 1. File pronti

| Cosa | Dove |
| --- | --- |
| Testi della scheda (italiano e inglese) | `docs/store/play_store.md` |
| Testi in tutte e 5 le lingue + note di rilascio | `docs/store/play_store_tutte_le_lingue.md` |
| Icona 512 × 512 | `docs/store/icon-512.png` |
| Grafica in evidenza 1024 × 500 (con il logo ufficiale) | `docs/store/feature-graphic-1024x500.png` |
| Logo ufficiale | `docs/store/logo-baubook.png` |
| Screenshot telefono, 6 immagini 1080 × 2160 | `docs/store/screenshots/` |
| Chiave di firma | `android/keystore/baubook-release.jks` |
| Password della chiave | `android/key.properties` |
| App bundle firmato | `build/app/outputs/bundle/release/app-release.aab` |

I due file della chiave sono già esclusi da Git (`*.jks` e `key.properties` in `.gitignore`).

## 2. Prima di tutto: salva la chiave

La chiave di firma identifica BauBook sul Play Store. Se la perdi, non puoi più
pubblicare aggiornamenti per questa app.

1. Copia `android/keystore/baubook-release.jks` in un posto sicuro, fuori dal progetto
   (per esempio un disco esterno o un gestore di password con file).
2. Copia anche `android/key.properties`: contiene le password.
3. Non mandare i due file per email o chat e non caricarli su GitHub.

Se vuoi usare una password tua, rigenera la chiave adesso (prima della prima pubblicazione):

```bash
cd android
keytool -genkeypair -v -keystore keystore/baubook-release.jks -alias baubook \
  -keyalg RSA -keysize 2048 -validity 10000
```

## 3. Creare l'account Play Developer

1. Vai su <https://play.google.com/console> e accedi con il tuo account Google.
2. Paga la quota una tantum di 25 USD.
3. Compila la verifica dell'identità (documento e indirizzo). Può richiedere 1–2 giorni.
4. Compila il profilo dello sviluppatore: nome pubblico "BauBook" o il tuo nome.

## 4. Creare l'app nella Console

1. **Crea app**: nome "BauBook – Libretto sanitario", lingua predefinita Italiano,
   tipo App, gratis.
2. **Scheda dello store** → copia i campi da `docs/store/play_store.md`.
3. Carica l'icona, la grafica in evidenza e i 6 screenshot da `docs/store/screenshots/`.
4. **Privacy policy**: l'indirizzo da mettere nella Console è
   **https://gabrielecampisi.github.io/BauBook/privacy/**
   La pagina è `docs/privacy/index.html` e GitHub Pages la pubblica dalla cartella `docs` di
   `main`: dopo una modifica serve commit e push.
   Email in pagina: `baubook@outlook.com`. La stessa email va nel campo assistenza della Console.

## 5. Moduli obbligatori

- **Sicurezza dei dati**: usa le risposte della sezione 6 di `play_store.md`.
- **Classificazione dei contenuti**: rispondi "No" a tutte le domande su violenza, sesso,
  droghe, gioco d'azzardo. Risultato atteso: 3+ anni.
- **Pubblico di riferimento**: 18+ oppure "Tutti", nessuna app per bambini.
- **Annunci**: no.
- **Accesso all'app**: nessun account richiesto. Nelle note scrivi che l'assistente AI è
  facoltativo e usa la chiave API dell'utente.
- **Autorizzazioni**: l'app chiede notifiche e accesso a foto e file solo quando servono.
  Spiega che le foto restano sul telefono.

## 6. Caricare l'app e provarla

1. **Test interno** → **Crea nuova versione** → carica
   `build/app/outputs/bundle/release/app-release.aab`.
2. Aggiungi le note di rilascio prese da `lib/changelog.dart`.
3. Aggiungi te stesso come tester e installa l'app dal link di test: controlla notifiche,
   PDF, QR e assistente sul telefono vero.
4. Gli account Play personali nuovi devono tenere una versione di test con almeno
   **12 tester per 14 giorni** prima di poter pubblicare in produzione.
5. Quando il test è finito, **Promuovi in produzione** e invia per la revisione
   (di solito 1–3 giorni).

## 6b. Caricare dalla riga di comando (facoltativo)

Se vuoi che il caricamento lo faccia l'assistente, serve una sola cosa: la chiave
dell'account di servizio.

1. Su <https://console.cloud.google.com> crea un progetto e attiva
   **Google Play Android Developer API**.
2. Crea un **account di servizio** e una **chiave JSON**. Scarica il file.
3. Nel Play Console: **Utenti e autorizzazioni** → **Invita nuovi utenti** → metti l'email
   dell'account di servizio (finisce con `.iam.gserviceaccount.com`) → permessi
   **Gestisci l'app** e **Rilascia sulle tracce** per BauBook.
4. Salva il JSON fuori dal progetto, per esempio `~/chiavi/baubook-play.json`.

Poi:

```bash
python3 -m venv tools/.venv
tools/.venv/bin/pip install google-api-python-client google-auth

export PLAY_SERVICE_ACCOUNT_JSON=~/chiavi/baubook-play.json

tools/.venv/bin/python tools/play_upload.py --list-tracks          # nomi delle tracce
tools/.venv/bin/python tools/play_upload.py --track beta --status draft
```

Le note di rilascio stanno in `docs/store/release_notes/<versione>/<lingua>.txt`
(lingue: `it-IT`, `en-US`, `fr-FR`, `es-ES`, `de-DE`).
Con `--status draft` la versione resta bozza: la controlli e premi **Avvia pubblicazione**.
Con `--status inProgress` parte subito la revisione.

## 7. Dopo la pubblicazione

- Aggiorna il README: sostituisci "L'app non è sul Play Store" con il link alla scheda.
- Ogni nuova versione: alza `version: x.y.z+N` in `pubspec.yaml`, poi
  `flutter build appbundle --release --no-tree-shake-icons`.

## 8. Comandi utili

```bash
# App bundle firmato per il Play Store
.tooling/flutter/bin/flutter build appbundle --release --no-tree-shake-icons

# Controlla la firma dell'AAB (deve dire CN=BauBook)
keytool -printcert -jarfile build/app/outputs/bundle/release/app-release.aab
```
