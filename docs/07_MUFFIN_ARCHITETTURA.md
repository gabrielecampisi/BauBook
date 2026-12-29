# Muffin — architettura, inventario e matrice di copertura

Data: 2026-12-25. Questo documento descrive lo stato reale del codice, non
un piano. La legenda vale per ogni tabella.

- ✅ Collegato: il percorso esiste e usa i metodi applicativi.
- 🟡 Mediato dal modello: il provider interpreta e propone; l'app valida e
  conferma. Manca un risolutore locale deterministico.
- ❌ Mancante: non esiste ancora un percorso dall'assistente.

## 1. Moduli

| File | Ruolo |
| --- | --- |
| `lib/gemini_service.dart` | Orchestrazione provider, function calling, risoluzione contestuale locale, validazione delle proposte. |
| `lib/assistant_context.dart` | **Nuovo.** Memoria strutturata: animali in focus, ultimo animale, argomento, registrazioni citate, operazioni proposte/eseguite/annullate, chiarimenti aperti, parametri mancanti, periodo. |
| `lib/muffin_tools.dart` | **Nuovo.** Registro centrale degli strumenti: nome, descrizione, schema, campi obbligatori, natura, conferma, entitlement. |
| `lib/muffin_local.dart` | **Nuovo.** Risolutore locale delle letture: conteggi, peso, terapie di oggi, scadenze, età, vaccini, voci per tipo e periodo. Conferma, annullamento, correzione del peso e proposte di peso. |
| `lib/muffin_navigation.dart` | **Nuovo.** Riconosce le richieste di navigazione e restituisce la schermata reale da aprire. Nessuna azione scritta. |
| `lib/muffin_family.dart` | **Nuovo.** Letture Family in sola lettura: stato, membri, animali condivisi, inviti validi. |
| `lib/family/family_directory.dart` | **Nuovo.** Cache locale della directory Family: solo ruoli e scadenza inviti, nessun identificativo. |
| `lib/ai_privacy.dart` | Confine dei dati in uscita: alias `ANIMALE_n`, `VOCE_n`, `TESTO_n`; mascheramento di nomi, contatti, microchip e numeri. |
| `lib/screens/assistant_screen.dart` | UI, conferma, esecuzione tramite `AppStore`, dettatura, cambio provider. |
| `test/assistant_context_test.dart` | **Nuovo.** Focus, riferimenti impliciti, pronomi, ordinali, errori di battitura, operazioni, periodi, alias. |
| `test/muffin_tools_test.dart` | **Nuovo.** Unicità, schema, conferma, entitlement. |
| `test/muffin_local_test.dart` | **Nuovo.** Letture locali, ambiguità, conferma testuale, correzione e proposta del peso. |
| `test/muffin_navigation_test.dart` | **Nuovo.** Destinazioni, scheda animale, richieste di dati non dirottate. |

### Separazione dei piani

1. **Stato strutturato** — `AssistantContext`.
2. **Messaggi** — `AssistantExchange` (solo in memoria, limite locale 40 turni).
3. **Dati reali** — `AppStore.dogs`, sempre riletto prima di modificare.
4. **Esiti** — `applied`/`resolved` per turno, riportati come
   `confirmed_saved`, `confirmed_deleted`, `cancelled`, `proposed_not_saved`.
5. **Riepilogo** — `AssistantContext.promptSummary`, pseudonimizzato.
6. **Proposte non eseguite** — `ProposedAction` con stato `proposed`.

Il provider riceve solo il riepilogo con alias. Gli identificativi reali non
escono dal dispositivo.

## 2. Inventario delle funzionalità

La colonna "metodo" indica il percorso applicativo. "Schermata" significa che
oggi l'operazione esiste solo nella UI.

### Animali

| Funzionalità | UI | Assistente | Permessi | Conferma | Metodo | Test |
| --- | --- | --- | --- | --- | --- | --- |
| Creare scheda | ✅ | ❌ | utente corrente | no (form) | `AppStore.addDog` / schermata | models_test |
| Modificare anagrafica | ✅ | ❌ | owner/admin Family | no | schermata `dog_form_screen` | family_* |
| Ricerca e filtro specie | ✅ | 🟡 (elenco storico) | lettura | no | `AppStore.dogs` | animal_switcher_test |
| Calcolo età | ✅ | 🟡 (modello) | lettura | no | `Dog.age` | models_test |
| Eliminazione | ✅ | ❌ | owner/admin | **sì** | schermata | — |
| Foto (selettore nativo) | ✅ | ❌ | owner/admin | no | schermata | — |

### Salute (libretto)

| Funzionalità | UI | Assistente | Permessi | Conferma | Metodo | Test |
| --- | --- | --- | --- | --- | --- | --- |
| Vaccini / richiami | ✅ | ✅ | owner/editor | **sì** | `saveEntry`, `updateEntry` | assistant_conversation_test |
| Antiparassitari | ✅ | ✅ | owner/editor | **sì** | `saveEntry`, `updateEntry` | assistant_conversation_test |
| Sverminazioni | ✅ | ✅ | owner/editor | **sì** | `saveEntry` | assistant_conversation_test |
| Terapie | ✅ | ✅ | owner/editor | **sì** | `saveEntry`, `updateEntry` | therapy_administration_test |
| Somministrazioni | ✅ | ✅ | owner/editor | **sì** | `setDone` | therapy_administration_test |
| Visite / interventi | ✅ | ✅ | owner/editor | **sì** | `saveEntry` | assistant_conversation_test |
| Analisi / FIV-FeLV | ✅ | ✅ | owner/editor | **sì** | `saveEntry` | assistant_conversation_test |
| Note e allegati | ✅ | ❌ | owner/editor | **sì** | schermata | — |
| Storico e scadenze | ✅ | ✅ prossime scadenze (locale); storico completo 🟡 | lettura | no | `Dog.upcoming`, `Dog.overdue`, `MuffinLocal` | health_renewal_test, muffin_local_test |

### Peso e diario

| Funzionalità | UI | Assistente | Permessi | Conferma | Metodo | Test |
| --- | --- | --- | --- | --- | --- | --- |
| Inserire/modificare peso | ✅ | ✅ | owner/editor | **sì** | `saveEntry`, `updateEntry` | assistant_conversation_test |
| Storico e differenze | ✅ | ✅ ultimo peso e differenza (locale); grafico 🟡 | lettura | no | `Dog.of(weight)`, `MuffinLocal` | weight_history_chart_test, muffin_local_test |
| Diario (pasti, passeggiate, note) | ✅ | ✅ lettura di oggi e proposte | owner/editor | **sì** | `saveJournal` / schermata | pet_journal_test, muffin_journal_test |
| Ricerca nello storico | ✅ | ✅ voci e diario (locale) | lettura | no | `MuffinLocal` | muffin_local_test |
| Promemoria su una voce | ✅ | ✅ prossima scadenza (locale) | owner/editor | **sì** | `updateEntry` → notifiche | muffin_local_test |
| Annulla dopo il salvataggio | ✅ | ✅ ricevuta con «Annulla» | owner/editor | **sì** | `deleteEntry`, `saveEntry`, `setDone` | assistant_confirm_flow_test |

### Spese, PDF, contatti, backup, impostazioni, Family, Plus

| Funzionalità | UI | Assistente | Permessi | Conferma | Metodo | Test |
| --- | --- | --- | --- | --- | --- | --- |
| Spese (inserimento, totali, report) | ✅ | ✅ totali (lettura); inserimento ❌ | Plus + owner/editor | **sì** | `PlusExpenseReport`; schermate per scrivere | plus_expense_report_test, muffin_journal_test |
| Libretto sanitario PDF | ✅ | ✅ sezioni, periodo, animale | Plus | sì (condivisione) | `health_report_export` / `pdf_export` | pdf_sections_test, muffin_export_test |
| Report peso / sanitario / pet sitter | ✅ | ❌ | Plus | sì | `plus_health_report`, `pet_sitter_report` | plus_health_report_test, pet_sitter_test |
| Contatti utili, mappe, chiamate | ✅ | ❌ | lettura / nativo | per azioni esterne | schermate, `external_links` | detail_contact_icons_test |
| Backup e ripristino | ✅ | ❌ | owner/admin | **sì, sempre** | `backup_screen`, `auto_backup_screen` | backup_redesign_test |
| Lingua, formati, temi, home, widget | ✅ | ❌ | utente | no | schermate impostazioni | language_setting_test, appearance_test |
| Family: inviti, QR, permessi, audit | ✅ | ❌ | owner/admin per modifiche | **sì** | `family/*`, schermate | family_* (oltre 20 file) |
| Plus: acquisti e prezzi | ✅ | ❌ (solo spiegazione) | store nativo | **sì** | `premium_purchases` | premium_purchases_test |

## 3. Letture locali deterministiche

`MuffinLocal.resolve` risponde senza provider quando la frase è
riconoscibile e il dato esiste:

| Richiesta | Esempio |
| --- | --- |
| Conteggio | "Quanti animali ho?", "Quanti gatti ho?" |
| Età | "Quanti anni ha Remì?" |
| Ultimo peso | "Quanto pesa Remì?" |
| Variazione peso | "Quanto ha perso Remì da giugno?" |
| Terapie di oggi | "Quali farmaci devo dare oggi?" |
| Scadenze | "Quali sono le prossime scadenze?", "prossimi 30 giorni" |
| Vaccini | "Quali vaccini ha Remì?" |
| Voci per tipo | "Mostra gli antiparassitari di Remì", "le visite degli ultimi sei mesi", "le terapie concluse il mese scorso" |
| Periodo | "ultimi sei mesi", "questo mese", "mese scorso", "anno scorso", "ieri" |
| Date esplicite | "venerdì prossimo", "l'ultimo lunedì", "tra due settimane", "il primo del mese prossimo", "fine mese", "il 15 del mese prossimo", "2027-01-14" |

Se il nome è ambiguo o manca il dato, la funzione torna `null` e la
richiesta segue il percorso con provider. Le risposte usano le sette
localizzazioni dell'app.

Conferme da testo: `Conferma`, `Sì`, `OK`, `Annulla`, `No`. Un `No` con
altre parole non annulla. Una correzione breve come `Anzi, 18,4` aggiorna
la proposta di peso in attesa e non crea una seconda misurazione.

Follow-up sul peso: dopo una domanda sul peso, `E Harry?` ripete la lettura
per il nuovo animale. `Fammi vedere l'andamento di entrambi` confronta gli
ultimi pesi degli animali recenti.

### Registrazione del peso locale

`MuffinLocal.proposeWeight` prepara una proposta senza provider:

- `Harry oggi pesa 24,3 kg`
- `Registra il peso di Remì a 18,2 kg`
- `Registra per il primo il peso di 18,2 kg` (ordine della conversazione)

Date supportate: `oggi`, `ieri`, `domani`, `YYYY-MM-DD`, `GG/MM/AAAA`.
La proposta non salva nulla. La conferma usa lo stesso `AppStore.saveEntry`
delle schermate. Un nome ambiguo blocca la proposta.

Sequenza verificata a livello unitario:

1. `Quanto pesa Remì?`
2. `E Harry?`
3. `Fammi vedere l'andamento di entrambi`
4. `Registra per il primo il peso di 18,2 kg`
5. `Anzi, 18,4`
6. `Conferma`

Risultato atteso: una sola misurazione da 18,4 kg per Remì, Harry invariato.
I passi 1–5 sono coperti dai test. Il passo 6 usa il percorso UI già
esistente e non è coperto da un widget test.

### Navigazione

`MuffinNavigation.match` riconosce un verbo esplicito (`apri`, `vai a`,
`mostra`) e restituisce una destinazione:

| Richiesta | Schermata |
| --- | --- |
| \"Apri il backup\" / \"backup automatico\" | `BackupScreen` / `AutoBackupScreen` |
| \"Apri le impostazioni\" | foglio impostazioni (`showMoreSheet`) |
| \"Mostra i contatti utili\" | `UsefulContactsScreen` |
| \"Apri le spese\" | `ExpensesScreen` |
| \"Apri Family\" / \"animali condivisi\" | `FamilyInfoScreen` |
| \"Apri i modelli AI\" | `AiModelsScreen` |
| \"Apri Plus\" | `PremiumScreen` |
| \"Apri il referto di salute\" | `PlusHealthScreen` |
| \"Apri la scheda di Remì\" | `DogDetailScreen` |
| \"Mostra tutti gli animali\" | `DogListScreen` |

"Mostra gli antiparassitari di Remì" non è una navigazione: resta una
lettura. Il verbo da solo non basta.

## 4. Guardie di sicurezza delle letture locali

`MuffinLocal.resolve` torna `null` (e lascia il turno al provider) quando:

- il testo contiene un verbo di modifica (`registra`, `sposta`, `elimina`…);
- comunica una somministrazione (`ho dato`, `ho somministrato`…);
- chiede un promemoria (`ricordami`…);
- ripete un'operazione (`anche`, `stesso`, `same`…);
- il nome corrisponde a più animali o è simile a più nomi.

`proposeWeight` segue le stesse regole e in più rifiuta modifica ed
eliminazione: non crea una seconda misurazione.

## 5. Letture Family in sola lettura

`MuffinFamily.read` risponde senza rete e senza modifiche:

| Richiesta | Risposta |
| --- | --- |
| "Stato dell'abbonamento Family" | Attivo con scadenza Plus, oppure non attivo, oppure non configurato |
| "Quanti membri ha la famiglia?" | Conteggio per ruolo: proprietario, membro, ospite |
| "Quali animali ho condiviso?" | Nomi e "sola lettura" quando il permesso è read |
| "Mostra gli inviti validi" | Ruolo e data di scadenza; gli scaduti sono esclusi |

Regole:

- nessun invito, condivisione, revoca o modifica di permessi;
- nessun identificativo account, token o codice invito;
- i verbi di modifica e i verbi "apri" non sono letture: seguono il
  percorso normale o la navigazione;
- membri e inviti usano l'ultima lettura del gruppo fatta dalla schermata
  Family. Se non esiste, l'assistente chiede di aprire BauBook Family.

La cache si azzera al cambio account o alla disconnessione Family.

## 6. Cosa è stato implementato in questa sessione

- **Memoria strutturata** (`assistant_context.dart`):
  - animali in focus, menzionati di recente, ordine di prima menzione;
  - ultimo animale e ultimo argomento;
  - registrazioni citate;
  - operazioni proposte, confermate e annullate con stato distinto;
  - chiarimenti aperti e parametri mancanti;
  - periodo temporale ("ultimi sei mesi", "questa settimana", "oggi", "ieri").
- **Risoluzione dei riferimenti**:
  - pronomi (`lui`, `lei`, `loro`);
  - collettivi (`entrambi`, `tutti`, `tutti i cani`, `solo i gatti`,
    `tutti tranne X`, `dei due`);
  - ordinali (`il primo`, `il secondo`, `l'ultimo`);
  - `l'altro`, `quello più piccolo`;
  - accenti (`Remì`/`Remi`), errori di battitura (`Remy`), diminutivi (`Cami`);
  - nomi identici o simili marcati ambigui, senza indovinare.
- **Registro strumenti** (`muffin_tools.dart`):
  - `add_entry`, `mark_therapy_today`, `update_entry`, `delete_entry`;
  - per ognuno: schema, campi obbligatori, natura, conferma, entitlement;
  - `gemini_service.dart` ora genera le dichiarazioni dal registro, senza
    duplicare lo schema.
- **Contesto nel prompt**: il riepilogo pseudonimizzato è aggiunto al prompt
  di sistema. I dati restano locali; l'app resta la fonte autorevole.
- **Letture locali** (`muffin_local.dart`): conteggio, età, ultimo peso,
  variazione, terapie di oggi, scadenze, vaccini, senza chiamata al provider.
- **Conferme da testo**: conferma, annullamento e correzione del peso della
  proposta in attesa, senza duplicati.
- **Promemoria** (`muffin_local.dart`): «Ricordami il vaccino tra 20 giorni»
  propone una nuova prossima scadenza su una voce esistente. Non crea voci
  nuove e usa le notifiche già previste da `AppStore`.
- **Ricerca e «quando»** (`muffin_local.dart`): cercano in voci e diario di
  tutto lo storico, senza rete. La ricerca espande sinonimi semplici
  (`richiamo` → vaccino, `controllo` → visita) e richiede tutte le parole.
- **Date** (`muffin_local.dart`): un solo lettore per promemoria, diario e
  peso. Copre giorni della settimana ("venerdì prossimo", "l'ultimo lunedì"),
  numeri a parole ("tra due settimane"), confini del mese ("primo del mese
  prossimo", "fine mese", "il 15 del mese prossimo") e date ISO o GG/MM/AAAA.
  La somma dei giorni usa il calendario locale, quindi l'ora legale non sposta
  la data.
- **Operazioni multiple locali**: "Remì pesa 18,2 kg e Harry 24,3 kg" produce
  due proposte in un solo messaggio. Una sola conferma salva entrambe. Se una
  parte non è chiara, il messaggio segue il percorso normale del provider.
- **Misura delle prestazioni** (`test/muffin_performance_test.dart`): 200
  letture locali su 30 animali e 2.400 voci. Stampa il tempo medio e fallisce
  oltre i 50 ms per richiesta. Misura osservata: 7–13 ms nel runtime di test.
- **Annulla e ricevuta**: dopo una conferma, la bolla mostra cosa è stato
  salvato e un pulsante «Annulla operazione». L'annullamento ripristina la
  voce precedente o elimina quella appena aggiunta.
- **Senza chiave**: la scheda «Cosa posso fare senza chiave» elenca i comandi
  locali. Non serve una chiave API.
- **Lettura ad alta voce**: rimossa. Il plugin `flutter_tts` non supporta
  Swift Package Manager e teneva in vita CocoaPods per tutta la build iOS.
- **Test**: 11 sul contesto, 33 sulle letture e proposte locali, 5 sulla
  navigazione, 4 sul registro, 8 sulle letture Family, 10 su diario e spese,
  7 sull'export PDF e 5 sul percorso di instradamento, tutti verdi.
- **Suite di instradamento** (`test/muffin_routing_test.dart`): fissa l'ordine
  export → diario → navigazione → promemoria → letture locali.
- **Letture Family** (`muffin_family.dart`): stato dell'abbonamento, membri
  per ruolo, animali condivisi con permesso, inviti non scaduti. Solo dati
  già in memoria; nessuna rete e nessuna modifica.
- **Diario e spese** (`muffin_journal.dart`): pasti, passeggiate e note di
  oggi; totali spese per periodo e per animale con `PlusExpenseReport`.
  Le proposte di pasto, passeggiata e nota usano `AppStore.saveJournal` e
  restano in attesa di conferma.
- **Export PDF** (`muffin_export.dart`): libretto con sezioni scelte e report
  peso/spese con periodo, usando `buildDogPdf` e `HealthReportExport`.
  La condivisione usa la conferma nativa (`Printing.sharePdf`).
- **Guardie anti-dirottamento**: una lettura locale si annulla se il testo
  contiene un verbo di modifica, una somministrazione ("ho dato"), un
  promemoria, una ripetizione ("anche", "stesso") o un nome ambiguo.

## 7. Limiti residui (dichiarati, non nascosti)

1. L'inserimento delle spese non ha una proposta locale: l'app le registra
   come costo di una voce sanitaria. La modifica passa dal normale percorso
   di conferma.
2. Le letture locali coprono le frasi elencate nella sezione 3. Altre letture
   (report clinici) restano mediate dal modello o assenti.
   Il promemoria aggiorna solo una voce esistente; non crea un promemoria
   libero (per esempio «comprare le crocchette»). Un promemoria libero
   richiede una nuova entità salvata e notificata: è una modifica del modello
   dati, non solo dell'assistente.
   La ricerca locale usa sinonimi scritti a mano, non un motore semantico.
   Le operazioni multiple sono locali solo per il peso; per gli altri tipi
   servono il provider o richieste separate.
3. L'esecuzione delle operazioni resta `ActionKind { add, update, delete,
   therapyAdministration }`. Le letture Family e la navigazione hanno un
   percorso locale; inviti, condivisioni e revoche no.
4. Il prompt di sistema è in `lib/muffin_prompt.dart`: sei righe, una
   versione per lingua, codici e nomi dei tool invariati. Le lingue nuove
   vanno aggiunte a mano in quel file.
5. Il collaudo Android reale e il test Family su due dispositivi non sono stati
   eseguiti in questa sessione.
6. Membri e inviti sono visibili solo dopo che la schermata Family ha
   caricato i dati almeno una volta. L'assistente non fa chiamate di rete.
7. La lettura ad alta voce non c'è più: per riaverla serve un plugin che
   supporti Swift Package Manager, oppure un piccolo plugin interno.

## 8. Regole di sicurezza mantenute

- Nessuna scrittura diretta al database dal modello.
- Nessun ID reale inviato al provider.
- Le proposte restano separate dai record salvati.
- Un "sì" generico non autorizza un'operazione diversa da quella proposta.
- Le operazioni Family non possono aggirare ruoli e permessi: passano da
  `AppStore`.
