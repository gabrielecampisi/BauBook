# F6/F7 — Chiusura del percorso Android (iOS rinviato)

## Decisione di ambito

Il rilascio Family iniziale è Android-only. Login Apple e checkout iOS restano disattivati; il codice esistente non viene eliminato. La verifica Apple non blocca Android. Si mantengono prezzo 5,99 € annui, 6 membri, Plus per tutti, condivisione selettiva e solo servizi gratuiti.

## Preparazione automatizzata dello staging

Nuovo comando `f6:cloud:prepare`. La modalità predefinita è un piano senza scritture, connessioni o deploy. La modalità operativa richiede i flag espliciti `--apply --free-confirmed`, l'ID dell'account e il sottodominio Workers già esistente. Prima dell'esecuzione verificare il piano Free nel dashboard; il flag attesta questa verifica umana, non la sostituisce.

```sh
cd ~/Documents/BauBook/backend/cloudflare
npm run f6:cloud:prepare -- --account <ACCOUNT_ID> --subdomain <SUBDOMAIN>
# Solo dopo conferma del piano Free e consenso al test remoto:
npm run f6:cloud:prepare -- --account <ACCOUNT_ID> --subdomain <SUBDOMAIN> --apply --free-confirmed
```

La procedura:
- genera un suffisso casuale locale persistito in `.wrangler/f6-cloud/identity.json`, legato all'account e al sottodominio forniti;
- crea esclusivamente il D1 sintetico e il D1 Android dedicati al suffisso (hint geografico Western Europe, non garanzia di residenza);
- applica tutte le migrazioni presenti, senza modificare i DB F36, F42 o produzione;
- pubblica il Worker sintetico, installa un secret casuale tramite stdin, verifica che senza secret restituisca 404 e lancia il test remoto;
- soltanto se il test ha successo, pubblica il Worker Android con tutti i gate ancora spenti e verifica che la route login non sia attiva;
- restituisce gli URL e i callback Google Login/Drive esatti del nuovo ambiente. Nessun acquisto e nessun dato BauBook reale.

Configurazioni generate `wrangler.f6.cloud.*.toml` escluse da Git. Nessun segreto stampato o scritto nel repository. La procedura può ripartire dopo un errore, riusando soltanto i nomi del suffisso creato localmente; rifiuta configurazioni modificate e non elimina risorse. Se lo smoke consuma il budget giornaliero, riprovare il giorno successivo. Non rilanciarla dopo che Android staging è stato attivato: il template viene volutamente distribuito con i gate spenti. Prima di attivare Android bisogna configurare il nuovo client OAuth Web con il callback restituito, i subject dei tester ammessi e le credenziali Google Play di test. Non riusare i secret di produzione. La procedura non può creare automaticamente il consenso Google o i prodotti Play.

## Collaudo e rilascio Android

- Test reali Google Login e sessioni indipendenti; Play `baubook_family` sandbox; dati sintetici su dispositivo/profilo separato; test di sincronizzazione automatica, conflitti, revoche e audit; Drive con cartella sintetica, fallback senza Drive e ACK/TTL. Misurare il consumo Cloudflare Free. Non installare sopra l'app personale.
- Prima della produzione: informativa pubblica e Data safety, RTDN e manutenzione, test regressione Flutter, configurazione vera, versione e build AAB firmata. Nessun iOS richiesto.
- Il preflight `tools/family-release-preflight.py --release` rifiuta gate Apple, D1 non validi, nomi risorsa di test/staging, origin placeholder o Worker diverso, e richiede anche UI allegati e audit. Rimane offline: non attesta credenziali, fatturazione, DNS o autorizzazioni Play.
- Comando regressione preflight: `PYTHONDONTWRITEBYTECODE=1 python3 tools/test-family-release-preflight.py`.

## Verifiche e blocchi osservati

- Node **113/113 PASS**, inclusi i nuovi test del generatore F6.
- Il test sintetico misura **23 statement D1** nella richiesta più onerosa (cancellazione account), con margine per i controlli addizionali simulati. Non è un benchmark su Cloudflare.
- Preflight Android: **4/4 PASS**.
- Modalità plan-only: PASS, nessuna connessione o creazione.
- Wrangler whoami: token scaduto, refresh impossibile per mancata raggiungibilità del server Cloudflare; credenziali lasciate invariate. Impossibile eseguire il setup remoto da questo ambiente.
- Flutter CLI: scrittura cache/lock SDK negata. L'analisi Dart diretta, ripetuta con HOME temporanea per evitare scritture telemetriche fuori sandbox, è terminata con exit 0 e cinque info preesistenti fuori Family. Test Flutter e build AAB non effettuati.
- Nessun deploy, modifica store, commit, cambio piano o acquisto effettuato.

## Revisione codice

Setup esplicitamente opt-in; configurazioni e account isolati, nomi casuali e UUID validati, stdin per secret, niente auto-provisioning di servizi a pagamento. Controllo origin e gate Android prima di release. Test di configurazione e plan-only senza rete; il percorso remoto resta da eseguire e non è ancora verificato contro l'API Cloudflare reale.

## Esito Cloudflare remoto comunicato dal proprietario

Il comando `f6:cloud:prepare` ha restituito `ok:true`: migrazione D1 fino a 0016, 16 check dello scenario sintetico remoto, creazione/migrazione D1 Android e deploy con `androidEnabled:false`. Il suffisso F6 locale è `7d69dbe6f15c`. Non rilanciare il comando di preparazione, perché riapplicherebbe la configurazione backend spenta.

### Step successivo: login Google Android

In Google Auth Platform, aggiungere al client Web OAuth di test (non client Android e non produzione) il callback stampato dalla procedura; aggiornare il JSON Web locale. Non condividere il JSON o il client secret in chat. Nuovo comando:

```sh
cd ~/Documents/BauBook/backend/cloudflare
npm run f6:android:login -- --google "$HOME/Downloads/baubook-family-f6-oauth.json" --reuse-f42-testers --apply
```

Il flag `--reuse-f42-testers` legge soltanto i subject Google numerici dal DB di test precedente, senza copiarne dati, sessioni o account. Alternativa esplicita: `--subjects-file` con un file JSON locale contenente un array di subject Google verificati (stringhe). Il comando verifica il callback esatto, configura secret senza mostrarli, genera un TOML separato con soli gate API e Google login, verifica avvio/annullamento OAuth e genera i define Flutter login-only. Non ruota chiavi già presenti; usare `--resume` esclusivamente dopo un precedente upload completo fallito in fase di deploy/verifica e con gli stessi parametri. La modalità senza `--apply` esegue soltanto controlli locali. Il test di accesso Google reale richiede ancora l'autorizzazione del tester. Acquisti, archivio, sync, Drive e Apple restano disattivati; la build login-only non va installata sopra l'app personale né utilizzata per effettuare acquisti.

### Esito login-only remoto e test OIDC reale

Il proprietario ha comunicato `ok:true` per l'attivazione, whitelist di due tester, deploy del Worker login-only e start/cancel OAuth. Store, Drive, sync e Apple restano disattivati. Nuovo comando `npm run f6:android:login-smoke` (eseguire dalla directory backend/cloudflare) per autorizzare il primo tester due volte, verificare la revoca di una sola sessione, autenticare il secondo tester e chiudere tutte le sessioni create. Non usa secret, non stampa token o identificativi, non effettua acquisti, non cancella account. I test automatizzati locali verificano origin staging e URL OAuth esatto; il consenso Google reale deve essere effettuato dal proprietario.

### Rinomina sottodominio Workers

Il proprietario ha comunicato il passaggio a `baubook.workers.dev` dopo il superamento del login reale (tutti e sei i check passati). La migrazione conserva nomi Worker, D1, DO, chiavi e whitelist. Nuovo comando `npm run f6:android:domain -- --subdomain baubook --apply`; senza `--apply` è un piano offline. Verifica il Worker rinominato, modifica esclusivamente il secret del callback Google, verifica start/cancel, quindi aggiorna origin Flutter e stato F6 locale. Prima aggiungere il nuovo callback al client OAuth Web F6; non scaricare un nuovo JSON né ruotare secret. Dopo il nuovo login reale rimuovere i callback del vecchio sottodominio non più posseduto. I riferimenti eseguibili legacy F42 sono aggiornati localmente; il Worker F42 remoto non è stato ridistribuito e non è più necessario al percorso F6. Le URL storiche nei documenti delle fasi precedenti sono solo storico. Non rilanciare `f6:cloud:prepare`.

### Preparazione Play

Il nuovo sottodominio è recepito nello stato e nei define F6 locali. Aggiunto gate app esplicito `BAUBOOK_FAMILY_STORE`: login-only non mostra il checkout e non avvia il listener Family Play. Checkout seleziona esclusivamente prodotto `baubook_family`, base plan `annual`, rinnovo P1Y senza offerte/sconti/installment. Richiede stato server valido. Nuovo comando `f6:android:play` con file service account Google Play e conferma license tester; verifica token e legge il prodotto dal provider, richiede unico piano attivo annuale e prezzo Italia 5,99 €, carica secret lato server e attiva esclusivamente lo staging sandbox con sync/archive. Non crea prodotti o acquista. Senza apply verifica solo input locali. Per test reali usare dispositivo/profilo separato e solo metodo di pagamento test; il server sandbox rifiuta ricevute di produzione ma questo non può prevenire un addebito lato store erroneamente configurato. RTDN, Drive e Apple restano disattivati. Wizard di configurazione obbligatorio per il rilascio: F7_WIZARD_CONFIGURAZIONE_FAMILY.md.

## Attivazione controllata Drive F6

Il backend Drive è già stato testato localmente con Google reale. Per l'ambiente Android remoto serve un client OAuth Google di tipo Web con redirect autorizzato:

`https://baubook-family-f6-android-staging-7d69dbe6f15c.baubook.workers.dev/v1/drive/callback`

Usare il progetto Google di test, con scope `drive.file` e account tester già autorizzati. Non usare il JSON OAuth del client Desktop né il refresh token Play. Salvare il JSON Web separatamente fuori dal repository, ad esempio in Downloads. Prima eseguire il piano (nessun cambiamento):

```sh
cd ~/Documents/BauBook/backend/cloudflare
npm run f6:android:drive -- --google "$HOME/Downloads/baubook-family-f6-drive-oauth.json"
```

Dopo approvazione esplicita, mantenendo il piano gratuito e i tester:

```sh
npm run f6:android:drive -- --google "$HOME/Downloads/baubook-family-f6-drive-oauth.json" --apply --free-confirmed
```

Lo script valida origin, redirect e configurazione Play, richiede segreti login/Play completi, carica quattro secret Drive (inclusa una chiave vault casuale) e attiva soltanto il flag Drive sul Worker di test esistente. Su errore dopo l'upload completo e prima del deploy, usare lo stesso JSON con `--resume` in aggiunta alle opzioni apply; la chiave vault esistente non viene rigenerata lato server né sostituita. In caso di secret parziali, si ferma e richiede diagnosi, non sovrascrive. Nessun acquisto, R2 o nuovo database. Non riapplicare poi la configurazione login-only o Play precedente perché spegnerebbe Drive. Il deploy e i gate remoti restano da verificare. Test Android: collegare il Drive del proprietario sintetico dal wizard, verificare stato connesso, caricare un file di test e successivamente verificarne il recupero su secondo dispositivo, revocare il consenso solo dopo il collaudo dei dati temporanei.
