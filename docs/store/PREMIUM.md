# BauBook Premium — integrazione di collaudo Google Play

La build normale non mostra il menu Premium e non avvia la gestione acquisti.
Nessuna funzionalità esistente è stata limitata. Le donazioni rimangono separate.

## Collaudo interno (Android)

1. In Play Console, dopo aver caricato una build contenente Play Billing, creare
   il prodotto con acquisto singolo `baubook_premium` (non consumabile).
2. Configurare prezzo, descrizione, Paesi e account di test per le licenze.
   Non rendere il prodotto disponibile ai clienti finali finché i servizi
   Premium non sono definiti e implementati.
3. Per una build destinata esclusivamente ai tester:

   ```sh
   flutter build appbundle --release --dart-define=BAUBOOK_PREMIUM_TEST=true
   ```

   Usare una traccia di test e un versionCode non ancora utilizzato.
   Impostazioni mostrerà la voce BauBook Premium. Prezzo e descrizione vengono
   dallo store, non dal codice. Provare acquisto, annullamento, pagamento in
   attesa, ripristino, reinstallazione e indisponibilità dello store.
4. Per la build pubblica, NON passare `BAUBOOK_PREMIUM_TEST=true`:

   ```sh
   flutter build appbundle --release
   ```

## Prima della vendita effettiva

- Definire i servizi aggiuntivi, le condizioni commerciali e il diritto di accesso.
- Integrare la verifica del token con Google Play Developer API da un backend
  sicuro e gestire revoche/rimborsi; oggi lo stato riconosciuto dallo store è
  disponibile soltanto in memoria e destinato al collaudo. Non inserire chiavi
  di servizio nell'app né in un backup.
- Controllare il manifest finale e le classi Billing dell'AAB reale. La
  dipendenza Android comprende BillingClient 9.1.0 e deve contribuire il
  permesso Billing tramite manifest merging; non dichiararlo manualmente.
- Aggiornare documentazione e dichiarazioni degli store quando si abiliteranno
  acquisti effettivi. iOS richiederà configurazione e collaudo separati.
