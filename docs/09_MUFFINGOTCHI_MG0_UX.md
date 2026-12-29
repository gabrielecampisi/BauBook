# MuffinGotchi — MG0-B: esperienza, interazioni e asset
Versione 0.2 — 27 dicembre 2026  
Complemento a 08_MUFFINGOTCHI_MG0.md. Proposta, non modifica alle decisioni già approvate. Il pacchetto grafico candidato è stato generato e inventariato; non è ancora stato approvato né integrato nel codice.

## 1. Direzione del prodotto
Il gioco deve sembrare una piccola casa viva, non un pannello di controllo sanitario. Muffin è il centro della scena: l'utente interagisce con lui e con gli oggetti; gli indicatori spiegano lo stato senza dominare l'interfaccia. Sessione di 1–3 minuti, con libertà di rimanere più a lungo. Il gioco è opzionale, separato da salute, AI e donazioni, non richiede un animale reale registrato.

Tre modalità di fruizione:
- **Accudisci:** cure gratuite, coccole, riposo, giochi con oggetti nella stanza.
- **Esplora:** arredamento, armadio, collezioni, minigiochi e ambienti.
- **Cresci insieme:** amicizia, esperienza, missioni e ricompense limitate. Nessun obbligo di frequenza.

Nessuna simulazione di morte, malattia, abbandono, sgridata o danno irreversibile. Durante l'assenza Muffin non riceve premi automatici. L'accesso a BauBook per una necessità reale non apre automaticamente il gioco.

## 2. Scena MVP, camera e composizione
Casa iniziale: piccolo soggiorno azzurro e crema, pavimento in legno caldo, finestra, tappeto morbido, cuccia, ciotole, cestino con pallina, spazzola. Stile illustrato 2.5D con materiali morbidi; pelo di Muffin conforme al master più dettagliato. Non costruire il corpo inferiore non documentato della mascotte: posa a mezzo busto e due sole zampe anteriori, sostenute da cuscino o mobile basso coerente. Non aggiungere altri animali.

Camera fissa quasi frontale, moderata prospettiva del pavimento, nessuna rotazione della mascotte. La stanza dà profondità ma Muffin rimane frontale, volto leggibile e occhi non coperti. Si propongono due varianti luce (giorno/notte) ottenute con livelli di illuminazione e finestra separata; niente filtri direttamente sulla mascotte che ne alterino gli occhi o i colori del pelo. L'ora agisce solo sull'aspetto, non sulla disponibilità dei comandi e non obbliga a dormire. La trasformazione notte durante il sonno è locale alla scena e reversibile.

Sistema a layer: sfondo, pareti/finestra, arredi posteriori, ombra di contatto, personaggio, elementi anteriori (bordo cuscino), oggetti attivi, effetti, fumetto Flutter. Gli arredi non devono coprire muso/occhi/medaglietta. Tutti gli elementi devono avere ID, bounds e punti di ancoraggio, niente testo dentro l'asset.

Proposta compositiva in coordinate normalizzate del viewport di scena (riferimento 4:5, origine in alto a sinistra; adattamento senza distorsione):
| Elemento | Punto | Ordine | Note |
|---|---|---:|---|
| Finestra | .74,.25 | 1 | sfondo e luce |
| Mensola/decorazione | .20,.23 | 2 | fissa, no hitbox MVP |
| Cuccia/cuscino | .50,.77 | 3/5 | base e bordo separati |
| Muffin | .50,.63 | 4 | occupa circa 55–65% larghezza; verificare pose, mai flip |
| Ciotola cibo | .22,.83 | 6 | target tap/drag |
| Ciotola acqua | .78,.83 | 6 | target tap/drag |
| Pallina | .79,.61 | 6 | target tap |
| Spazzola | menu cura | 6 | non necessaria in scena se troppo affollata |
| Fumetto | .50,.11 o sopra testa | 7 | UI separata, no overlap con occhi |
Posizioni indicative, da rifinire su mockup visuale. Hitbox semantiche ampie senza sovrapposizioni; in spazio insufficiente le azioni sono sempre disponibili in elenco/pulsanti.

## 3. Wireframe logici e navigazione
G01 Home: titolo MuffinGotchi, miniatura approvata, frase positiva sul suo stato, un solo pulsante Entra. Non introdurre badge rossi, contatori di urgenza o sostituire riepilogo reale. Attivazione dopo primo ingresso facoltativo; se nascondibile deve restare accessibile da menu. Plus può riordinare tramite HomeLayout. Prima implementazione MG2 isolata e raggiungibile solo da harness/debug, non esporre feature incomplete in produzione.

G02 onboarding: singola pagina con immagine master verificata, testo «Ciao! Questa sarà la nostra casetta», Avanti/Inizia e Salta. Sia Inizia sia Salta creano un profilo una sola volta e aprono Casa; chiudere senza scelta non consuma premio e non crea duplicati. Mini guida contestuale sulla prima interazione, non wizard multipagina. Zero richiesta notifiche, account, API o nome animale.

G03 Casa smartphone, ordine dall'alto:
1. barra: indietro BauBook, MuffinGotchi, saldo biscotti virtuali, impostazioni;
2. riga compatta: livello, barra XP, amicizia (apre dettagli), saldo come collegamento al negozio soltanto quando disponibile;
3. indicatori dei bisogni con icona + percentuale + stato accessibile, tap per dettaglio;
4. scena con Muffin e fumetto breve, oggetti attivi. Niente caroselli o stanze visibili ma bloccate nell'MVP;
5. barra di cura: Cibo, Acqua, Coccole, Gioco, Igiene, Riposa. Su 360dp usare griglia 3x2 o due righe, mai 6 target compressi. Cibo apre vassoio base/speciale; Igiene apre Spazzola e Bagnetto;
6. navigazione separata Casa / Giochi / Armadio / Missioni / Negozio (quando effettivamente disponibili), su schermi stretti raggruppare in menu Altro. Durante MG2 solo accessi funzionanti.
Schermata scrollabile a testo ingrandito/altezza limitata, controlli non coperti da tastiera o safe area; non forzare portrait su web/tablet. Desktop: scena a sinistra, indicatori/azioni a destra, navigazione accessibile anche con Tab.

G04 dettaglio bisogno: bottom sheet/dialog adattivo. Valore, descrizione non sanitaria, azione gratuita pertinente. Nessun prompt a spendere biscotti se bisogno basso. Mostra perché un'azione non serve (es. «Muffin ha già bevuto abbastanza»). Chiudi/back sempre disponibile.

G05 armadio/inventario: tab Cibo, Accessori, Giocattoli, Casa. Anteprima del Muffin con elemento selezionato. Filtri solo se il catalogo lo richiede. Quantità per consumabili, Posseduto/Equipaggiato per permanenti. Equipaggia/Rimuovi, non comprare per errore. Catalogo privo di item compatibile: spiegazione e ritorno a Casa. Niente rivestimenti integri che coprano collare/naso o modifichino il pelo.

G06 negozio: categoria, icona oggetto, nome, prezzo in biscotti, azione Acquista e conferma con saldo residuo. Se saldo insufficiente indicare come ottenere biscotti gratis; se Plus non attivo informare senza interrompere cure. Acquisto e persistenza atomici; saldo e quantità cambiano solo dopo conferma del repository. Posseduto impedisce acquisto duplicate di permanenti.

G07 missioni: tre obiettivi ottenibili con funzioni disponibili; lista con descrizione, progressi, premio, stato (in corso/completata/riscossa). Nessuna missione richiede una registrazione sanitaria reale. Reset visibile nel formato locale del calendario premi definito in MG0. Nessun conto alla rovescia aggressivo, nessuna missione penalizza un'assenza. Riscatto esplicito, non doppio dopo navigazione o riapertura.

G08 giochi: titoli e difficoltà, gioco Memory come primo. Pausa e abbandono senza penali; nessuna stamina obbligatoria per il minigioco. Risultato mostra mosse, tempo facoltativo, guadagno effettivo entro cap, rigioca/torna. Dopo cap libero di giocare con indicazione neutra «Premi di oggi già ottenuti».

G09 impostazioni: modalità vacanza, riduci animazioni (rispetto dell'accessibilità di sistema), gestione audio quando introdotto, notifiche gioco separate e opt-in. Non inserire reset dei progressi nell'MVP; eventuale funzione futura con conferma esplicita e backup preventivo. In vacanza banner sobrio «Muffin si rilassa», pulsante Riprendi. Non modificare la sezione delle notifiche sanitarie.

G10 Family: selettore personale/condiviso con saldi e progressi distinti, anteprima stato e disponibilità. Offline condiviso: segnala se ultimo stato noto e azioni in attesa, non promettere successo definitivo prima della conferma. MG8 separata.

## 4. Interazioni: specifica comportamento
| Trigger | Feedback immediato | Stato persistito | Alternativa accessibile |
|---|---|---|---|
| Tap su testa/naso | sorriso o sorpresa brevi | solo se azione carezza esplicita utile, non tap cosmetici | Coccole |
| Carezza gestuale sulla testa | cuore piccolo, transizione felice | felicità +5, entro limiti XP | Coccole |
| Tap ciotola cibo | vassoio Pappa/Biscotto | nessuno fino a conferma | Cibo |
| Drag pappa verso muso | cue valido e posa mangia | +35 sazietà se utile | Pappa |
| Drag acqua/azione acqua | posa beve o indicatore e schizzi virtuali | +40 idratazione se utile | Acqua |
| Tap pallina | piccola traiettoria e reazione giocosa | +25 felicità, -10 energia se valido | Gioca |
| Tap spazzola / passata | effetto lucido e reazione | +15 igiene, +5 felicità | Spazzola |
| Bagnetto | bolle, poi reazione felice | +60 igiene | Bagnetto |
| Tap cuccia / Riposa | transizione morbida, Zzz grafico UI | sleeping | Riposa |
| Sveglia | risveglio morbido | awake | Sveglia |
| Tap accessorio | anteprima su anchor, non equipaggiato finché confermato | slot aggiornato dopo commit | Equipaggia |

Il feedback di pressione/drag può essere immediato ma successo, quantità e premi devono riflettere commit riuscito. In caso di errore mostrare breve messaggio e Retry, mantenere stato precedente; annullare drag fuori target senza consumare. Un gesto vale una sola azione, anche attraversando la hitbox molte volte. Durante un salvataggio disabilitare soltanto i comandi mutanti pertinenti; non bloccare back. Durante sleeping non svegliare automaticamente: proporre Sveglia. In vacanza richiesto riprendere esplicitamente le cure. Nessuna azione introduce un effetto sulla salute degli animali reali.

Feedback consigliati: 150–250 ms per microtransizioni; reazione 0.8–2 s, durata non vincolante al commit; niente loop vistosi. Riduci movimento sostituisce salto/particelle con dissolvenza o stato statico; nessuna vibrazione/audio obbligatoria. Fumetti una frase breve, frequenza limitata (max uno ogni 15 s per idle, sempre sostituibile da feedback interazione), escludere annunci duplicati al lettore schermo. Testo localizzato, senza incorporazione negli asset.

## 5. Personalità e dialoghi
Muffin è sempre amichevole. La parte cane è affettuosa/giocosa, quella gatto curiosa e un po' furbetta; non sono due personalità separate e non hanno bisogni distinti. Non è un chatbot: le frasi sono locali, contestuali, predefinite, no AI/rete. Nessuna diagnosi, consiglio medico o confusione fra virtuale/reale.
| Stato | Esempio frase IT | Indicazione visiva |
|---|---|---|
| Neutro | «Che facciamo oggi?» | posa neutra |
| Felice | «Che bello stare insieme!» | occhi sorridenti |
| Affamato | «Facciamo una pausa pappa?» | sguardo curioso, niente tristezza estrema |
| Assetato | «Una ciotola d'acqua?» | occhi verso ciotola tramite posa approvata |
| Stanco | «Mi andrebbe un pisolino.» | palpebre basse |
| Sonno | «Zzz…» | dorme, interfaccia scura locale |
| Annoiato | «È il momento della pallina?» | curioso |
| Igiene bassa | «Una spazzolatina?» | neutro/curioso |
| Coccola | «Ancora una coccola!» | felice |
| Rientro dopo assenza | «Bentornato! Ti va di giocare?» | accogliente, indipendentemente da giorni |
| Vacanza | «Ci rilassiamo un po'.» | rilassato |
| Premio | «Evviva, abbiamo completato una missione!» | festeggia |
Mai dire «Mi hai lasciato solo», «Sei in ritardo» o minacciare perdite. Dialoghi solo quando visibile, eventuale notifica separata e opzionale in MG6.

## 6. Inventario asset: evidenze e produzione
Verifiche fisiche effettuate:
- visuals/muffin_master/1000076331.png–1000076337.png risultano in formato JPEG nonostante estensione png; dimensioni prevalentemente 1312×1199, il master 6335 è 1254×1254, la tavola 6337 1536×1024. Non sono asset trasparenti pronti da game.
- Visionati 6331 e 6337: il primo rappresenta Muffin a mezzo busto, espressione malinconica, sfondo azzurro, senza collare visibile e più artigli visibili di quanto consenta il manuale consolidato; 6337 è un collage utile per le pose non per ritaglio. Non usarli come asset finale di gioco senza verifica o correzione.
- assets/muffin_home.webp e muffin_wizard_1.webp e muffin_wizard_2.webp: 640×640 con alpha dichiarato. Sticker 01–03: 512×512 con alpha dichiarato. Alpha e dimensioni non garantiscono scontorno o anatomia corretti; restano candidati, non approvati automaticamente.
- Il manuale impone 3 dita, artigli piccoli soltanto sul lato felino, vibrisse solo feline, collare cucito e medaglia dorata. Prevale sui difetti contingenti di una reference. I candidati generati devono ancora essere controllati uno per uno su questi invarianti, con attenzione particolare alla coerenza dell'anello della medaglietta e alle zampe parzialmente occultate.
- Inventario aggiornato: `assets/muffingotchi/ASSET_STATUS.md`. Tutte le 47 schede P0/P1/P2 del catalogo hanno un candidato; sono presenti 51 PNG con suffisso `_review` (18 varianti espressive/reazioni e 33 asset non-personaggio). I 13 file Muffin preesistenti sono rimasti intatti. I PNG sono sorgenti di revisione, non sono ancora ottimizzati per il bundle e non sono collegati all'app.

### Mapping pose e gate di verifica visuale
La tabella definisce l'uso funzionale e i candidati presenti. Ogni file richiede verifica individuale; i nomi non implicano approvazione.
| ID | Posa | Ruolo | Candidato presente | Gate |
|---|---|---|---|---|
| neutral | neutro/accogliente | idle e fallback | neutral.png, neutral_review.png | confrontare con master e alpha |
| happy | felice | soddisfazione/coccole | happy.png, happy_review.png | controllare fisionomia e collare |
| curious | curioso | noia/suggerimenti | curious.png | confronto master, orientamento |
| sleepy | assonnato | energia bassa | sleepy.png | verificare sguardo e dettagli |
| sleeping | occhi chiusi, testa appoggiata | modalità sonno | sleeping.png | verificare posa e due zampe |
| eating | pappa verso muso | azione cibo | eating.png | controllo dita e presa |
| drinking | beve | azione acqua | drinking.png | controllo dita e accessorio |
| playing | gioca con pallina | gioco | playing.png | controllo dita e oggetto |
| grooming | rilassato durante spazzola | igiene | grooming_review.png | controllo anello, tre dita e spazzola |
| celebratory | festeggia | premi/livello | celebratory.png, celebratory_review.png | confronto espressione e collare |
| thirsty, hungry | espressioni distinte | bisogni | thirsty.png, hungry.png | verificare che comunichino stati diversi |
Il primo prototipo può usare soltanto pose approvate tra neutral/happy/curious/sleepy/sleeping e oggetti separati; se nessuna posa supera la verifica, mostrare una posa neutra verificata con feedback Flutter. Le bozze nuove non cambiano il motore e non vengono usate automaticamente.

### Asset stanza e oggetto
Room base day + layer finestra giorno/notte + tappeti + cucce rear/front + ciotole piene/vuote + oggetti alimentazione/cura/gioco sono presenti come candidati; il catalogo completo è nel file di stato. Gli effetti dinamici (bolle, stelle e cuore) restano widget Flutter. Formati runtime WebP con alpha ove necessario, sfondo opaco; conservare PNG candidati separati. Target iniziale: personaggio 640–1024 px quadrati con anchor numerici, sfondo 1200–1600 px lato lungo, oggetti 256–512 px secondo dimensione su schermo. La risoluzione generata è variabile e va normalizzata dopo approvazione. Verificare a scala reale e non solo su master ingrandito.

### Accessori
Slot proposti: testa, occhiali, collo esterno (es. papillon che non sostituisce medaglia), giocattolo attivo; una item per slot, compatibilità per posa dichiarata. Arredamento: cuccia, tappeto, parete, giocattolo decorativo. Se posa incompatibile, accessorio non disegnato temporaneamente ma resta equipaggiato; non perdere oggetto. Niente drag libero/arredamento arbitrario MVP: posizioni fisse e modifiche catalogate, anteprima reversibile.

### Pipeline e gate
1. Completato: inventario e produzione dei candidati P0/P1/P2; riferimenti specifici in `docs/10_MUFFINGOTCHI_ASSET_PROMPTS.md`.
2. In corso: selezionare una variante canonica neutral e una stanza base; confrontarle con i master, senza usare il collage come sorgente.
3. Definire un sistema unico di scala e punti (muso, testa, collare, zampa, base), bounds e margini per vibrisse/orecchie; verificare ritaglio e alpha.
4. Verificare e approvare singolarmente le pose essenziali: espressione, silhouette, orientamento, tre dita per zampa, artigli solo felini, collare e anello della medaglietta.
5. Verificare compositing day/night, layer fronte/retro, ciotole piene/vuote e anchor degli accessori; registrare gli esiti in un manifest versionato.
6. Dopo l'approvazione: ridimensionare e convertire in WebP, puntare al budget MVP <=8 MB e renderizzare G03 a 360/390/430 dp, tablet e web. Nessun asset approvato viene sovrascritto senza consenso.

## 7. Progressione visuale del mondo (proposta)
Il livello sblocca nuove opzioni di gioco e non incrementa velocità di deterioramento, difficoltà delle cure o costi base. Proposta distribuzione:
- L1: casa, tutte le cure essenziali, pallina, Memory base quando disponibile.
- L2: prima missione/collezione visibile (missioni base comunque disponibili dall'inizio se implementate).
- L3: accessori e decorazioni catalogo base.
- L5: cucina come ambiente distinto dopo MG7.
- L8: camera alternativa dopo MG7.
- L10: giardino e nuovi giochi dopo MG7.
Livelli non sono paywall e non bloccano acquisti base; se un ambiente non esiste ancora, non mostrare lucchetti/teaser finché l'asset e funzionalità non sono consegnati. Soglie solo proposte. Plus amplia estetica e minigiochi, non bisogni/cure, non concede guadagni più veloci; Family aggiunge spazio condiviso. Stagioni, attività e collezioni non richiedono presenza giornaliera; prima versione nessun evento a scadenza con oggetti irripetibili.

## 8. Scenario di collaudo UX (nuovo)
| ID | Scenario | Esito richiesto |
|---|---|---|
| UX01 | Prima apertura senza animali e senza rete, salta tutorial | Casa inizializzata una sola volta |
| UX02 | Tap errato o drag fuori target | nessuna spesa/azione |
| UX03 | Doppia interazione rapida, esci mentre animazione | nessun doppio effetto, commit già avvenuto conservato |
| UX04 | Stato pieno, saldo zero | cure essenziali disponibili quando utili |
| UX05 | Rientro dopo giorni e vacanza | frase non colpevolizzante |
| UX06 | 360 dp e testo 1.6, tastiera + screen reader | tutte azioni raggiungibili, no clip |
| UX07 | Tema scuro/Plus personalizzato, giorno/notte | stati leggibili, pelo/fisionomia invariati |
| UX08 | Accessorio non adatto a posa, cambio outfit | nessuna perdita oggetto o modifica collare |
| UX09 | Nessun minigioco/negozio implementato | nessun pulsante morto |
| UX10 | Rientro a Home e navigazione salute | nessuna interruzione, notifiche sanitarie separate |
| UX11 | App in background o reduce motion | animazioni sospese o statiche, nessuna batteria sprecata |
| UX12 | errore save e retry | feedback coerente con stato realmente persistito |

## 9. Decisioni da validare
1. Stanza unica frontale 2.5D con Muffin al centro (preferita) oppure prima release già con stanze distinte. Per MVP preferita unica.
2. Interazioni oggetto dirette + pulsanti equivalenti (preferita) contro sole azioni tramite menu.
3. Giorno/notte cosmetico (preferito); backend/clock gioco indipendenti dall'estetica.
4. Accessori/arredi a slot con anteprima (preferiti); posizionamento libero fuori MVP.
5. Testo locale predefinito senza AI per dialoghi (preferito).
6. Evoluzione dei livelli introduce oggetti/ambientazioni, non modifica fisicamente Muffin (preferito).
7. Approvazione separata dei candidati grafici e del wireframe finale prima di MG2; la generazione è completata, la selezione finale no.
Queste scelte completano il progetto UX; i parametri MG0 e l'avvio MG1 richiedono conferma. Non sono stati implementati Flutter, minigiochi o render definitivi, né eseguiti test applicativi.
