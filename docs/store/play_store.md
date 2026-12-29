# Scheda Google Play — BauBook

> Per la versione Family, le istruzioni su account, privacy, Data safety, accesso revisore e build di questo documento storico non sono più sufficienti. Usare la [checklist Android Family aggiornata](../family/F7_ANDROID_RELEASE_CHECKLIST_2026-12-22.md) prima del rilascio.

File della scheda pronti per la Console Play.
Lettera per lettera: copia i testi qui sotto nei campi corrispondenti.

Per tutte e sette le lingue (italiano, inglese, francese, spagnolo, tedesco, portoghese brasiliano e portoghese europeo) e per le note
di rilascio, vedi `docs/store/play_store_tutte_le_lingue.md`.

---

## 1. Nome dell'app (max 30 caratteri)

```
BauBook – Libretto sanitario
```

Lunghezza: 28 caratteri.

---

## 2. Descrizione breve (max 80 caratteri)

```
Vaccini, scadenze, terapie e PDF per cani e gatti. Tutto nella tua mano
```

Lunghezza: 71 caratteri.

---

## 3. Descrizione completa (max 4000 caratteri)

```
Nato dall'amore per gli animali, per gli amanti degli animali

BauBook è il libretto sanitario digitale per cani e gatti. Tiene in un solo posto vaccini, antiparassitari, terapie, peso, analisi e visite, calcola le prossime scadenze e ti ricorda quando è ora di agire. L'archivio locale resta sul tuo telefono, senza account e senza pubblicità; BauBook Family, con sincronizzazione e condivisione, è facoltativo.

UN LIBRETTO CHE SI AGGIORNA DA SOLO
Ogni animale ha la sua scheda completa: razza, microchip, data di nascita, sesso, mantello, gruppo sanguigno, allergie, patologie, note e foto. Aggiungi una voce in pochi tocchi — vaccinazione, antiparassitario, sverminazione, peso, analisi, terapia, visita, sterilizzazione o intervento — e allega referti, foto o PDF.
BauBook calcola le scadenze al posto tuo: 12 mesi per un vaccino, 3 mesi per la pasticca, 6 mesi per collare o iniezione. In home restano solo le cose che contano davvero: ciò che è scaduto e ciò che scade entro una settimana. I promemoria arrivano il giorno stesso e il giorno prima, e una settimana prima delle visite programmate. Funzionano anche senza connessione.

TERAPIE, PESO E SPESE SENZA CALCOLI
Nelle terapie basta inserire il peso, i mg per kg e la concentrazione: BauBook ricava millilitri e milligrammi, così la dose è sempre quella giusta e sempre sotto gli occhi di tutti. Il peso si segue con un grafico che mostra l'andamento nel tempo, e la sezione Spese somma il costo di ogni voce e il totale dell'anno in corso. Hai anche i contatti utili — veterinari, toelettatori, pensioni, numeri di emergenza — a portata di mano.

DAL TELEFONO ALL'AMBULATORIO
Il punto forte di BauBook è la condivisione. Genera il libretto PDF completo, già impaginato per la lettura e per la stampa, e condividilo con il veterinario in un tocco: lo storico di vaccini, terapie, analisi e visite arriva in una sola volta, senza foto da cercare o fogli da ritrovare. In ambulatorio puoi mostrare la scheda sul telefono, oppure consegnare un documento ordinato e leggibile al posto di appunti e messaggi. Il QR di emergenza, con nome, microchip, gruppo sanguigno, allergie e i contatti di proprietario e veterinario, si stampa e si applica al collare o al trasportino: chi trova l'animale ha subito le informazioni che servono.

SICURO, PRIVATO, TUO
I dati non condivisi restano nello spazio privato dell'app, sul telefono. Nessuna registrazione per l'archivio locale, nessuna analytics, nessuna pubblicità. Se attivi BauBook Family (facoltativo), gli animali scelti vengono sincronizzati tramite Cloudflare; l'accesso Google serve per Family e il collegamento a Google Drive è opzionale. L'altra connessione è quella al fornitore AI che scegli tu, e solo quando usi l'assistente. Backup e ripristino con file JSON, cifratura AES-256 con password e copia automatica giornaliera delle ultime 7 versioni.

UN ASSISTENTE CHE CONOSCE IL TUO ANIMALE
Chiedi "quando è stato l'ultimo vaccino?" e ricevi una risposta costruita sui dati veri della scheda, non su ipotesi. Sei fornitori pronti, chiave API tua, e ogni modifica proposta dall'assistente passa sempre dalla tua conferma.

PER CHI È
Per chi ha un cane o un gatto e vuole smettere di cercare date e referti tra foto, fogli e messaggi. Con più animali ogni scheda resta separata, con la zampa del cane o del gatto come icona. Sette lingue: italiano, inglese, francese, spagnolo, tedesco, portoghese (Brasile) e portoghese (Portogallo), con PDF e notifiche tradotti.

Informativa sulla privacy: baubook-family.baubook.workers.dev/privacy/
```

Lunghezza: 3261 caratteri.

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
| Titolo promozionale (max 80) | Il libretto sanitario del tuo cane o gatto, pronto da condividere |
| Email di assistenza | **DA COMPILARE** (una casella che leggi davvero) |
| Sito web | https://github.com/gabrielecampisi/BauBook (oppure la pagina di download) |
| Informativa sulla privacy | **DA COMPILARE** — obbligatoria per la Console |
| Istruzioni di accesso (App access) | "Le funzioni locali non richiedono un account. BauBook Family richiede l'accesso Google e un abbonamento attivo. L'assistente AI è facoltativo: serve una chiave API di un fornitore scelto dall'utente." |
| Note per la revisione | "App per il libretto sanitario di cani e gatti. Non fa diagnosi. Le funzioni locali funzionano senza account. BauBook Family, facoltativo, usa Cloudflare per la sincronizzazione e Google per accesso, Drive opzionale e verifica acquisti. L'assistente AI è opzionale e usa la chiave API dell'utente." |

---

## 6. Modulo "Sicurezza dei dati"

Risposte coerenti con il comportamento dell'app:

| Domanda | Risposta |
| --- | --- |
| L'app raccoglie o condivide dati? | Solo se l'utente attiva BauBook Family (facoltativo) o usa l'assistente AI |
| Dati raccolti | Nessuno per l'archivio locale: i dati restano sul dispositivo. Con Family: identificativi account e dispositivo, email Google verificata, profili e dati degli animali condivisi, metadati degli acquisti, registro modifiche |
| Dati condivisi | Dati Family con i membri scelti dall'utente e con i fornitori descritti nell'informativa (Cloudflare, Google). Se usi l'assistente, il testo della domanda va al fornitore AI scelto dall'utente |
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
Vaccines, due dates, treatments and PDFs for dogs and cats. All in your hand
```

### Full description (max 4000)

```
Born from love for animals, for animal lovers

BauBook is the digital health record for dogs and cats. It keeps vaccines, parasite treatments, therapies, weight, lab tests and visits in one place, works out the next due dates, and reminds you when it is time to act. Local records stay on your phone, with no account and no ads; optional BauBook Family adds sync and sharing.

A HEALTH RECORD THAT KEEPS ITSELF UP TO DATE
Every animal has a complete profile: breed, microchip, birth date, sex, coat, blood type, allergies, conditions, notes and a photo. Add a record in a few taps — vaccination, parasite treatment, deworming, weight, lab test, therapy, visit, neutering or surgery — and attach reports, photos or PDFs.
BauBook works out the due dates for you: 12 months for a vaccine, 3 months for a tablet, 6 months for a collar or an injection. The home screen shows only what matters: what is overdue and what is due within a week. Reminders arrive on the day, the day before, and one week before planned visits. They work without a connection.

THERAPIES, WEIGHT AND COSTS WITH NO MATH
In therapies, just enter the weight, the mg per kg and the concentration: BauBook gives the millilitres and the milligrams, so the dose is always right and always in view. Weight comes with a chart that shows the trend over time, and the Costs section adds up the price of every record and the total for the current year. Your useful contacts — vets, groomers, boarding places, emergency numbers — are always at hand.

FROM YOUR PHONE TO THE CLINIC
Sharing is where BauBook stands out. Create the complete PDF booklet, already laid out for reading and for printing, and share it with your vet in one tap: the history of vaccines, therapies, lab tests and visits arrives in one go, with no photos to search for and no papers to find. At the clinic you can show the profile on your phone, or hand over a tidy, readable document instead of notes and messages. The emergency QR code, with name, microchip, blood type, allergies and the contacts of the owner and the vet, prints out and goes on the collar or the carrier: whoever finds the animal has the information they need at once.

SAFE, PRIVATE, YOURS
Unshared data stays in the private space of the app, on your phone. No sign-up for local records, no analytics, no ads. If you enable optional BauBook Family, selected pets are synchronized via Cloudflare; Google sign-in is required for Family and Google Drive is optional. The other connection is to the AI provider you choose, and only while you use the assistant. Backup and restore with a JSON file, AES-256 encryption with a password, and a daily automatic copy of the last 7 versions.

AN ASSISTANT THAT KNOWS YOUR ANIMAL
Ask "when was the last vaccine?" and get an answer built on the real data in the record, not on guesses. Six providers ready, your own API key, and every change the assistant suggests always waits for your confirmation.

WHO IT IS FOR
For anyone with a dog or a cat who wants to stop hunting for dates and reports among photos, papers and messages. With more animals, each profile stays separate, with the dog or cat paw as its icon. Seven languages: Italian, English, French, Spanish, German, Portuguese (Brazil) and Portuguese (Portugal), with PDFs and notifications translated too.

Privacy policy: baubook-family.baubook.workers.dev/privacy/
```
