# F6 — Collaudo integrato Android e staging (19 dicembre 2026)

## Risultato verificato

- Backend Node 22: **111/111 test passati**. Nuovo scenario integrato attraverso router HTTP, gateway, SQLite/D1 e Durable Object simulati, senza provider esterni né dati personali.
- Scenario: schema 0016; tre account/quattro sessioni indipendenti; ricevuta sandbox associata al proprietario; inviti e Plus derivato; dispositivi; draft privato/pubblicazione atomica; membri in lettura/modifica e ospiti in sola lettura; snapshot; push idempotente, delta e delta vuoto; conflitto; audit; revoca selettiva; file sintetico 600 KB in più chunk con SHA-256; ACK indipendenti e liberazione quota; impossibilità di riattivare ricevuta revocata; cancellazione dell'account e chiusura famiglia; ricevuta di cancellazione idempotente.
- Workerd: PASS test isolamento profili F6 e regression provider fetch. Il test profili usa binding fittizi, non un D1 remoto.
- Bundling esbuild dei tre entrypoint: PASS. Preflight produzione spento: PASS; template staging passato deliberatamente come produzione: rifiutato.
- Wrangler con D1 locale e ADB non eseguiti con successo: apertura socket localhost negata (EPERM) in questo ambiente. Nessun dispositivo Android collaudato in questa fase, nessuna migrazione remota, deploy o acquisto.

## Ambienti isolati

1. **Sintetico locale:** `wrangler.f6.integrated.local.toml`, DB in `.wrangler/f6-integrated`, nessun provider esterno. Chiave fittizia valida esclusivamente su HTTP loopback; mai pubblicare la configurazione locale.
2. **Sintetico remoto opzionale:** `wrangler.f6.integrated.staging.example.toml`, D1 e DO separati, secret casuale di 32 byte in hex; massimo due scenari/giorno, 150 chiamate/run e 15 minuti. Una chiamata API per richiesta Worker, per contenere le query D1 per esecuzione. Il driver usa account sintetici distinti e tenta la cancellazione a fine scenario; se la pulizia fallisce restituisce errore. Restano tombstone e metadati pseudonimi nel DB dedicato; un'interruzione del client può lasciare fixture da ripulire. Non usare dati o credenziali reali.
3. **Android reale staging:** `wrangler.f6.android.staging.example.toml`, D1 e DO propri, whitelist server-side di subject Google verificati (1–12), login Google reale e verifica delle sole ricevute Google Play sandbox. Apple disabilitato. Non riusare i DB F36/F42 o di produzione. Tutti i flag backend inizialmente disattivati.
4. **Produzione:** entrypoint e configurazione separati; test/staging flag rifiutati. Nessun flag produzione attivato.

## Comandi locali (nessuna risorsa remota)

```sh
cd ~/Documents/BauBook/backend/cloudflare
npm test
npm run f6:runtime:test
npm run f6:integrated:migrate
npm run f6:integrated:dev
```

In un secondo terminale, con Wrangler in ascolto:

```sh
cd ~/Documents/BauBook/backend/cloudflare
npm run f6:integrated:smoke
```

Atteso: JSON `ok:true`. Non equivale a test Google/Play/Drive reali. Lo smoke HTTP non usa il refresh RTDN diretto del test Node.

## Checklist staging Android reale (solo dopo consenso al deploy)

1. Verificare piano Cloudflare Free, disponibilità quota e che non siano richiesti upgrade. Creare un nuovo D1 dedicato e configurare una copia locale del TOML Android; applicare migrazioni 0001–0016 (tutte quelle presenti). Non usare gli ambienti esistenti.
2. Creare/configurare client Google OAuth Web di test con redirect esatto `https://<worker>/v1/auth/google/callback`. Limitare utenti nella Console Google; impostare sul Worker `GOOGLE_LOGIN_CLIENT_ID`, `GOOGLE_LOGIN_CLIENT_SECRET`, `GOOGLE_LOGIN_REDIRECT_URI`, `GOOGLE_LOGIN_VAULT_KEY` e `F6_TEST_SUBJECTS` (subject numerici verificati, non indirizzi email). Secret mai nel repo o nell'app.
3. Abilitare in sequenza API, Google login, sync e archivio. Verificare login consentito e rifiuto di account diversi. Per il test commerciale serviranno prodotto Family annuale, account license tester, servizio Google Play autorizzato alla verifica ricevute (`GOOGLE_PLAY_PACKAGE_NAME` = `it.baubook.app`, `GOOGLE_PLAY_SERVICE_ACCOUNT_EMAIL`, `GOOGLE_PLAY_PRIVATE_KEY`). Gate subscription solo dopo configurazione. Il Worker di test rifiuta acquisti non sandbox; questo non impedisce un eventuale addebito lato store se account o prodotto sono configurati male: non iniziare l'acquisto senza schermata di pagamento test.
4. Copiare `family-build.f6.android.example.json` in `family-build.f6.android.local.json` e sostituire l'origin con quello del Worker F6. Build soltanto su dispositivo/emulatore/profilo Android dedicato con archivio sintetico; l'applicationId resta quello esistente per il test Play, quindi NON installare sopra l'app personale né cancellarne i dati. Per Play seguire il canale di test autorizzato e la firma richiesta.
5. Con due account e almeno due dispositivi test: invito, Plus, pubblicazione animale fittizio, modifica da membro, sincronizzazione automaticamente in foreground, conflitto offline, revoca, uscita e log admin; aggiungere terzo dispositivo per ACK indipendente, testare allegato senza Drive e scadenza. Verificare riavvio e logout/login.
6. Drive: separato client OAuth test e cartella sintetica, `DRIVE_CLIENT_ID`, `DRIVE_CLIENT_SECRET`, `DRIVE_VAULT_KEY`, `DRIVE_REDIRECT_URI`, flag server `FAMILY_DRIVE_ENABLED` e app `FAMILY_DRIVE_EXPERIMENTAL` solo dopo configurazione. Verificare download nuovo dispositivo, revoca e fallback. Nessuna autorizzazione all'intero Drive.
7. Controllare metriche reali Free, retention/compattazione con trigger configurato, RTDN e scadenze sandbox. Disabilitare i gate e rimuovere soltanto risorse/fixture test al termine.
8. iOS: Apple login e firma transazioni predisposti, non verificati con provider; rimane un percorso separato. Prima del rilascio, informativa definitiva, verifica acquisti reali, rollback, build e approvazione pubblicazione.

**Nota:** i limiti Cloudflare possono cambiare; verificare https://developers.cloudflare.com/d1/platform/limits/ e https://developers.cloudflare.com/workers/platform/limits/ prima del collaudo remoto. Nessun servizio a pagamento autorizzato.

## Revisione codice

- Profilo esplicitamente separato nelle entrypoint e nel preflight. Whitelist basata sul subject restituito dal verificatore OIDC, non su dati dichiarati dal client; ricontrollo sulle sessioni, con eccezione logout/cancellazione del proprio account.
- Errori D1 non mascherati come sessioni scadute: passaggio per il mapper API già usato.
- Chiave pubblica di laboratorio inutilizzabile su HTTPS; configurazione reale tramite secret; budget e scadenza delle run. La configurazione Android è fail-closed con flag falsi e UUID placeholder.
- La simulazione non sostituisce la verifica dei limiti e dei servizi reali. Il codice non introduce dipendenze, non modifica il package Android e non cambia i dati personali.

## 19 dicembre — Google Play: alternativa OAuth per collaudo temporaneo

Il piano `baubook_family/annual` è attivo in Italia a 5,99 € annui. Il service
account dedicato è attivo in Play Console, con permessi limitati a BauBook.
La creazione della chiave è stata rifiutata da
`iam.disableServiceAccountKeyCreation`, ereditata dal progetto padre; nessuna
policy è stata cambiata. Il Worker remoto resta login-only.

Il backend ora accetta una seconda modalità **solo nello staging Android**:
client OAuth desktop separato, consenso offline e refresh token di un account
Google dedicato non amministratore, autorizzato alla sola app BauBook.
Non utilizzare l'account proprietario di Play, i client login/Drive, o le
credenziali degli utenti Family. Il token è un segreto server-side revocabile.
Non inserire il JSON nel repository, nei log o nei dart-define.

1. Abilitare Google Play Android Developer API nel progetto di test e invitare
   l'account Google separato in Play Console (permessi relativi alla sola app,
   non amministratore). Aggiungerlo agli utenti di test OAuth. Gli account che
   acquistano devono essere license tester; non è lo stesso ruolo dell'account
   che verifica le ricevute.
2. Creare un nuovo client OAuth di tipo **App desktop** nel progetto di test.
   Richiedere solo `https://www.googleapis.com/auth/androidpublisher`. Scaricare
   il client JSON fuori dal repository.
3. Dal terminale locale (Node 22), eseguire:

   ```sh
   cd ~/Documents/BauBook/backend/cloudflare
   npm run f6:play:oauth-consent -- "$HOME/Downloads/baubook-play-oauth-client.json" "$HOME/Downloads/baubook-play-oauth-staging.json"
   ```

   Il browser richiede il consenso al solo account separato. Callback loopback
   con PKCE e state; verifica refresh e piano reale in sola lettura prima di
   salvare il file con permessi 0600. Nessun acquisto.
4. Dopo verifica license tester e autorizzazione al deploy staging:

   ```sh
   npm run f6:android:play -- --oauth "$HOME/Downloads/baubook-play-oauth-staging.json" --apply --license-testers-confirmed
   ```

   Caricamento esclusivamente nei secret del Worker staging, con verifica
   annuale e sandbox. Non mescolare modalità service account e OAuth. Se il
   token di test scade, ripetere il consenso con un nuovo file e usare lo stesso
   comando aggiungendo `--rotate-oauth` per sostituire i secret esistenti.
   Revocare il consenso al termine delle prove.
5. Con consenso OAuth esterno in modalità Testing, Google può far scadere il
   refresh token dopo sette giorni. Questo percorso non costituisce una
   soluzione S2S di produzione e il Worker produzione lo rifiuta. Per il
   rilascio serve un'autenticazione service account autorizzata o federazione
   delle identità verificata end-to-end, senza servizi a pagamento.

Riferimenti: https://developers.google.com/android-publisher/getting_started ;
https://developers.google.com/identity/protocols/oauth2/native-app ;
https://developers.google.com/identity/protocols/oauth2#expiration .
