# BauBook Family — checklist Android finale, solo Free

## Risultati confermati
- Prezzo 5,99 EUR/anno, sei membri incluso amministratore, Plus derivato, permessi selettivi (membri lettura/modifica, ospiti sola lettura).
- Login reale Google; Play sandbox; invito, QR, prima pubblicazione, ricezione e sincronizzazione modifiche/cancellazioni su due telefoni. Allegato Drive aggiunto e ricevuto automaticamente, apribile (conferme utente).
- Cloudflare staging e Drive funzionanti. Non usare staging come produzione.
- iOS rinviato.

## Rinnovi senza Google Pub/Sub (scelta esplicita 22/12)
Pub/Sub offre 10 GiB/mese per account di fatturazione, poi addebita eccedenze: escluso. Fonti ufficiali: https://cloud.google.com/pubsub/pricing e https://developer.android.com/google/play/billing/getting-ready. Google Play Developer API: https://developers.google.com/android-publisher/quotas. Worker Free: https://developers.cloudflare.com/workers/platform/limits/.
- Migrazione additiva 0017. Token Play solo in vault AES-256-GCM, vincolato a owner, entitlement e hash, chiave segreta indipendente; diritto aggiornato soltanto in base al provider. Una verifica ordinaria autenticata dopo il deploy popola la coda per il vecchio acquisto; nessun acquisto nuovo necessario.
- Cron `*/5 * * * *`, al più 4 verifiche/ciclo (limite teorico 1.152/giorno, meno con latenza, timeout, arretrato e quote reali). Produzione tenta ogni 24h o a scadenza imminente; staging ogni 5 min. Non è real-time, i rinnovi/revoche possono arrivare in ritardo. Nessuna estensione presunta dei diritti in caso di provider offline; il client conserva la verifica in foreground. Retry esponenziale e stop del batch su indisponibilità. Dopo inattività/revoca si prova il recupero per massimo 7 giorni dalla prima verifica negativa, poi la credenziale è rimossa mediante pulizia; sostituzione e cancellazione account rimuovono subito il token. Gli hash storici restano per anti-replay. Manutenzione quotidiana separata. Non attivare piani a pagamento per scalare.
- Script staging: `npm run f6:android:refresh` (plan-only). Applicazione **solo previo consenso**: `npm run f6:android:refresh -- --apply --free-confirmed`. Se l'upload chiave è già riuscito ma deploy fallito, ripetere con `--resume` (non rigenera chiavi). Non crea risorse, né modifica il piano. Segreti e dati reali mai in output/log.
- Dopo deploy, verifica acquisto una volta dal telefono admin. Chiudi app admin e lascia passare almeno una rinnovo sandbox, controlla sul secondo telefono stato Family/Plus. Verificare anche la sospensione dopo scadenza effettiva (non simulare acquisti reali). Controllare metriche Cron/D1/Play. Se necessario, ripristino staging con precedente TOML Drive (no cancellazione DB, non ruotare vault, migrazione additiva rimane).

## Test Android da completare
- Suite Flutter Family intera: dalla root `bash tools/family_tests.command`. Lo script abilita i flag di sincronizzazione, pubblicazione, allegati, audit e anteprima solo per i test; non carica credenziali o origin di produzione. E2E che richiedono Wrangler/define sono separati (vedere F6). Non eseguire la suite Family intera senza flag: i gate volutamente disabilitati causano falsi fallimenti.
- Esito confermato il 22/12/2026 sul Mac del proprietario: **140 PASS, 0 FAIL, 3 E2E saltati** (23 secondi). Corrette le fixture di upload con contenuti distinti, aggiunto il caso anti-duplicazione e reso affidabile il test UI dei permessi di sola lettura. Questo esito non sostituisce il collaudo dei servizi reali o della build di release.
- Allegati temporanei: aggiungere file sintetico, inviare con Drive non utilizzato, secondo telefono riceve e apre, ACK indipendenti e quota libera. Verificare un dispositivo offline e successiva sincronizzazione.
- Registro modifiche: owner visualizza autore/record/data, altro utente non vede log admin.
- Revoca selettiva e dispositivo scollegato: su secondo telefono non arriva più alcun nuovo dato; copie già scaricate non sono revocabili retroattivamente. Riconnessione o nuovo grant non riattiva vecchi trasferimenti.
- Wizard su famiglia di test nuova (non cancellare la famiglia attuale per il test); uscita/interruzione/riapertura, scelta condivisione e Drive, inviti QR. Controllare temi e localizzazioni disponibili.

## Gate produzione (non ancora autorizzati)
1. Google Play: ottenere credenziale service account dedicata con accesso minimo alle sole sottoscrizioni BauBook. In staging esiste OAuth umano; l'adattatore produzione lo rifiuta. Risolvere la policy IAM senza aggirarla; se necessario chiedere al proprietario del progetto la procedura legittima. Verificare accesso read-only API e prodotto annuale 5,99.
2. Google OAuth: client Web produzione distinto per login e Drive, consenso e pubblicazione verificati (non riutilizzare i client Test). Verificare callback HTTPS del Worker definitivo, autorizzazioni minime, token di refresh. Non chiedere secret nella chat.
3. Cloudflare account Workers Free: D1 e Worker produzione separati, migration fino a 0017. Impostare `GOOGLE_PLAY_REFRESH_VAULT_KEY` separata dai vault Google Login/Drive, `FAMILY_PLAY_REFRESH_ENABLED=true` e `FAMILY_MAINTENANCE_ENABLED=true`; RTDN e Apple false. Usare template `wrangler.family.production.example.toml`, `family-build.example.json` come base e preflight `--release`. Il preflight non attesta credenziali reali o quote. Misurare quote e capacità, prevedere allarmi/stop senza passare a pagamento.
4. Privacy: `docs/privacy/index.html` è una bozza locale candidata IT/EN per pubblicazione con release; revisionare titolare, basi giuridiche, trasferimenti, retention degli hash e dati residuali, procedure dei diritti e link web di cancellazione reale. Non pubblicare prima della revisione. Aggiornare Data safety e App access con il documento candidato qui sotto, non usare le vecchie risposte senza account.
5. Play review: predisporre modo reale e autorizzato per il revisore di accedere alla funzione Family senza pagamento o OTP non disponibile, senza introdurre bypass pubblici nel backend. Fonti: https://support.google.com/googleplay/android-developer/answer/9859455 e https://support.google.com/googleplay/android-developer/answer/15748846. Account deletion: https://support.google.com/googleplay/android-developer/answer/13327111. Data safety: https://support.google.com/googleplay/android-developer/answer/10787469.
6. Versione e changelog nelle lingue supportate, firma AAB con configurazione produzione, test installazione/reinstallazione, nessun upload/commit/pubblicazione senza consenso. I due tester Android devono prima finire il collaudo.

## Data safety e App access (bozza tecnica, non compilato nella Console)
- Account facoltativo per l'archivio locale, richiesto per Family. Flag raccolta dati: **sì** (non più "nessun dato raccolto"). Inventariare identificativi account/dispositivo, cronologia acquisti e diritto, profili e dati animali/record/note (possono contenere informazioni personali inserite dall'utente), foto/documenti facoltativi, audit. Distinguere dati realmente trattati lato server da dati esclusivamente locali. Confermare le categorie effettive secondo le definizioni Google; non classificare automaticamente la salute animale come salute umana.
- Finalità: funzionalità, gestione account, verifica acquisti, prevenzione abusi; niente pubblicità. Foto/file e condivisione selettiva facoltativi. Trasmissione HTTPS. Valutare eccezioni per fornitori per conto del titolare e condivisioni avviate dall'utente, senza omettere raccolta off-device. Verificare anche componenti non Family (AI, notifiche, mappe, backup, acquisti Plus).
- Cancellazione: interna all'app più URL web HTTPS reale `/family/delete-account` sul Worker produzione. Verificare procedura con utente prova e senza login preesistente. Indicare gestione separata dell'abbonamento Play e limiti su copie esterne.
- Accesso app: funzioni locali immediate; Family dietro Google login e abbonamento. Predisporre istruzioni/tester per la revisione e dati sintetici. Nessuna password nel repository o nel testo pubblico.

### Build Android Family dedicata
Il vecchio `release.command` può avviare anche iOS/upload/commit e non passa i define Family. Per evitare un AAB con anteprima disattivata usare `tools/family_android_release.command CONFIG_PRODUZIONE.toml DEFINES_PRODUZIONE.json` (solo preflight) e, una volta autorizzata la build, aggiungere `--build`. Lo script esegue test Family e build Android con i define effettivi; non cambia versione, non pubblica, non fa commit. Non sostituisce la verifica della firma e della configurazione reale del backend.

### Preparazione produzione autorizzata (solo database)
Origin candidato: https://baubook-family.baubook.workers.dev. Da `backend/cloudflare`:
- `npm run f7:production:prepare` mostra piano e callback, senza rete.
- `npm run f7:production:prepare -- --apply --free-confirmed` crea esclusivamente il D1 isolato e vuoto e applica migrazioni. Autorizzato dal proprietario; da ripetere nel suo terminale perché il tentativo assistente non è riuscito. Mantiene l'identità locale per retry e non modifica staging.
- `npm run f7:production:candidate -- --write` dopo D1 riuscito: genera solo configurazione/define candidati locali con preflight, non abilita nulla in Cloudflare.
- Prima del deploy: login callback `/v1/auth/google/callback`, Drive callback `/v1/drive/callback`, web deletion `/family/delete-account` sul nuovo origin; OAuth produzione separati e service account Play, validare con `f7:production:credentials`. Resta necessario consenso per deploy e pubblicazione.
- Il define `BAUBOOK_FAMILY_RELEASE` distingue presentazione pubblica da anteprima. Prezzo annuale localizzato da Google Play, nessun prezzo inventato in caso di query fallita.

### Deploy chiuso (autorizzato)
Da `backend/cloudflare`, con Node 22 e Wrangler autenticato, eseguire:

```bash
npm run f7:production:closed-deploy -- \\
  --login "$HOME/Downloads/baubook-production-login.json" \\
  --drive "$HOME/Downloads/baubook-production-drive.json" \\
  --service-account "$HOME/Downloads/baubook-production-play.json" \\
  --apply --free-confirmed
```

Senza `--apply` è esclusivamente un piano locale. Config chiusa: nessun endpoint pubblico, nessun cron, nessun account reale. Secret list deve contenere esattamente i 12 nomi attesi dopo upload. Verifica live OAuth Login/Drive, privacy/reviewer e attivazione pubblica restano distinti. Se errore durante deploy non rimuovere il marker o ruotare vault senza prima verificare lo stato remoto. Non inserire i file JSON nel repository.

### Pilot OAuth Production (prima dell'apertura pubblica)
Worker chiuso confermato dal proprietario. Da `backend/cloudflare`:

```bash
npm run f7:production:pilot -- --apply --free-confirmed
npm run f6:android:login-smoke -- --production-pilot
```

Il primo comando abilita soltanto login Google con allowlist dei subject F42, senza acquisti, Drive, famiglie, cron o dati animali. Il secondo richiede consenso dei due tester reali e verifica sessioni indipendenti e logout. Il pilot usa il DB Production, non lo staging; crea account di prova reali ma non sottoscrizioni. Per la release vera occorre rimuovere il secret pilot durante una chiusura controllata, quindi deploy candidato e verifica pubblica: in presenza del secret senza flag il runtime risponde 404. Non usare il TOML pilot per la release. Se un passaggio remoto fallisce dopo creazione marker, verificare stato prima di ripetere.

### Homepage, privacy, termini e verifica Google (F7)

- Il sito viene ospitato sullo stesso Worker (`https://baubook-family.baubook.workers.dev/`), senza dominio acquistato o nuovi servizi. `npm run f7:public-site -- --write` genera una directory di soli asset pubblici e due TOML separati: pilot e candidato release. Niente deploy. NON impostare `docs/` come directory asset: contiene documentazione interna.
- Sorgenti del sito: `docs/index.html`, `docs/privacy/index.html`, `docs/terms/index.html`, `docs/store/logo-baubook.png`. L'informativa include autorizzazione Drive, token cifrato, revoca, ricerca veterinari e dettatura. Rimane una bozza da revisionare per le basi giuridiche, trasferimenti e retention effettivi; non attesta la conformità legale. Il titolare deve leggere privacy e termini prima di pubblicarli.
- Dopo la revisione, dalla directory `backend/cloudflare`, in Node 22 e Workers Free: `npm run f7:public-site -- --write --reviewed --apply --free-confirmed`. Il tool non modifica segreti, D1 o cron, verifica il profilo dei segreti pilot e i gate remoti, pubblica soltanto il sito insieme alla configurazione pilot (non il candidato aperto), verifica il contenuto statico e ricontrolla i gate. In caso di errore dopo il deploy verificare le URL e il pilot prima di ripetere. Non usare questo comando se la produzione è già pubblica.
- Google Search Console: https://search.google.com/search-console. Usare un account proprietario/editor del progetto Google di produzione. Aggiungere una proprietà con prefisso URL `https://baubook-family.baubook.workers.dev/`, scegliere file HTML, scaricarlo, poi ripetere il comando di pubblicazione aggiungendo `--verification-file "$HOME/Downloads/google...html"` con il nome effettivo. Il tool convalida il formato e conserva i file di verifica nei rebuild successivi. Tornare in Search Console e verificare. Google OAuth può richiedere verifica del dominio registrabile `baubook.workers.dev`: verificare che la proprietà URL-prefix sia riconosciuta dal flusso Branding; non promettere che sia sufficiente, non alterare DNS Cloudflare né acquistare un dominio.
- In Google Auth Platform > Branding, progetto `baubook-family-production`, impostare homepage `/`, privacy `/privacy/`, termini `/terms/` con l'origin sopra dopo avere verificato tutte le pagine. Lo scope Drive `drive.file` è classificato non sensibile, ma la verifica del brand e della proprietà dei domini resta distinta. Non allargare lo scope. Fonti ufficiali: https://developers.google.com/identity/verification/authentication-verification ; https://developers.google.com/workspace/drive/api/guides/api-specific-auth ; https://support.google.com/webmasters/answer/9008080 ; https://developers.cloudflare.com/workers/static-assets/billing-and-limitations/.
- Per la release vera conservare gli asset usando `wrangler.family.production.candidate.site.local.toml` (NON usare il TOML pilot né il candidato senza asset): altrimenti le pagine pubbliche e la verifica Google rischiano di scomparire dal Worker. La rimozione dell'allowlist del pilot rimane un passaggio distinto e controllato.
- Accesso reviewer: Google richiede istruzioni riutilizzabili, disponibili in ogni momento, senza pagamenti e senza OTP non accessibili al revisore. Non condividere credenziali dei due tester personali. Predisporre un account demo dedicato e dati sintetici con un diritto legittimamente attivato o una soluzione di review isolata e autorizzata; non introdurre una route pubblica che concede Plus/Family senza verifica. Fonte: https://support.google.com/googleplay/android-developer/answer/15748846.
- Risultati locali 22/12/2026: 156/156 Node PASS, 9/9 test preflight PASS, preflight candidato con asset PASS, Wrangler 4.172.1 deploy `--dry-run` PASS (solo login pilot, tutti gli altri gate false). Nessuna pubblicazione reale o verifica dominio avvenuta in questo passaggio.
- Esito remoto confermato dal proprietario dopo deploy: `npm run f7:public-site -- --verify` PASS. Homepage, privacy, termini e logo HTTP 200 con byte identici ai file locali; `families/list`, `subscriptions/status`, `sync/manifest`, `drive/start`, `auth/complete` HTTP 404. Site pubblicato sul pilot senza attivazione Family. La verifica di proprietà Google e la pubblicazione OAuth rimangono da eseguire.

### Google OAuth: verifica completata (22/12/2026)

- Search Console: proprietà URL-prefix visibile nella dashboard del proprietario (screenshot).
- Google Auth Platform, `baubook-family-production`: Audience esterna **In produzione**; Data access: verifica non richiesta (nessuno scope sensibile/restricted). Branding: pubblicato dopo la verifica, conferma esplicita nella console «Il tuo branding è stato verificato e viene mostrato agli utenti». Nessun dominio a pagamento.
- Questo esito non apre Family sul Worker: pilot limitato, backend pubblico non ancora attivato. La verifica live login e Drive con le credenziali definitive e i gate completi resta un collaudo distinto.
- Preflight del candidato Android con asset pubblici: PASS offline; non equivale a verifica provider o build AAB.

- Tentativo build locale: bloccato prima dei test dalla cache Flutter SDK esterna alla workspace (`engine.stamp.tmp`, `engine.realm`: Operation not permitted). Eseguire lo script build dal terminale del proprietario, senza modificare i permessi di sicurezza del sistema. Note candidate in `F7_ANDROID_RELEASE_NOTES.md` (7 lingue, tutte entro 500 caratteri). Versione/versionCode definitivi da assegnare dopo controllo Play Console.

### Collaudo wizard post-AAB
- AAB 1.0.6+2042 creato dal proprietario, ZIP integro, `jarsigner -verify` ha confermato la firma (warning di trust/timestamp; certificato di upload non ancora confrontato con Play). L'origin corretto è presente nelle librerie AOT delle tre ABI.
- Successiva miglioria al wizard: archiviazione scelta/confermata prima della prima pubblicazione. Dettagli in `F7_WIZARD_CONFIGURAZIONE_FAMILY.md`. Il vecchio AAB è da ricompilare, nessun upload. Analisi statica PASS, 17/17 test backend mirati PASS. Test widget nuovi da eseguire sul Mac del proprietario; nessun deploy o cambio produzione.

- Regressione backend completa (Node 22.23.1): **158/158 PASS**, 0 errori.
- Dopo correzione scorrimento/fixture wizard, regressione Flutter confermata dal proprietario: **150 PASS, 3 skip, 0 fail** (20 secondi). Cattura visiva sintetica in preparazione, collaudo Android reale ancora aperto. Nessun upload AAB.
- Seconda cattura visiva wizard: sei PNG aggiornati controllati, nessuna anomalia grafica evidente nel percorso a 390×844. Restano da ripetere la suite offline dopo la revisione visiva e il collaudo Android staging. Il precedente AAB non include le correzioni finali del wizard e non va caricato.
- 23/12/2026: dopo semplificazione del wizard e correzione dei controlli, suite Flutter offline **154 PASS, 3 skip, 0 fail** (23 s, log verificato). Analisi Dart dei file modificati PASS. Resta il collaudo Android staging della nuova UI prima della rigenerazione AAB; nessun upload o deploy di produzione.

## Aggiornamento collaudo del 23/12/2026
- Conferma utente: inviti/famiglia unica, dispositivi e loader iniziale funzionano; Home fluida dopo la prima sincronizzazione. Il loader è ora un riquadro non bloccante in prima posizione nella Home, soltanto durante la sincronizzazione iniziale Family. Scompare automaticamente quando termina (anche in caso di errore); nessun timeout artificiale. Aggiunto anche il test di regressione del grafico peso per date ravvicinate e misurazioni nello stesso giorno.
- Play Console, Release e bundle più recenti: ultimo bundle 2042 (1.0.6); candidato locale 1.0.7+2043. Note Play in sette lingue, ciascuna sotto 500 caratteri. Changelog in-app allineato.
- Play Console, Firma dell'app, JSON Digital Asset Links: fingerprint pubblico di distribuzione recuperato (non upload key). Salvato esclusivamente in `wrangler.family.production.candidate.site.local.toml`, `FAMILY_ANDROID_CERT_SHA256`. Non distribuire il candidato senza preflight `--require-app-links`; se si rigenera il sito locale, verificare di mantenere il fingerprint. Il pilot non è stato modificato.
- Backend Node 22: 165/165 PASS; unit test del preflight Python: 10/10 PASS; preflight candidato completo (App Links incluso): PASS, solo locale.
- Restano da eseguire sul Mac: suite Family Flutter aggiornata, test Home/lingua/layout, nuova AAB firmata 2043. L'AAB 2042 del 22/12 è obsoleta. L'ambiente agente non consente scrittura cache Flutter SDK.
- Prima del rilascio pubblico: verificare accesso reviewer, privacy/Data safety, OAuth produzione pubblico, transizione controllata pilot→backend pubblico (senza piano a pagamento), verifica reale `/.well-known/assetlinks.json`, collaudo da app firmata Google Play su canale test. Nessun deploy o upload in questo passaggio.

- Ripristino backup Family: i dati personali sono sostituiti, i collegamenti e archivio degli animali condivisi (anche copie nascoste, bozze e ID riservati) sono conservati. Nessun rollback remoto automatico. Nuovi backup identificano le copie ricevute; test `integrity_regression_test.dart` prima della build.

- Correzione del 24/12: il ripristino degli animali condivisi ora richiede scelta esplicita del proprietario, verifica di sincronizzazione e controllo CAS locale. Recupero di record già eliminati con nuovi ID e aggiornamento via delta, senza azzerare il journal; conflitti/rete dopo il commit vengono segnalati come non confermati. Gli animali ricevuti da altri e i collegamenti non inclusi nel backup restano invariati. Aggiunto scenario sintetico di terapia eliminata con 15 giorni, ricezione su secondo dispositivo e conflitto. Non generare AAB fino a collaudo Flutter e Android.
