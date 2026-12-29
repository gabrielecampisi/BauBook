# MuffinGotchi — MG0: specifica funzionale e tecnica
Versione 0.2 — 27 dicembre 2026  
Stato: progettazione aggiornata; decisioni di prodotto preliminari approvate, bilanciamento e dettagli tecnici ancora da validare prima di MG1. Candidati grafici generati e inventariati, non ancora approvati per l'integrazione.  
Ambito: nuovo modulo indipendente. Nessuna modifica al codice, alle dipendenze o al backend in MG0.

## 1. Decisioni approvate e inquadramento
- Un Muffin personale per profilo di gioco (non uno per animale reale).
- Grafica illustrata 2.5D, senza motore 3D.
- Nessuna morte; modalità vacanza.
- Biscotti virtuali non acquistabili con denaro reale.
- Gioco personale offline.
- Minigiochi e personalizzazione.
- Ricompense limitate per attività BauBook.
- Muffin Family aggiuntivo e condiviso, distinto dai Muffin personali.

MuffinGotchi è un gioco di compagnia e cura ad accesso facoltativo, giocabile anche senza animali registrati, API AI o account Family. La cura degli animali reali ha sempre precedenza. Non esistono penalità economiche per l'assenza, premi per registrazioni sanitarie ripetute, obblighi di accesso quotidiano o classifiche competitive nell'MVP. I Biscotti virtuali sono separati dalle donazioni reali di BauBook.

### Confini
Non modificare Dog, Entry o i record sanitari per rappresentare il gioco. Non inviare dati reali ad AI o servizi del gioco. Non introdurre SDK, servizi a pagamento, commit, deploy o migrazioni senza la relativa approvazione. Preservare modifiche preesistenti nel working tree.

## 2. Ciclo di gioco e sessioni
1. Entrata dalla Home o dal menu; primo accesso esplicito, non automatico dopo installazione.
2. Onboarding opzionale: breve benvenuto, indicatori, prima carezza, disponibilità offline; avvio o salto sempre consentiti.
3. Il motore aggiorna lo stato dal salvataggio, mostra emozione e suggerisce un'azione non obbligatoria.
4. L'utente interagisce con Muffin, cura bisogni, gioca, visita l'inventario.
5. Le azioni eseguite assegnano eventuali XP e biscotti entro limiti; salvataggio prima della conferma del premio.
6. Ritorno a BauBook in qualsiasi momento, anche durante un'animazione. Nessuna perdita dell'azione già confermata.

Sessione tipica obiettivo: 1–3 minuti; gioco più lungo consentito. Primo avvio: 5 bisogni a 80, 0 XP, livello 1, 0 amicizia, 30 biscotti iniziali (una sola volta per profilo), stanza base e pallina gratuita. Nessun premio per la semplice riapertura di una schermata multiple volte.

## 3. Navigazione e UX
| ID | Schermata | Contenuto operativo | Fase |
|---|---|---|---|
| G01 | Scheda Home | Umore, accesso al gioco; nessun avviso sanitario simulato | MG6 |
| G02 | Benvenuto | Avvia o salta; spiegazione gioco non sanitario | MG2 |
| G03 | Casa | Indicatori, personaggio, azioni, livello e biscotti | MG2–3 |
| G04 | Dettaglio bisogno | Valore, spiegazione, azione gratuita pertinente | MG2 |
| G05 | Inventario | Oggetti posseduti, equipaggiamento e anteprima | MG3–4 |
| G06 | Negozio | Categorie, costo, disponibile/posseduto, conferma | MG4 |
| G07 | Missioni | Obiettivi e progressi; premi riscattabili una volta | MG3 |
| G08 | Sala giochi | Memory, difficoltà e risultato | MG5 |
| G09 | Impostazioni | Vacanza, animazioni, audio futuro, notifiche opzionali | MG2–6 |
| G10 | Family | Selettore personale/condiviso, stato sync e ruoli | MG8 |

Schema smartphone: header con back, titolo, saldo e XP; 5 indicatori accessibili; scena centrale; azioni Cibo, Acqua, Coccole/Gioca, Igiene, Riposa (gruppi o più righe secondo spazio); navigazione secondaria Casa, Inventario, Giochi, Missioni, Negozio mediante menu o tab quando disponibili. Non mostrare tab o pulsanti senza funzionalità implementata. Le funzioni essenziali restano accessibili senza drag: pulsanti e comandi equivalenti da tastiera/screen reader. Su tablet/web scena centrale con pannello laterale adattivo; limiti di larghezza per evitare ingrandimento arbitrario degli asset.

Usare BauDesign/BauPalette e componenti esistenti: cielo #9ad8fb, crema #fbf6ea, carta #fefcf5, inchiostro #542719, azione #176abb come riferimenti effettivi del codice; font Baloo2 ove già adottato. Tema personalizzato modifica superfici/controlli, non il pelo della mascotte. Bordo cucito coerente con raggio esterno. Contrasto adeguato; stato dei bisogni espresso anche con testo e icona. Layout a 360/390/430 dp e text scale 1.0/1.3/1.6; area touch >= 48 dp, scroll naturale, SafeArea unica.

## 4. Motore deterministico — parametri proposti
Tutti i bisogni sono numeri in [0,100]; persistenza a precisione fissa (ad es. centesimi) con gestione del resto temporale; la UI arrotonda, il motore no. Orologio iniettabile nei test; UTC per durata effettiva.

| Bisogno | Calo/ora da sveglio | Minimo dopo inattività passiva | Azione essenziale |
|---|---:|---:|---|
| Sazietà | 3 | 15 | Pappa +35 |
| Idratazione | 4 | 15 | Acqua +40 |
| Felicità | 1,5 | 25 | Carezza +5, pallina +25 |
| Energia | 2 | 20 | Riposo |
| Igiene | 1 | 20 | Bagnetto +60, spazzola +15 |

Il minimo limita soltanto il deterioramento passivo: non deve aumentare artificialmente un bisogno già sotto soglia dopo un'azione. Nessuna azione può produrre valori negativi. Il calo ha un budget massimo di 24 ore cumulative di assenza da un'interazione di cura/gioco riuscita; lettura e aperture passive non riarmano il budget. Il tempo oltre 24 ore viene ignorato per il deterioramento. Al ritorno non ci sono morte, malattie, oggetti persi, amicizia ridotta o messaggi colpevolizzanti.

### Stati e tempo
- awake: decadimento ordinario.
- sleeping: energia +20/ora fino a 100 per al massimo 6 ore di sonno effettivo; sazietà, acqua e igiene a metà velocità, felicità stabile; risveglio automatico a energia 100 o dopo 6 ore. Eventuali ore restanti passano in awake entro il budget. Un risveglio volontario è sempre disponibile. Il tempo in sonno consuma budget di deterioramento passivo.
- vacation: bisogni congelati e sonno sospeso; uscita volontaria senza recuperare retroattivamente il tempo di vacanza. Si può uscire o entrare offline. Nessun premio per attivazione, disattivazione o tempo in vacanza.
- Le emozioni transitorie durano 1–3 secondi, non costituiscono tempo di simulazione persistente.
- Nessun timer necessario a gioco chiuso: aggiornamento lazy all'apertura, al resume e prima di ogni azione; aggiornamento UI locale a frequenza limitata solo quando visibile.
- Se l'orologio torna indietro: nessun delta negativo, nessun reset del budget premi. Rilevare anomalia e usare una baseline nuova solo con politica esplicita di recupero senza concedere premi retroattivi; mantenere il watermark delle ricompense. Salti in avanti: cap di assenza e mai premi automatici per i giorni saltati. Offline non esiste protezione assoluta contro manomissioni del tempo; niente penalizzazione dell'utente per cambio fuso/DST.

### Azioni (valori iniziali)
| Azione | Condizione e effetto | Costo | Nota |
|---|---|---:|---|
| carezza | felicità +5 | 0 | sempre disponibile da sveglio |
| acqua | idratazione +40 | 0 | non consumare se già piena |
| pappa | sazietà +35 | 0 | alimento base illimitato |
| pallina | felicità +25; energia -10 | 0 | energia >= 10 e felicità non piena |
| spazzola | igiene +15; felicità +5 | 0 | accessorio base |
| bagnetto | igiene +60 | 0 | accessorio base |
| riposa | avvio sonno | 0 | energia <100, no vacanza |
| sveglia | arresto sonno | 0 | nessun premio |
| speciale | esempio sazietà +10; felicità +5 | 1 oggetto | solo se utile; decremento singolo dopo commit |

In sonno le azioni di cura suggeriscono risveglio, senza eseguirlo di nascosto. In vacanza è possibile osservare/esplorare; cura/gioco che cambia bisogni richiede uscita esplicita. Le animazioni cosmetiche non cambiano lo stato. Nessuna azione già al massimo genera XP/consuma oggetti salvo un effetto positivo reale su un altro bisogno. Un'azione è atomica, serializzata e identificata; doppio tocco durante il salvataggio non ripete l'addebito.

### Emozioni
Precedenza: vacanza (rilassato) > sonno (dorme) > reazione transitoria > bisogno più basso se sotto 40 > felice se tutti >=70 > neutro. In caso di parità: acqua, sazietà, energia, igiene, felicità. Le frasi devono essere allegre e informative (es. "Una ciotola d'acqua?"), mai "Mi hai abbandonato". Fallback grafico asset master approvato.

## 5. Progressione ed economia
Valori da validare con test simulati, non bilanciamento definitivo.
- XP cumulativi non decrescenti. Soglia per livello successivo = 100 + 25*(livello corrente-1); livello 1 a 0 XP. Primo passaggio a 100 XP, livello 3 a 225 XP. Nessun tetto di livello; premi ripetibili per livello ma un solo accredito per soglia.
- Amicizia 0–1000, non diminuisce. Gradi: 0–49 Appena conosciuti, 50–149 Amici, 150–299 Grandi amici, 300–499 Compagni di avventure, 500–749 Inseparabili, 750–1000 Amici per sempre. +1 su azione utile di cura (max 10/die).
- Azioni utili di cura: +2 XP, max 20 XP/die e niente biscotti. Il resto delle azioni rimane possibile.
- Prima visita di gioco/ritiro premio giornaliero: 10 biscotti +5 XP, max 1/die. Niente streak obbligatoria.
- Missioni: tre al giorno, 10 biscotti +10 XP ciascuna, claim singolo dopo completamento. Esempi: 2 azioni utili; una partita conclusa; cura due bisogni distinti. Solo missioni realizzabili con funzioni disponibili e Free; nessun obbligo sanitario.
- Memory: completamento 5/10/15 biscotti e 5/10/15 XP per difficoltà, cap complessivo minigiochi 30 biscotti e 30 XP/die. Replay libero anche dopo cap, con spiegazione.
- Quiz BauBook: completamento con risultato valido 10 biscotti +10 XP, max 1/die (MG6), non per semplice apertura/risposta singola.
- Eventi sanitari: unica ricompensa aggregata opzionale 5 biscotti +5 XP/die dopo attività reale confermata e persistita, mai per ripristino, sync remota, cancellazione, modifica ripetuta o record creato per il gioco. Nessuna interazione modifica un dato reale.
- Level-up: +20 biscotti una volta per livello superato, escluso dal cap delle fonti giornaliere.
- Calendario premi: giorno di gioco UTC per l'MVP, con orario del prossimo reset mostrato in formato locale. Nessun credito retroattivo. Una data anteriore a quella più recente registrata non apre un nuovo giorno. Eventuale migrazione a fuso profilo esplicito richiederà regole e test dedicati.
- Budget base di emissione massimo 85 biscotti/die (10 visita +30 missioni +30 giochi +10 quiz +5 sanitario), esclusi bonus livello e ricompense una tantum. Prima di MG6 alcune fonti non esistono.
- Il catalogo iniziale è deterministico, senza loot box, senza valuta reale. Importi interi non negativi e una sola transazione per acquisto. Nessun acquisto senza saldo o accesso richiesto.

### Catalogo indicativo
| Oggetto | ID stabile | Tipo | Biscotti | Accesso |
|---|---|---|---:|---|
| Pallina base | toy_ball_basic | permanente | 0 | Free |
| Ciotole base | bowls_basic | permanente | 0 | Free |
| Cuccia base | bed_basic | permanente | 0 | Free |
| Biscotto speciale | food_cookie_special | consumabile | 5 | Free |
| Papillon | accessory_bow | permanente | 35 | Free |
| Occhiali | accessory_glasses | permanente | 60 | Free |
| Tappeto | decor_rug | permanente | 80 | Free |
| Cuccia decorata | bed_deluxe | permanente | 120 | Plus/Family |

Le cure essenziali sono azioni gratuite indipendenti dall'inventario. Gli oggetti posseduti non si ricomprano; gli accessori si equipaggiano per slot compatibile. Default e acquisti persistono. Se l'utente perde accesso Plus, oggetti Plus restano posseduti; si può mantenere l'aspetto già equipaggiato, ma non acquistare/equipaggiare nuovi oggetti Plus finché entitlement non torna. Nessun reset di progressione. La regola esatta di equipaggiamento è da approvare.

## 6. Memory — primo minigioco
Griglia 3x4 (6 coppie), 4x4 (8 coppie), 4x5 (10 coppie), adattiva; asset identici a coppie, ordine di carte random con generatore iniettabile. Tap/click e tastiera; massimo due carte scoperte per turno, input bloccato durante verifica. Nessun timer obbligatorio per vincere, mosse e tempo solo stat personali. Pausa e ripresa in sessione; uscita non genera premi; tutte le coppie trovate = risultato unico con sessionId, difficulty, moves, elapsed, stato completato. L'id risultato viene consumato atomicamente con il premio. Preferire foto/pose già approvate senza distorsioni; almeno 10 icone distinte e leggibili. Altri giochi rinviati.

## 7. Asset e direzione artistica
Riferimenti vincolanti: visuals/muffin_master/muffin.md e 1000076331.png–1000076336.png; tavola 1000076337.png per pose e accessori, non per ritaglio o nuovo master. Asset BauBook precedenti e candidati in `assets/muffingotchi/characters/` restano soggetti a verifica; presenza e nome file non equivalgono ad approvazione grafica. `pack.json` ha descrizioni generiche: non mappare automaticamente le emozioni dai nomi. Inventario, nomi e stato corrente: `assets/muffingotchi/ASSET_STATUS.md`; prompt e schede: `docs/10_MUFFINGOTCHI_ASSET_PROMPTS.md`.
- Non specchiare. Cane a sinistra dell'osservatore: crema/dorato senza strisce, occhio marrone rotondo, orecchio pendente, 3 dita senza artigli. Gatto a destra: arancione tigrato, occhio giallo-verde verticale, orecchio appuntito, 3 dita con piccoli artigli, vibrisse feline. Naso a cuore rosa; collare blu cucito e medaglia dorata. Materiali e pelo dettagliato coerenti.
- Scena a piani: fondale, mobili posteriori, Muffin a mezzo busto, oggetti/mobili anteriori che occultano il busto inferiore; nessuna invenzione di zampe posteriori o corpo intero. Non generare una stanza con Muffin incorporato: personaggio e sfondo sono asset indipendenti.
- Pose MVP: neutro/felice/curioso/affamato/assetato/annoiato/assonnato/addormentato/coccolato + reazioni mangia/beve/gioca/igiene. Sono stati mantenuti i 13 file-personaggio già presenti e aggiunti candidati per le schede mancanti e le espressioni ulteriori; nessun candidato è ancora un fallback approvato. Prima di MG2 occorre associare ogni stato a una posa verificata oppure a una posa neutra più feedback Flutter. Un asset non conforme non viene usato per deduzione dal nome.
- Fondale MVP: 1 stanza crema/azzurro con finestra, tappeto, cuccia, ciotole, angolo gioco. Stanza 2.5D illustrata senza testi incorporati. Layer davanti/dietro, anchor normalizzati, hitbox indipendenti dall'immagine.
- Asset candidati presenti in `assets/muffingotchi/`: 6 fondali, 21 oggetti/arredi, 3 asset UI, 3 accessori e 18 varianti espressive/reazioni nuove (51 PNG `_review` in totale); i 13 personaggi preesistenti sono rimasti intatti. La copertura delle 47 schede P0/P1/P2 è registrata nel manifest di stato. Per le immagini generate, mantenere PNG candidati separati; dopo revisione creare `manifest.json` con ID, file, dimensione, anchor, layer, bounds e stato di approvazione. Esportare in WebP solo le immagini approvate; verificare trasparenza reale, frange, clipping e posizionamento.
- Animazioni semplici Flutter: respiro con scale minima uniforme, piccoli spostamenti, transizioni espressioni; niente distorsione dei lati. Movimento ridotto rispetta impostazione di sistema e toggle. Animazioni sospese se route non visibile, app background o browser tab nascosta. Effetti audio opzionali futuri, default disattivati o rispetto mute sistema.
- Obiettivo budget MVP incrementale compresso <= 8 MB (proposto). Il materiale corrente in `assets/muffingotchi/` occupa circa 120 MB, quindi è sorgente di revisione e non è pronto per il bundle. Dopo approvazione: ridimensionare alla risoluzione di uso, convertire in WebP con alpha ove necessario, rimuovere duplicati e verificare dimensione totale, decode e memoria. Caricare solo i layer della scena attiva.

## 8. Architettura e dati
Nuovo namespace lib/muffingotchi/ con domain, data, services, presentation, games. Nessuna dipendenza aggiuntiva in MG1.
- GotchiState: immutabile/versionato, id profilo di gioco e id Muffin, needs, mode, lastEvaluatedAtUtc, absenceBudgetUsed, sleepStartedAt, rewardDayWatermark, XP, friendship, cookieBalance, inventory, equipped, mission progress, reward receipts, preferences, revision.
- GotchiEngine: puro; advance(state, now), applyAction(state, command, now); valida invarianti e produce next state + eventi UI. Non conosce Flutter, archivi sanitari, notifiche o rete.
- GotchiRepository: per MVP persistenza JSON singolo con schemaVersion, copia last-known-good, coda scritture, rollback e convalida; usare storage esistente valutando esplicitamente affidabilità SharedPreferences anche sul Web. Letture corrotte non sovrascritte con stato appena creato. Stato non disponibile > errore con retry/ripristino; nuove versioni incompatibili conservate.
- GotchiController/ChangeNotifier separato da AppStore: inietta orologio/repository/catalogo; serializza comandi e comunica UI solo dopo persistenza riuscita. Revisioni mirate: non invalidare Home sanitaria a ogni tick.
- Catalogo leggibile locale con ID stabili, metadati entitlements, pricing e asset; stringhe ARB, mai lingua persistita nei record. Ignorare in UI oggetti sconosciuti mantenendone i dati per compatibilità.
- Ricevute: day+source o runId a seconda del premio; watermark e aggregati permettono compattazione sicura senza riabilitare premi storici. XP, valuta e inventario nello stesso commit. ID comando stabile per retry. Nessun premio per ripetizione di callback.
- Profilo personale locale: indipendente da Dog.id e credenziali Google; non viene sostituito dopo login/logout Family, non richiede account nuovo. Se il progetto acquisirà in futuro più profili locali sulla stessa installazione occorre una migrazione separata. Il Muffin condiviso avrà scope familyId distinto e mai merge automatico con quello personale.
- Stato iniziale lazy creato alla conferma onboarding. Nessuna attività in background; Home legge anteprima aggiornata su richiesta.

### Integrazioni effettive (da implementare solo nelle fasi relative)
- lib/main.dart: provider/lifecycle mirato dopo approvazione.
- lib/home_layout.dart e lib/screens/dog_list_screen.dart: sezione opt-in, senza riordinare animali o attività obbligatorie; aggiornare ogni switch HomeSection e test.
- lib/screens/plus_home_layout_screen.dart: etichetta e ordine/visibilità; lib/premium_purchases.dart: riusare plusAccess e separare stato personale/Family, no nuovi flag acquisto.
- lib/store.dart: _backupData, decodifica, preview/ripristino, preferenze e coda; campo opzionale versionato muffingotchi, selezione di ripristino indipendente da animali. Non cambiare formato storico versione 1 senza necessità; verificare lettura vecchie versioni.
- lib/screens/muffin_content_screen.dart: evento quiz completato e assegnazione limitata; flussi sanitari solo segnali di commit confermato, senza dettagli personali.
- lib/notifications.dart: categoria/canale/identificativi separati, opt-in e cancellazione senza toccare notifiche sanitarie; nessuna richiesta permessi all'avvio dedicata al gioco.
- lib/l10n/app_it.arb, en, fr, es, de, pt, pt_PT: chiavi gotchi*; forme plurali e testi locali, nessuna modifica manuale dei file generati.
- Nessuna modifica a lib/models.dart o family_records.dart per il gioco individuale.

### Backup/ripristino
Backup integrato esplicitamente nella fase MG6, prima di rilascio pubblico. Campi opzionali del gioco senza credenziali, dati sanitari o asset binari. Se backup vecchio non contiene MuffinGotchi, mantenere stato locale anche nel ripristino completo. Dati di gioco presenti: selezione esplicita indipendente; validazione prima di scrivere; sostituzione integrale del profilo di gioco, non somma di saldi/XP. Mostrare data e livello nella preview senza esporre ID tecnici. Backup game non corretto: segnalare, non sovrascrivere stato valido; non bloccare il recupero dei dati sanitari validi per un errore isolato nel gioco. Se utente sceglie ripristina solo animali, gioco resta invariato. Backup cifrato mediante flusso BauBook esistente. Rischio replay di vecchi backup offline: non garantire antifrode assoluta, nessun vantaggio economico reale, non importare vecchie transazioni nel futuro Family.

## 9. Family — solo progetto preliminare
MG8, non prerequisito del gioco individuale. Riutilizzare account/entitlement/autorizzazioni esistenti; non caricare Muffin come animale. Cloudflare D1/Worker da valutare senza deploy in MG0, con scope familyId e gameId, revisioni e comandi idempotenti server-side, controllo ruolo ad ogni comando. Concorrenza: ordine server, non last-write-wins per saldo; proposte offline in coda con ricevuta/retry e conflitto esplicito; nessun doppio addebito. Nessuno storico retroattivo o quiescenza simulata per revocati; isolare cache e sessioni da logout e cambio famiglia. Il catalogo è locale, nessun media utente da trasferire. Nessun dato sanitario nel payload. Specificare politica admin/guest, dissoluzione, scadenza, ripristino e budget quote prima di MG8; la copertura offline del gioco personale non implica consistenza immediata multi-device del Muffin condiviso. Game economy condivisa distinta dalla personale, no trasferimenti di valuta nella prima fase Family.

## 10. Piano verifiche
| ID | Accettazione |
|---|---|
| T01 | Stato iniziale corretto, onboarding una volta, accesso senza animali/account/rete |
| T02 | advance(8h) unico equivale a step piccoli; valori bounded senza arrotondamento per tick |
| T03 | Dopo 72h inattivo decadimento non supera 24h; apertura passiva non resetta cap |
| T04 | Sleep attraversa risveglio automatico e aggiorna correttamente porzioni di tempo; no energia >100 |
| T05 | Vacanza per 30 giorni mantiene valori e non applica recupero retroattivo |
| T06 | Cambio orario/fuso e data all'indietro non creano premio aggiuntivo o valore negativo |
| T07 | Cura gratuita anche saldo zero; effetto utile, animazione e salvataggio una sola volta |
| T08 | Scrittura fallita, crash e doppio tap non duplicano saldo/oggetti né cancellano stato valido |
| T09 | Cap premi, soglie XP, missioni, replay e acquisti insufficienti coperti |
| T10 | Memory: coppie uniche, blocco input, completamento e reward sessionId singolo |
| T11 | Home/Plus/app startup non regrediscono; gioco nascosto non interviene |
| T12 | Backup vecchio, gioco selezionato/non selezionato, corrupt game, backup cifrato |
| T13 | Accesso Plus perso non cancella inventario; Family disconnessa non cambia profilo personale |
| T14 | 360/390/430 dp, tablet/web, scale 1/1.3/1.6, light/dark, pt/PT e restanti locale; reader e tastiera |
| T15 | Asset confrontati individualmente con master; niente flip, clipping o errori anatomici |
| T16 | Nessun rebuild sanitario per tick; timer/animation cancellati in background; profiling app size/memoria |
| T17 | flutter analyze e flutter test, Android build quando disponibile, iOS/Web verifiche esplicite; PASS/FAIL/NON ESEGUITO |

Test previsti: test/muffingotchi/engine_test.dart, time_policy_test.dart, state_codec_test.dart, repository_test.dart, reward_test.dart, progression_test.dart, catalog_test.dart, memory_test.dart, screen_test.dart, integration_test.dart. Test puri con clock e storage fake in MG1; fixture migrazioni e screenshot con versioni/viewport. Baseline preesistente registrata prima di intervenire, non correggere problemi estranei senza accordo.

## 11. Backlog, gate e stima
Stime in giornate di lavoro focalizzato indicative e non promesse, escluse attese approvazione/asset.
| Fase | Output | Gate | Stima |
|---|---|---|---|
| MG0 | Specifica, inventario completo, candidati grafici per catalogo, wireframe concettuale, regole e gate | Decisioni tecniche/economiche e perimetro MG1 da confermare | Completata come progettazione; asset da revisionare |
| MG1 | Modello, codec, clock, motore deterministico e repository con test | T02–T08 core; nessuna UI o integrazione reale | 2–3 |
| MG1A | Revisione visiva, approvazione individuale, manifest asset, export ottimizzati e scena di riferimento | Invarianti Muffin, layer/anchor, alpha, compositing e budget <=8 MB | da stimare dopo revisione |
| MG2 | Stanza unica e 5 bisogni, gesti/pulsanti, emozioni, settings | Asset P0 approvati, T01/T04/T05/T14/T15 | 3–5 |
| MG3 | XP, amicizia, biscotti, missioni, inventario base | T09, economie simulate | 2–4 |
| MG4 | Catalogo e negozio, anteprima, equipaggiamento | Transazioni, entitlement, layout | 3–5 |
| MG5 | Memory, difficoltà, risultati e reward | T10, piattaforme | 2–3 |
| MG6 | Home, quiz, segnali limitati, backup/restore, notifiche opt-in | T11–T13, regressioni complete | 3–5 |
| MG7 | Espansioni stanze/minigiochi/asset | Approvazione separata | da stimare |
| MG8 | Family condiviso | Design sync, quote, ruoli, sicurezza, e2e | da stimare |
| MG9 | Release candidato | T14–T17, test manuali dispositivi | 2–4 |

MVP in MG1, MG1A e MG2–MG6 con collaudo MG9: circa 17–29 giornate focalizzate per le fasi già stimate, più MG1A (da stimare dopo la revisione delle bozze) e attese. Feature flag/funzione nascosta durante sviluppo; nessun rilascio pubblico con persistenza/backup incompleti.

### Gate MG0
[Confermato] 8 decisioni preliminari al §1.
[Completato] specifica funzionale, architettura proposta, mappa integrazioni, criteri di verifica e inventario visivo completo.
[Da approvare] parametri §4–5, avvio livello/valori, calendario UTC, policy Plus oggetti, perimetro MVP.
[Da completare prima di MG2] revisione individuale dei candidati, wireframe finale, anchor/layer e manifest versionato; conversione e compressione soltanto dopo approvazione degli asset.
[Da approvare separatamente] procedere a MG1 con sola implementazione isolata sotto lib/muffingotchi/ e test/muffingotchi/. Nessuna modifica AppStore/Home/backend/asset, nessuna installazione o commit. A fine MG1: elencare file/diff, test e stop per approvazione.

## 12. Stato verificato
Esaminati struttura lib/, asset e manifest sticker, file l10n, HomeLayout, punti di rendering Home, PremiumPurchases, backupData, AppStore e manuale master; working tree già modificato prima di questa fase. Generati candidati PNG per tutte le 47 schede P0/P1/P2 e varianti espressive aggiuntive; dettaglio in `assets/muffingotchi/ASSET_STATUS.md`. Nessun sorgente applicativo modificato, nessun asset promosso a definitivo e nessun test eseguito: questo resta un piano, non un'implementazione funzionante.
