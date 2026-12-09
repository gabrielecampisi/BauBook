# Scheda Google Play — BauBook

File della scheda pronti per la Console Play.
Lettera per lettera: copia i testi qui sotto nei campi corrispondenti.

Per tutte e cinque le lingue (italiano, inglese, francese, spagnolo, tedesco) e per le note
di rilascio, vedi `docs/store/play_store_tutte_le_lingue.md`.

---

## 1. Nome dell'app (max 30 caratteri)

```
BauBook – Libretto sanitario
```

Lunghezza: 28 caratteri.

Alternativa più corta (se preferisci il nome puro):

```
BauBook
```

---

## 2. Descrizione breve (max 80 caratteri)

```
Vaccini, scadenze, terapie e PDF per cani e gatti. Offline, senza account.
```

Lunghezza: 74 caratteri.

---

## 3. Descrizione completa (max 4000 caratteri)

```
BauBook è il libretto sanitario digitale per cani e gatti. Tiene in un solo posto vaccini, antiparassitari, terapie, peso, analisi e visite, calcola le prossime scadenze e ti avvisa con un promemoria.

NIENTE ACCOUNT, NIENTE SERVER, NIENTE PUBBLICITÀ
I dati del tuo animale restano nello spazio privato dell'app, sul tuo telefono. Non serve registrarsi. Non c'è tracciamento e non ci sono annunci. L'unica connessione è quella al fornitore AI che scegli tu, e solo quando usi l'assistente.

COSA PUOI FARE
• Anagrafica completa: razza, microchip, data di nascita, sesso, mantello, gruppo sanguigno, allergie, patologie, note e foto.
• Otto tipi di voce: vaccinazioni, antiparassitari, sverminazione, peso, analisi, terapie, visite, sterilizzazione e interventi.
• Scadenze calcolate da sole: 12 mesi per il vaccino, 3 mesi per la pasticca, 6 mesi per collare o iniezione. In home restano solo le scadenze passate e quelle entro 7 giorni.
• Promemoria sul telefono il giorno stesso e il giorno prima, e una settimana prima per le visite programmate. Funzionano senza connessione.
• Terapie con la dose calcolata: inserisci peso, mg per kg e concentrazione, e BauBook ricava millilitri e milligrammi.
• Foto e PDF allegati a ogni voce, con editor per ruotare e ritagliare le immagini.
• Libretto PDF completo, impaginato per essere letto o stampato e da condividere con il veterinario in un tocco.
• QR di emergenza con nome, microchip, gruppo sanguigno, allergie e i telefoni di proprietario e veterinario: stampalo e mettilo sul collare o sul trasportino.
• Spese: costo per voce e totale dell'anno in corso.
• Contatti utili: veterinari, toelettatori, pensioni e numeri di emergenza.
• Backup e ripristino con file JSON, cifratura AES-256 con password e copia automatica giornaliera delle ultime 7.
• Assistente AI: fai una domanda sullo storico ("quando è stato l'ultimo vaccino?") e ricevi una risposta costruita sui dati veri. Sei fornitori pronti, chiave API tua, modifiche sempre confermate da te.
• Cinque lingue: italiano, inglese, francese, spagnolo e tedesco. Sono tradotti anche PDF e notifiche.

PER CHI È
Per chi ha un cane o un gatto e vuole smettere di cercare date e referti tra foto, fogli e messaggi. Utile anche in ambulatorio, per mostrare al veterinario lo storico in pochi secondi.

Con più di un animale ogni scheda resta separata, con la zampa del cane o del gatto come icona.

PRIVACY
Nessun account, nessun cloud, nessun dato ai nostri server. Le chiavi API stanno nella memoria sicura del telefono e viaggiano cifrate anche nel backup. Nessuna analytics, nessuna pubblicità.

Il codice è aperto, con licenza GPL-3.0, su GitHub: github.com/gabrielecampisi/BauBook
```

Lunghezza: 2.690 caratteri. Resta sotto il limite di 4.000.

---

## 4. Categoria e tag

| Campo | Valore |
| --- | --- |
| Categoria app | Stile di vita (Lifestyle) |
| Tag consigliati | Cura degli animali, Salute, Animali domestici |
| Tipo | App |
| Gratis / a pagamento | Gratis |
| Pubblico | Tutti (nessun contenuto sensibile) |
| Contiene annunci | No |
| Acquisti in-app | No |

Nota: "Medicina" non è adatta. L'app non fa diagnosi e non sostituisce il veterinario.

---

## 5. Testi per la Console

| Campo | Testo |
| --- | --- |
| Titolo promozionale (max 80) | Il libretto sanitario del tuo cane o gatto, sempre con te |
| Email di assistenza | **DA COMPILARE** (una casella che leggi davvero) |
| Sito web | https://github.com/gabrielecampisi/BauBook (oppure la pagina di download) |
| Informativa sulla privacy | **DA COMPILARE** — obbligatoria per la Console |
| Istruzioni di accesso (App access) | "Nessun accesso richiesto. L'app funziona subito, senza account. L'assistente AI è facoltativo: serve una chiave API di un fornitore scelto dall'utente." |
| Note per la revisione | "App per il libretto sanitario di cani e gatti. Non fa diagnosi. L'assistente AI è opzionale e usa la chiave API dell'utente. Nessun dato lascia il telefono, salvo la richiesta al fornitore AI quando l'utente usa l'assistente." |

---

## 6. Modulo "Sicurezza dei dati"

Risposte coerenti con il comportamento dell'app:

| Domanda | Risposta |
| --- | --- |
| L'app raccoglie o condivide dati? | No, se l'utente non usa l'assistente AI |
| Dati raccolti | Nessuno dal nostro lato: i dati restano sul dispositivo |
| Dati condivisi | Nessuno dal nostro lato. Se usi l'assistente, il testo della domanda va al fornitore AI scelto dall'utente |
| Foto e video | Accesso solo quando l'utente allega una foto o un PDF; non vengono raccolti |
| Dati cifrati in transito | Sì (HTTPS verso il fornitore AI) |
| Possibilità di chiedere la cancellazione | Sì: i dati si cancellano disinstallando l'app o dal backup |
| Tracciamento e pubblicità | Nessuno |

Scrivi nel testo della privacy policy la frase sull'assistente AI:
"Il testo delle domande, con i dati delle voci dell'animale necessari alla risposta, viene inviato al fornitore AI scelto dall'utente, con la chiave API dell'utente. BauBook non riceve, non salva e non conserva questi dati."

---

## 7. Grafica richiesta

| Asset | Requisito Play | File pronto |
| --- | --- | --- |
| Icona app | 512 × 512 PNG 32 bit | `docs/store/icon-512.png` |
| Logo ufficiale (per materiali e promozione) | PNG con trasparenza, 900 × 305 | `docs/store/logo-baubook.png` |
| Grafica in evidenza | 1024 × 500 PNG o JPEG, senza trasparenza | `docs/store/feature-graphic-1024x500.png` |
| Screenshot telefono | da 2 a 8, PNG o JPEG, lato 320–3840 px, rapporto massimo 2:1 | **DA RIFARE** (vedi sotto) |

Le catture in `docs/screenshots/` hanno misura 520 × 1126 px: il rapporto è 2,17:1, sopra il limite di 2:1 della Console. Vanno rifatte a 1080 × 2160 px (rapporto 2:1) o a 1080 × 2340 px.

---

## 8. Cosa resta da fare

1. Compilare l'email di assistenza.
2. Scrivere e pubblicare la privacy policy a un indirizzo web, poi incollarlo nella Console.
3. Rifare gli screenshot con l'interfaccia attuale.
4. Fare la build firmata: `flutter build appbundle --release --no-tree-shake-icons`.
5. Compilare il questionario sulla classificazione dei contenuti (nessuna domanda pericolosa: risultato "PEGI 3").

---

## 9. Versione inglese (per la scheda internazionale)

### App name (max 30)

```
BauBook – Pet health record
```

### Short description (max 80)

```
Vaccines, due dates, treatments and a PDF booklet for dogs and cats. Offline.
```

### Full description (max 4000)

```
BauBook is the digital health record for your dogs and cats. It keeps vaccines, parasite treatments, therapies, weight, lab tests and vet visits in one place, works out the next due date and reminds you in time.

NO ACCOUNT, NO SERVER, NO ADS
Your pet's data stays in the app's private storage on your phone. No sign-up, no tracking, no adverts. The only network use is the AI provider you pick, and only while you use the assistant.

WHAT YOU CAN DO
• Full profile: breed, microchip, birth date, sex, coat, blood type, allergies, conditions, notes and a photo.
• Eight record types: vaccinations, parasite treatments, deworming, weight, lab tests, therapies, visits, neutering and surgery.
• Automatic due dates: 12 months for a vaccine, 3 months for a tablet, 6 months for a collar or an injection. The home screen shows only overdue items and items due within 7 days.
• Phone reminders on the day, the day before, and one week before planned visits. They work offline.
• Calculated doses: enter weight, mg per kg and concentration, and BauBook gives millilitres and milligrams.
• Photos and PDFs attached to any record, with a built-in rotate and crop editor.
• Complete PDF booklet, laid out to read or print and shared with your vet in one tap.
• Emergency QR code with name, microchip, blood type, allergies and phone numbers, ready to print for the collar or the carrier.
• Costs: price per record and the total for the year.
• Useful contacts: vets, groomers, boarding and emergency numbers.
• Backup and restore with a JSON file, AES-256 encryption with a password, and a daily automatic copy.
• AI assistant: ask about the history and get an answer built on your real data. Six providers ready, your own API key, and every change is confirmed by you.
• Five languages: Italian, English, French, Spanish and German. PDFs and notifications are translated too.

WHO IT IS FOR
For anyone with a dog or a cat who is tired of hunting for dates and test results among photos, paper and messages. Useful at the vet too: the whole history in a few seconds.

PRIVACY
No account, no cloud, nothing sent to our servers. API keys stay in the phone's secure storage and travel encrypted in the backup.

Open source, GPL-3.0 licence: github.com/gabrielecampisi/BauBook
```
