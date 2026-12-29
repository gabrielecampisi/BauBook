# Pubblicazione su Google Play — cosa fare, in ordine

> Per la versione Family, le istruzioni su account, privacy, Data safety, accesso revisore e build di questo documento storico non sono più sufficienti. Usare la [checklist Android Family aggiornata](../family/F7_ANDROID_RELEASE_CHECKLIST_2026-12-22.md) prima del rilascio.

Tutto quello che si poteva preparare è pronto. Restano i passi che solo tu puoi fare,
perché servono il tuo account Google, il pagamento e la tua identità.

---

## 1. File pronti

| Cosa | Dove |
| --- | --- |
| Testi della scheda (italiano e inglese) | `docs/store/play_store.md` |
| Testi in tutte e 6 le lingue + note di rilascio | `docs/store/play_store_tutte_le_lingue.md` |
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
   **https://baubook-family.baubook.workers.dev/privacy/**
   La pagina sorgente è `docs/privacy/index.html`; il sito viene copiato e pubblicato sul
   Worker con `npm run f7:public-site -- --write` (vedi la checklist Family).
   Email in pagina: `baubook@outlook.com`. La stessa email va nel campo assistenza della Console.

## 5. Moduli obbligatori

- **Sicurezza dei dati**: usa le risposte aggiornate della sezione 6 di `play_store.md` (raccolta dati solo con Family o assistente AI facoltativi).
- **Classificazione dei contenuti**: rispondi "No" a tutte le domande su violenza, sesso,
  droghe, gioco d'azzardo. Risultato atteso: 3+ anni.
- **Pubblico di riferimento**: 18+ oppure "Tutti", nessuna app per bambini.
- **Annunci**: no.
- **Accesso all'app**: le funzioni locali non richiedono un account. BauBook Family richiede
  l'accesso Google e un abbonamento attivo; indica un account di revisione dedicato. L'assistente
  AI è facoltativo e usa la chiave API dell'utente.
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
dell'account di servizio. Lo fai con lo stesso account Google che possiede
BauBook sul Play Console.

### Parte A — Google Cloud (una volta sola)

1. Vai su <https://console.cloud.google.com> e crea un progetto dal selettore in alto:
   **Nuovo progetto** → nome `BauBook Play` → **Crea**. Aspetta che il progetto sia
   selezionato.
2. Attiva l'API dalla pagina diretta:
   <https://console.cloud.google.com/apis/library/androidpublisher.googleapis.com> →
   pulsante **Abilita** (se vedi **Gestisci**, l'API è già attiva).
   La vecchia pagina **Accesso API** del Play Console non serve più: Google ha tolto
   l'obbligo di collegare il progetto Cloud all'account sviluppatore.
3. Menu ☰ → **IAM e amministrazione** → **Account di servizio** → **Crea account di servizio**.
   Nome: `baubook-play`. Salta i ruoli (i permessi si danno nel Play Console) → **Fine**.
4. Apri l'account appena creato → scheda **Chiavi** → **Aggiungi chiave** →
   **Crea nuova chiave** → **JSON** → **Crea**. Il file si scarica da solo.
5. Apri il JSON con un editor di testo e copia il valore di `client_email`:
   è l'email dell'account di servizio, finisce con `.iam.gserviceaccount.com`.
6. Sposta il JSON fuori dal progetto, per esempio in `~/chiavi/baubook-play.json`.
   È l'unica copia della chiave privata: se la perdi, creane un'altra.

### Parte A-bis — Se compare "Creazione di chiavi del service account disabilitata"

Questo errore non viene dal Play Store. Il tuo account Google è dentro un'organizzazione
(Workspace) e un'amministratrice o un amministratore ha messo la policy
`iam.disableServiceAccountKeyCreation`, che blocca le chiavi degli account di servizio.
Tutti i progetti creati con quell'account restano dentro l'organizzazione, quindi non basta
cambiare progetto.

Soluzione più rapida: crea l'account di servizio con un **account Google personale**
(per esempio una Gmail `@gmail.com` che non appartiene all'azienda).

1. Apri una finestra in incognito su <https://console.cloud.google.com> e accedi con
   l'account personale.
2. Accetta i termini, poi crea il progetto `BauBook Play`.
3. Fai la Parte A (passi 2-6) con quell'account. La chiave JSON si scarica senza errori.
4. Fai la Parte B dal Play Console, con l'account che possiede BauBook: invita l'email
   dell'account di servizio. L'email è indipendente dall'organizzazione, quindi va bene.

Alternative se devi restare nell'organizzazione:

- Chiedi all'amministratore dell'organizzazione di esentare il progetto dalla policy
  (ruolo `roles/orgpolicy.policyAdmin`).
- Oppure carica l'AAB a mano: **Test chiuso** → **Crea nuova versione** → trascina
  `build/app/outputs/bundle/release/app-release.aab`.

### Parte A-ter — Accesso utente (OAuth), se le chiavi restano bloccate

Se non puoi creare né usare un account Google fuori dall'organizzazione, usa il tuo
accesso utente al posto della chiave. Anche Google prevede questo modo: la documentazione
lo chiama **OAuth client** e le azioni restano limitate ai permessi che hai nel Play Console.

1. Nello stesso progetto Cloud, apri
   <https://console.cloud.google.com/apis/credentials/consent> e configura la
   **schermata di consenso**: tipo **Esterno** → nome app `BauBook` → email di assistenza →
   **Salva**. In **Pubblico** (o **Utenti di test**) aggiungi la tua email.
2. Apri <https://console.cloud.google.com/apis/credentials> → **Crea credenziali** →
   **ID client OAuth** → tipo applicazione **Applicazione desktop** → nome `BauBook` → **Crea**.
3. Scarica il JSON del client (**Scarica JSON**) e salvalo in `~/chiavi/baubook-oauth.json`.
4. Esegui il login (una volta sola, apre il browser e chiedi il permesso):

```bash
export PLAY_OAUTH_CLIENT_JSON=~/chiavi/baubook-oauth.json
tools/.venv/bin/python tools/play_upload.py --login
```

Il token resta in `~/.config/baubook/play_token.json`, fuori dal progetto. Dopo il primo
login i comandi funzionano senza variabili d'ambiente.

Errori frequenti al login:

- **"Accesso bloccato: l'app ... non ha completato la procedura di verifica di Google"**.
  La schermata di consenso è di tipo **Esterno** in stato **Testing** e l'account che usi
  nel browser non è nella lista. Tre modi per risolvere, in ordine di preferenza:
  1. **Modalità personale**: <https://console.cloud.google.com/auth/overview/personal> →
     scegli **Personale**. Vale solo per te, non richiede verifica, non mostra avvisi e il
     token non scade ogni 7 giorni. Va scelta su un progetto senza altre configurazioni
     OAuth: se il progetto ha già il client, creane uno nuovo e ripeti il passo 1 e 2.
  2. **Utenti di test**: <https://console.cloud.google.com/auth/audience> →
     **Utenti di test** → **Aggiungi utenti** → la stessa email che scegli nel browser →
     **Salva**. Poi rilancia `--login` e premi **Avanzate** → **Vai a BauBook (non sicuro)**.
  3. **Tipo Interno**, se il progetto sta in un'organizzazione Workspace: così tutte le
     email del dominio entrano senza verifica.
- **"Accesso negato" dopo la scelta dell'account**: l'account usato non è quello del
  Play Console, oppure l'amministratrice o l'amministratore dell'organizzazione blocca le
  app non verificate.

### Parte B — Play Console (una volta sola)

1. Vai su <https://play.google.com/console> → **Utenti e autorizzazioni** →
   **Invita nuovi utenti**.
2. Incolla l'email `client_email` copiata al passo A5.
3. Nell'elenco delle app scegli BauBook e spunta **Gestisci l'app** e
   **Rilascia sulle tracce** (le altre voci non servono).
4. **Invita utente**. Non serve che accetti: è un account di servizio.

### Parte C — Caricamento

L'ambiente Python è già pronto in `tools/.venv`. Se manca, ricrealo con:

```bash
python3 -m venv tools/.venv
tools/.venv/bin/pip install google-api-python-client google-auth google-auth-oauthlib
```

Poi:

```bash
export PLAY_SERVICE_ACCOUNT_JSON=~/chiavi/baubook-play.json

tools/.venv/bin/python tools/play_upload.py --list-tracks          # nomi delle tracce
tools/.venv/bin/python tools/play_upload.py --track beta --status draft
```

Usa come `--track` il nome della traccia di test chiuso che stampa `--list-tracks`
(di solito `alpha`, a volte `closed`).

Le note di rilascio si leggono da `changelog.md`: sezione `## Versione x.y.z`,
blocco ```text con le voci `<it-IT>`, `<en-US>`, `<fr-FR>`, `<es-ES>`, `<de-DE>`, `<pt-BR>`, `<pt-PT>`.
Ogni voce deve stare sotto 500 caratteri.
Con `--status draft` la versione resta bozza: la controlli e premi **Avvia pubblicazione**.
Con `--status inProgress` parte subito la revisione.

## 7. Dopo la pubblicazione

- Aggiorna il README: sostituisci "L'app non è sul Play Store" con il link alla scheda.
- Ogni nuova versione: alza `version: x.y.z+N` in `pubspec.yaml`, poi
  `flutter build appbundle --release --no-tree-shake-icons`.

## 7-bis. Pubblicazione completa con uno script

`./release.command` fa tutta la sequenza. Di default la versione resta la stessa e
cresce solo il codice build di 1 (oppure `--build 2030`); con `--patch`, `--minor`,
`--major` o `--version 1.2.3` alza anche la versione. Poi compila gli APK, l'App
Bundle e l'IPA, committa, fa il push, crea o aggiorna la release GitHub e carica
l'AAB sul Play Store. Alla fine chiede se spegnere il pc e, senza risposta per 5
minuti, lo spegne.

Prima di lanciarlo servono le note in `changelog.md` con l'intestazione
`## Versione x.y.z`: se mancano, lo script si ferma subito senza toccare nulla.
Opzioni: `--yes` (nessuna domanda sul commit), `--all` (nessuna domanda sugli step),
`--no-play`, `--track beta`, `--status draft`, `--no-shutdown`, `--dry-run` (mostra solo
la versione scelta).

All'avvio lo script mostra un menù con 7 step: versione, APK, App Bundle, iOS, commit e
push, release GitHub, Play Store. Si sceglie un numero e lo script fa **solo quello step**,
poi torna al menù: `f` per finire, `t` per fare tutti quelli che restano. Con `--all` fa
tutti gli step di seguito, senza menù.

## 8. Comandi utili

```bash
# App bundle firmato per il Play Store
.tooling/flutter/bin/flutter build appbundle --release --no-tree-shake-icons

# APK universale e split per ABI
.tooling/flutter/bin/flutter build apk --release --no-tree-shake-icons
.tooling/flutter/bin/flutter build apk --release --split-per-abi --no-tree-shake-icons

# Controlla la firma dell'AAB (deve dire CN=BauBook)
keytool -printcert -jarfile build/app/outputs/bundle/release/app-release.aab
```
