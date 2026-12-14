# BauBook Plus — acquisto in-app

BauBook Plus si vende con un acquisto unico non consumabile (`baubook_plus`)
tramite Play Billing su Android e StoreKit su iOS. Il client interroga lo store
per prezzo e disponibilità, riconosce acquisti e ripristini e ricorda
localmente il diritto per continuare a funzionare offline e dopo un riavvio.
La versione Free include il riepilogo delle spese del singolo animale;
il totale di tutti gli animali, il box Spese recenti e il dettaglio sono Plus.
Le donazioni sono separate.

## Configurazione dello store

1. Play Console: creare il prodotto con acquisto singolo `baubook_plus`
   (non consumabile), con prezzo di riferimento per l’Italia di 2,99 € una tantum, descrizione e Paesi.
2. App Store Connect: creare lo stesso identificativo `baubook_plus` come
   acquisto non consumabile nella sezione Acquisti in-app, con prezzo e
   localizzazioni. Impostare 2,99 € per l’Italia. Allegare la build a una versione dell'app.
3. Le build pubbliche non hanno bisogno di flag: la voce «BauBook Plus» in
   Impostazioni rimane sempre disponibile: prima dell’acquisto apre la pagina
   informativa, dopo l’acquisto apre direttamente le funzioni Plus senza
   mostrare il pulsante di acquisto.

   ```sh
   flutter build appbundle --release
   flutter build ipa --release --export-options-plist=ios/ExportOptions.plist
   ```

4. Provare su dispositivi reali: acquisto, annullamento, pagamento in attesa,
   ripristino, reinstallazione, cambio account, store non disponibile e uso
   offline dopo l'acquisto. Gli acquisti di prova si fanno con gli account di
   test Play e con il sandbox App Store.

Finché il prodotto non è configurato in App Store Connect, l'app iOS mostra
l'avviso che le funzioni Plus sono al momento disponibili solo su Android e
non avvia StoreKit. L'avviso è controllato da `plusAndroidOnly` in
`lib/premium_purchases.dart`: dopo la configurazione iOS va rimosso (o reso
condizionale alla disponibilità effettiva del prodotto).

Il prezzo effettivo si configura nelle console degli store; l’app visualizza il prezzo localizzato restituito dallo store, senza un importo fisso nel codice.

## Prima della vendita effettiva

- **Verifica lato server (obbligatoria prima del lancio commerciale).** Oggi il
  diritto si basa sulla risposta dello store e su un flag locale: un utente
  con dispositivo modificato o un backup dei dati dell'app può alterarlo, e
  rimborsi/revoche non vengono rilevati. Integrare Google Play Developer API e
  App Store Server API da un backend sicuro, verificare la ricevuta, collegare
  l'acquisto all'account e firmare un token di diritto. Non inserire chiavi di
  servizio nell'app né in un backup.
- Controllare il manifest finale e le classi Billing dell'AAB reale. La
  dipendenza Android comprende BillingClient e deve contribuire il permesso
  Billing tramite manifest merging; non dichiararlo manualmente.
- Aggiornare documentazione, informativa privacy e dichiarazioni degli store
  quando gli acquisti saranno effettivi.
- iOS richiede la configurazione degli acquisti in-app in App Store Connect e
  il collaudo con Sandbox; i widget richiedono l'App Group descritto sotto.

## Collaudo senza pagamento

I flag restano disponibili solo per anteprime e collaudi interni:

```sh
# Anteprima Android/iOS/Web con tutte le funzioni Plus, senza pagamento
flutter run --dart-define=BAUBOOK_PLUS_PREVIEW=true
# Checkout reale con prodotti di test Play
flutter build appbundle --release --dart-define=BAUBOOK_PREMIUM_TEST=true
```

Non passare nessuno dei due flag alle build pubbliche: `BAUBOOK_PLUS_PREVIEW`
sblocca le funzioni senza acquisto e `BAUBOOK_PREMIUM_TEST` mostra la nota di
collaudo.

## Roadmap Plus (2,99 € una tantum)

Free conserva PDF standard, backup, allegati locali e riepilogo delle spese
del singolo animale (totale e totali annuali). Il totale di tutti gli animali,
il box Spese recenti, il dettaglio e il raggruppamento per tipologia sono Plus. Nessun limite
al numero di animali. Plus funziona localmente; Family è separato (sincronizzazione).
Nessun OCR o album fotografico.

- [x] Prodotto `baubook_plus`, acquisto in-app su Android e iOS.
- [x] Statistiche spese aggiuntive: filtri per animale/anno/valuta, totali mensili,
  confronto tra totali annuali e media dei mesi con spese.
- [x] Report sanitari avanzati: filtri per animale, anno, intervallo di date e
  categoria; indicatori, confronto con lo stesso periodo dell’anno precedente,
  scadenze attuali, cronologia consultabile, andamento del peso per animale e
  conferme giornaliere delle terapie. Esportazione locale CSV, XLSX con fogli
  per categoria e PDF con grafici, logo e QR code. I report non formulano
  diagnosi e non verificano le singole dosi; il PDF rispetta le esclusioni.
- [x] Diario testuale e alimentazione per animale: note, pasti, quantità
  facoltativa, data/ora, filtri, riepilogo giornaliero e backup/ripristino.
  Nessuna modifica ai dati sanitari, nessun consiglio alimentare automatico.
- [x] Personalizzazione avanzata.
- [x] Scheda pet sitter: istruzioni per animale, selezione esplicita dei dati
  da condividere, anteprima, testo e PDF. Salvataggio nei backup.
- [ ] Widget.
- [ ] Verifica acquisto lato server, ripristino e collaudo reale prima del lancio.

Non limitare i quiz o altre funzionalità Free già esistenti. Eventuali
estensioni Plus devono essere nuove e distinte.

## Personalizzazione Plus e anteprima Android, iOS e Web

Sette preset (Originale, Bosco, Oceano, Tramonto, Lavanda, Sabbia, Mezzanotte),
con abbinamenti distinti di sfondo e motivo: Bosco/foglie, Oceano/onde,
Tramonto/cagnolini, Lavanda/gattini, Sabbia/impronte e Mezzanotte/stelle.
Originale resta identico al tema Free. Le miniature mostrano lo sfondo reale
e i tre colori dei pannelli e pulsanti.
Editor di sfondo, pannelli principali e secondari (beige/celesti nel tema originale),
accento, stile, angoli, ombre e anteprima con Muffin. Ogni colore può essere
scelto da un selettore HSV visuale oppure inserito come codice esadecimale. Il box anagrafico
segue il colore dei pulsanti. I temi salvati in precedenza vengono migrati.
È possibile selezionare un'immagine personale (JPG/PNG/WebP), compressa in JPEG
locale senza metadati della fotocamera, impostarne la visibilità e applicare
uno dei dodici motivi decorativi (fra cui cagnolini e gattini), il motivo
Originale BauBook (Free) oppure nessun motivo. Immagini e motivi sono inclusi nei temi e nei
backup; il pulsante di copia con immagine include esplicitamente l'immagine.
Limite di 120 KiB per immagine compressa e 900 KiB complessivi per le immagini
dei temi. Il limite serve a contenere lo spazio su Web e nei backup. Il colore
dei pannelli secondari non modifica i pannelli neutri o gli altri colori.
Salvataggio di più temi nominati (massimo 30), copia/importazione del codice
JSON e inclusione delle preferenze nei backup. I dati del tema non determinano
mai il diritto Plus. I colori semantici sanitari e gli asset di Muffin restano
invariati. I temi personalizzati consentono anche superfici scure e accenti
chiari: sfondo, pannelli e pulsanti condivisi scelgono il testo in base al
contrasto; i motivi diventano chiari sugli sfondi scuri. Restano da verificare visivamente le singole schermate con colori
legacy espliciti. Mezzanotte mantiene le superfici chiare preimpostate.

Per vedere e collaudare le stesse schermate Plus su Web:

```sh
flutter run -d chrome --dart-define=BAUBOOK_PLUS_PREVIEW=true
# Android collegato via ADB (nessun pagamento)
flutter devices
flutter run -d <ID_DISPOSITIVO> --dart-define=BAUBOOK_PLUS_PREVIEW=true
# IPA di collaudo (distribuzione privata, senza StoreKit)
flutter build ipa --release --export-options-plist=ios/ExportOptions.plist \
  --dart-define=BAUBOOK_PLUS_PREVIEW=true
```

Il flag `BAUBOOK_PLUS_PREVIEW` abilita esplicitamente l'anteprima Android/iOS/Web
senza inizializzare Play Billing, non valida un acquisto. Non passare né
`BAUBOOK_PLUS_PREVIEW` né `BAUBOOK_PREMIUM_TEST` alle build pubbliche. Per il lancio commerciale
Web serviranno account e riconoscimento sicuro dell'acquisto tramite backend.

### Home e widget Plus

- Home: il pulsante «Personalizza Home» permette di riordinare e mostrare/nascondere le sezioni; il riepilogo è fisso in cima e l'elenco degli animali non è rimovibile. Il layout fa parte delle preferenze del backup. La Home Free non usa questo layout.
- Widget Android (AppWidget): scadenze, terapie, azioni rapide, statistiche e Muffin contestuale. Il precedente widget animali è sostituito da Muffin, senza rimuovere l’elenco degli animali dalla Home interna. Usano una proiezione locale limitata e la palette Plus; i dettagli e le foto possono essere nascosti dalle impostazioni. Tutti condividono la selezione animale impostata in BauBook. Le azioni aprono l'app, senza modificare automaticamente i dati.
- iOS: i widget rimangono disabilitati e il target non è incluso nella build. Per una futura riattivazione registrare il nuovo App ID `it.baubook.app.widgets` e l'App Group `group.it.baubook.app.widgets` in Apple Developer. Abilitare lo stesso gruppo per Runner e BauBookWidgets, aggiornare entrambi i provisioning profile e verificare l'archivio firmato in Xcode. Verificare anche l'apertura dei link a caldo e a freddo.
- I widget nativi si aggiungono dal launcher; su web sono disponibili solo le funzioni interne all'app, non i widget di sistema. Il collaudo usa l'attuale flag `BAUBOOK_PLUS_PREVIEW`. I widget non introducono nuove autorizzazioni commerciali.
