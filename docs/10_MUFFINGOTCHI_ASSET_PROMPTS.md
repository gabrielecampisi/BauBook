# MuffinGotchi — MG0-C: inventario asset e prompt di produzione
Versione 0.2 — 27 dicembre 2026. **Schede e prompt originali; candidati PNG generati in seguito e tracciati separatamente.**

## Come usare il documento
Per ogni asset è fornito un prompt autonomo da copiare. Allegare al generatore le reference indicate, non soltanto il loro nome o path. Usare il manuale vincolante visuals/muffin_master/muffin.md e i master individuali: non generare pose in tavole, una immagine alla volta.
- P0: indispensabile al prototipo/MVP base; P1: completamento estetico, economia, Home, Memory; P2: espansioni successive.
- Mancante: nessun file dedicato identificato nel repository; Adattamento: esiste una posa candidata ma incorpora segni/accessori o contorni non idonei; Candidato: possibile riuso dopo verifica anatomica/compositiva. Non confondere mancante con non ancora approvato.
- I filename in questa specifica sono le destinazioni canoniche proposte; i candidati PNG correnti usano il suffisso `_review` in `assets/muffingotchi/`. Non sovrascrivere file BauBook preesistenti. Convertire in WebP solo dopo approvazione; registrare dimensione/anchor nel manifest versionato.
- L'ordine originale qui sotto documenta le dipendenze di produzione. La generazione dei candidati P0/P1/P2 è completata; il gate attivo è la revisione del neutral e della stanza, quindi controllo individuale, compositing e ottimizzazione prima dell'integrazione.

## Evidenze inventario
Esaminati visivamente i 30 sticker, Home, wizard 1–6 e donazioni su un foglio di ispezione temporaneo. Candidati più rilevanti: sticker 04 neutro, 07 felice, 06/08 curioso, 22 assonnato, 23 dormiente, 25 sorpresa, 03/10 affetto, 01 festa, 16/17 biscotto, 18 tazza. Gli sticker hanno spesso un bordo bianco ed effetti incorporati; Home e wizard sono più adatti al compositing, ma occorre verificarli a piena risoluzione. La posa con tazza non è una posa neutra per bere acqua e quella con biscotto delle donazioni non rappresenta la pappa base. I master hanno estensione PNG ma sono JPEG non trasparenti; non usarli direttamente come sprite. Nessun asset specifico MuffinGotchi è stato trovato in assets. Inventario basato sul progetto attuale, non su una ricerca esaustiva delle immagini presenti nella Library.

## Indice degli asset
La colonna Stato fotografa l'inventario iniziale precedente alla generazione. Stato corrente e presenza dei candidati sono in `assets/muffingotchi/ASSET_STATUS.md`.
| ID | Priorità | Stato inventario iniziale | File canonico previsto | Reference |
|---|---|---|---|---|
| C01 | P0 | Candidato | `characters/neutral.webp` | assets/muffin_home.webp; master individuali |
| C02 | P0 | Candidato | `characters/happy.webp` | assets/muffin_wizard_3.webp; C01 |
| C03 | P0 | Adattamento | `characters/curious.webp` | assets/stickers/muffin_06.webp o muffin_08.webp; visuals/muffin/muffin_curioso.png; C01 |
| C04 | P0 | Adattamento | `characters/sleepy.webp` | assets/stickers/muffin_22.webp; C01 |
| C05 | P0 | Adattamento | `characters/sleeping.webp` | assets/stickers/muffin_23.webp; C01 |
| C06 | P0 | Mancante | `characters/eating.webp` | C01 e assets/muffin_donazioni.webp come sola reference del gesto |
| C07 | P0 | Mancante | `characters/drinking.webp` | C01 |
| C08 | P0 | Mancante | `characters/playing.webp` | C01; assets/muffin_wizard_5.webp come reference espressiva |
| C09 | P0 | Candidato | `characters/grooming.webp` | assets/muffin_wizard_3.webp; C02 |
| C10 | P1 | Adattamento | `characters/surprised.webp` | assets/stickers/muffin_25.webp; visuals/muffin/sorpreso.png; C01 |
| C11 | P1 | Adattamento | `characters/affectionate.webp` | assets/stickers/muffin_03.webp o muffin_10.webp; C01 |
| C12 | P1 | Adattamento | `characters/celebratory.webp` | assets/stickers/muffin_01.webp o assets/muffin_wizard_6.webp; C01 |
| C13 | P1 | Mancante | `characters/hungry.webp` | C01 |
| C14 | P1 | Mancante | `characters/thirsty.webp` | C01 |
| R01 | P0 | Mancante | `rooms/living_room_base.webp` | C01 per scala e stile; nessun Muffin nell'output |
| R02 | P0 | Mancante | `rooms/window_day.webp` | R01 approvato; apertura finestra |
| R03 | P1 | Mancante | `rooms/window_night.webp` | R02 e R01 approvati |
| F01 | P0 | Mancante | `items/rug_basic.webp` | R01 |
| F02 | P0 | Mancante | `items/bed_basic_full.webp` | R01 e C01 approvati |
| F03 | P0 | Mancante | `items/bed_basic_back.webp` | F02 approvato, stesso canvas |
| F04 | P0 | Mancante | `items/bed_basic_front.webp` | F02 approvato, in coppia con F03 |
| O01 | P0 | Mancante | `items/bowl_food_full.webp` | R01 |
| O02 | P0 | Mancante | `items/bowl_food_empty.webp` | O01 approvato |
| O03 | P0 | Mancante | `items/bowl_water_full.webp` | R01 e O01 per scala |
| O04 | P0 | Mancante | `items/bowl_water_empty.webp` | O03 approvato |
| O05 | P0 | Mancante | `items/toy_ball_basic.webp` | R01 |
| O06 | P0 | Mancante | `items/brush_basic.webp` | R01 |
| O07 | P0 | Mancante | `items/kibble_portion.webp` | O01 |
| O08 | P0 | Mancante | `items/water_drop.webp` | O03 |
| O09 | P0 | Mancante | `items/soap_basic.webp` | R01 |
| O10 | P1 | Mancante | `items/food_cookie_special.webp` | assets/donation_cookie_one.webp solo per confronto, NON riprodurne l'aspetto |
| U01 | P0 | Mancante | `ui/cookie_currency.webp` | Palette BauBook, non usare asset donazioni |
| U02 | P1 | Mancante | `ui/memory_card_back.webp` | R01 e U01 |
| U03 | P1 | Mancante | `ui/muffingotchi_home_badge.webp` | C01 e F02 approvati |
| A01 | P1 | Mancante | `accessories/bow_tie.webp` | C01 approvato, anchor collo esterno |
| A02 | P1 | Mancante | `accessories/glasses.webp` | C01 approvato, posizione esatta occhi |
| A03 | P2 | Mancante | `accessories/hat_basic.webp` | C01 approvato, anchor testa |
| F05 | P1 | Mancante | `items/rug_blue_decor.webp` | F01 approvato |
| F06 | P1 | Mancante | `items/bed_deluxe_full.webp` | F02 approvato |
| F07 | P1 | Mancante | `items/bed_deluxe_back.webp` | F06 approvato |
| F08 | P1 | Mancante | `items/bed_deluxe_front.webp` | F06 approvato |
| R04 | P2 | Mancante | `rooms/kitchen_base.webp` | R01 approvato |
| R05 | P2 | Mancante | `rooms/bedroom_base.webp` | R01 approvato |
| R06 | P2 | Mancante | `rooms/garden_base.webp` | R01 approvato |
| O11 | P2 | Mancante | `items/toy_plush_mouse.webp` | O05 e R06 |
| O12 | P2 | Mancante | `items/toy_rope.webp` | O05 e R06 |
| O13 | P2 | Mancante | `items/agility_hurdle.webp` | R06 approvato |

Totale: **47 schede** — 38 mancanti, 6 adattamenti, 3 candidati a riutilizzo; 25 P0, 15 P1, 7 P2. Le schede Candidato includono un prompt di riserva solo se il riuso non supera il controllo.

## Prompt individuali

### C01 — neutral (P0, Candidato)
**File previsto:** `assets/muffingotchi/characters/neutral.webp`  
**Reference da allegare:** assets/muffin_home.webp; master individuali.

```text
Genera UNA sola illustrazione del medesimo Muffin ufficiale di BauBook, NON una reinterpretazione. Allega i master individuali approvati in visuals/muffin_master/1000076331.png–1000076336.png e il neutral C01 approvato quando disponibile; usa il file di riferimento specifico per la posa, non ritagliare il collage 1000076337.png. Il lato sinistro DELL'OSSERVATORE è canino: pelo crema/dorato mai tigrato, orecchio lungo pendente, occhio rotondo marrone con pupilla rotonda, zampa canina con 3 dita senza artigli. Il lato destro è felino: pelo arancione tigrato, orecchio a punta con interno rosa, occhio giallo-verde con pupilla verticale naturale, vibrisse solo a destra, zampa felina tigrata con 3 dita e piccoli artigli. Naso rosa a cuore, muso bianco-crema, collare blu cucito e medaglietta rotonda dorata a zampa. Esattamente due zampe anteriori, nessuna zampa extra, nessuna zampa posteriore, coda o anatomia umana. Mantieni ciuffo, proporzioni, texture quasi realistica del pelo, geometria del viso, colori, qualità e livello di dettaglio dei master. Non ribaltare mai orizzontalmente il personaggio. Se un riferimento ha difetti anatomici, applica questi vincoli consolidati.

Posa canonica frontale accogliente, sorriso lieve a bocca chiusa, occhi aperti, entrambe le zampe appoggiate sul medesimo piano invisibile. Volto e collare centrati, medaglietta interamente visibile. Nessun oggetto. Questa è la reference di allineamento per tutte le pose successive; genera solo se il candidato non supera il controllo.

Composizione: mezzo busto frontale, stesso ingombro e allineamento di C01, margine libero 8–12% all'intorno (orecchio, baffi e zampe compresi), luce morbida da alto sinistra, nessun bordo di sticker, sfondo realmente trasparente, nessuna scacchiera stampata, nessun testo, lettering, fumetto, simbolo o watermark. Output: singolo PNG RGBA 1024×1024 (o massima risoluzione quadrata disponibile), pronto per esportazione WebP con alpha; nessuna scena incorporata. Evita cartoon piatto, look plastificato, occhi sproporzionati, strisce sul lato canino, artigli sul lato cane e alterazioni del collare.
```

### C02 — happy (P0, Candidato)
**File previsto:** `assets/muffingotchi/characters/happy.webp`  
**Reference da allegare:** assets/muffin_wizard_3.webp; C01.

```text
Genera UNA sola illustrazione del medesimo Muffin ufficiale di BauBook, NON una reinterpretazione. Allega i master individuali approvati in visuals/muffin_master/1000076331.png–1000076336.png e il neutral C01 approvato quando disponibile; usa il file di riferimento specifico per la posa, non ritagliare il collage 1000076337.png. Il lato sinistro DELL'OSSERVATORE è canino: pelo crema/dorato mai tigrato, orecchio lungo pendente, occhio rotondo marrone con pupilla rotonda, zampa canina con 3 dita senza artigli. Il lato destro è felino: pelo arancione tigrato, orecchio a punta con interno rosa, occhio giallo-verde con pupilla verticale naturale, vibrisse solo a destra, zampa felina tigrata con 3 dita e piccoli artigli. Naso rosa a cuore, muso bianco-crema, collare blu cucito e medaglietta rotonda dorata a zampa. Esattamente due zampe anteriori, nessuna zampa extra, nessuna zampa posteriore, coda o anatomia umana. Mantieni ciuffo, proporzioni, texture quasi realistica del pelo, geometria del viso, colori, qualità e livello di dettaglio dei master. Non ribaltare mai orizzontalmente il personaggio. Se un riferimento ha difetti anatomici, applica questi vincoli consolidati.

Stessa inquadratura della posa neutra, occhi chiusi in sorriso sereno, guance rilassate, bocca sorridente chiusa, due zampe appoggiate. Felicità tranquilla, non una risata caricaturale. Niente cuori, stelline o simboli. Non rigenerare se il candidato è approvato.

Composizione: mezzo busto frontale, stesso ingombro e allineamento di C01, margine libero 8–12% all'intorno (orecchio, baffi e zampe compresi), luce morbida da alto sinistra, nessun bordo di sticker, sfondo realmente trasparente, nessuna scacchiera stampata, nessun testo, lettering, fumetto, simbolo o watermark. Output: singolo PNG RGBA 1024×1024 (o massima risoluzione quadrata disponibile), pronto per esportazione WebP con alpha; nessuna scena incorporata. Evita cartoon piatto, look plastificato, occhi sproporzionati, strisce sul lato canino, artigli sul lato cane e alterazioni del collare.
```

### C03 — curious (P0, Adattamento)
**File previsto:** `assets/muffingotchi/characters/curious.webp`  
**Reference da allegare:** assets/stickers/muffin_06.webp o muffin_08.webp; visuals/muffin/muffin_curioso.png; C01.

```text
Genera UNA sola illustrazione del medesimo Muffin ufficiale di BauBook, NON una reinterpretazione. Allega i master individuali approvati in visuals/muffin_master/1000076331.png–1000076336.png e il neutral C01 approvato quando disponibile; usa il file di riferimento specifico per la posa, non ritagliare il collage 1000076337.png. Il lato sinistro DELL'OSSERVATORE è canino: pelo crema/dorato mai tigrato, orecchio lungo pendente, occhio rotondo marrone con pupilla rotonda, zampa canina con 3 dita senza artigli. Il lato destro è felino: pelo arancione tigrato, orecchio a punta con interno rosa, occhio giallo-verde con pupilla verticale naturale, vibrisse solo a destra, zampa felina tigrata con 3 dita e piccoli artigli. Naso rosa a cuore, muso bianco-crema, collare blu cucito e medaglietta rotonda dorata a zampa. Esattamente due zampe anteriori, nessuna zampa extra, nessuna zampa posteriore, coda o anatomia umana. Mantieni ciuffo, proporzioni, texture quasi realistica del pelo, geometria del viso, colori, qualità e livello di dettaglio dei master. Non ribaltare mai orizzontalmente il personaggio. Se un riferimento ha difetti anatomici, applica questi vincoli consolidati.

Curiosità giocosa: una lieve inclinazione della testa e occhi attenti, bocca leggermente dischiusa, eventualmente una delle due zampe anteriori vicino al mento e l'altra appoggiata. Elimina il punto interrogativo, il contorno bianco e ogni effetto grafico esterno; nessuna mano umana.

Composizione: mezzo busto frontale, stesso ingombro e allineamento di C01, margine libero 8–12% all'intorno (orecchio, baffi e zampe compresi), luce morbida da alto sinistra, nessun bordo di sticker, sfondo realmente trasparente, nessuna scacchiera stampata, nessun testo, lettering, fumetto, simbolo o watermark. Output: singolo PNG RGBA 1024×1024 (o massima risoluzione quadrata disponibile), pronto per esportazione WebP con alpha; nessuna scena incorporata. Evita cartoon piatto, look plastificato, occhi sproporzionati, strisce sul lato canino, artigli sul lato cane e alterazioni del collare.
```

### C04 — sleepy (P0, Adattamento)
**File previsto:** `assets/muffingotchi/characters/sleepy.webp`  
**Reference da allegare:** assets/stickers/muffin_22.webp; C01.

```text
Genera UNA sola illustrazione del medesimo Muffin ufficiale di BauBook, NON una reinterpretazione. Allega i master individuali approvati in visuals/muffin_master/1000076331.png–1000076336.png e il neutral C01 approvato quando disponibile; usa il file di riferimento specifico per la posa, non ritagliare il collage 1000076337.png. Il lato sinistro DELL'OSSERVATORE è canino: pelo crema/dorato mai tigrato, orecchio lungo pendente, occhio rotondo marrone con pupilla rotonda, zampa canina con 3 dita senza artigli. Il lato destro è felino: pelo arancione tigrato, orecchio a punta con interno rosa, occhio giallo-verde con pupilla verticale naturale, vibrisse solo a destra, zampa felina tigrata con 3 dita e piccoli artigli. Naso rosa a cuore, muso bianco-crema, collare blu cucito e medaglietta rotonda dorata a zampa. Esattamente due zampe anteriori, nessuna zampa extra, nessuna zampa posteriore, coda o anatomia umana. Mantieni ciuffo, proporzioni, texture quasi realistica del pelo, geometria del viso, colori, qualità e livello di dettaglio dei master. Non ribaltare mai orizzontalmente il personaggio. Se un riferimento ha difetti anatomici, applica questi vincoli consolidati.

Muffin assonnato ma sereno, palpebre pesanti, piccolo sbadiglio naturale, una delle due zampe vicino al muso, l'altra poggiata. Non deve sembrare malato o triste. Rimuovi scritte Zzz, contorno adesivo e simboli.

Composizione: mezzo busto frontale, stesso ingombro e allineamento di C01, margine libero 8–12% all'intorno (orecchio, baffi e zampe compresi), luce morbida da alto sinistra, nessun bordo di sticker, sfondo realmente trasparente, nessuna scacchiera stampata, nessun testo, lettering, fumetto, simbolo o watermark. Output: singolo PNG RGBA 1024×1024 (o massima risoluzione quadrata disponibile), pronto per esportazione WebP con alpha; nessuna scena incorporata. Evita cartoon piatto, look plastificato, occhi sproporzionati, strisce sul lato canino, artigli sul lato cane e alterazioni del collare.
```

### C05 — sleeping (P0, Adattamento)
**File previsto:** `assets/muffingotchi/characters/sleeping.webp`  
**Reference da allegare:** assets/stickers/muffin_23.webp; C01.

```text
Genera UNA sola illustrazione del medesimo Muffin ufficiale di BauBook, NON una reinterpretazione. Allega i master individuali approvati in visuals/muffin_master/1000076331.png–1000076336.png e il neutral C01 approvato quando disponibile; usa il file di riferimento specifico per la posa, non ritagliare il collage 1000076337.png. Il lato sinistro DELL'OSSERVATORE è canino: pelo crema/dorato mai tigrato, orecchio lungo pendente, occhio rotondo marrone con pupilla rotonda, zampa canina con 3 dita senza artigli. Il lato destro è felino: pelo arancione tigrato, orecchio a punta con interno rosa, occhio giallo-verde con pupilla verticale naturale, vibrisse solo a destra, zampa felina tigrata con 3 dita e piccoli artigli. Naso rosa a cuore, muso bianco-crema, collare blu cucito e medaglietta rotonda dorata a zampa. Esattamente due zampe anteriori, nessuna zampa extra, nessuna zampa posteriore, coda o anatomia umana. Mantieni ciuffo, proporzioni, texture quasi realistica del pelo, geometria del viso, colori, qualità e livello di dettaglio dei master. Non ribaltare mai orizzontalmente il personaggio. Se un riferimento ha difetti anatomici, applica questi vincoli consolidati.

Muffin addormentato in pace, entrambi gli occhi chiusi naturalmente, testa appoggiata sulle due zampe vicine, medaglietta visibile per quanto consentito dalla posa, muso morbido. La base delle zampe rimane allineabile alla cuccia. Non disegnare letto, cuscino, corpo inferiore, coda o Zzz: saranno distinti.

Composizione: mezzo busto frontale, stesso ingombro e allineamento di C01, margine libero 8–12% all'intorno (orecchio, baffi e zampe compresi), luce morbida da alto sinistra, nessun bordo di sticker, sfondo realmente trasparente, nessuna scacchiera stampata, nessun testo, lettering, fumetto, simbolo o watermark. Output: singolo PNG RGBA 1024×1024 (o massima risoluzione quadrata disponibile), pronto per esportazione WebP con alpha; nessuna scena incorporata. Evita cartoon piatto, look plastificato, occhi sproporzionati, strisce sul lato canino, artigli sul lato cane e alterazioni del collare.
```

### C06 — eating (P0, Mancante)
**File previsto:** `assets/muffingotchi/characters/eating.webp`  
**Reference da allegare:** C01 e assets/muffin_donazioni.webp come sola reference del gesto.

```text
Genera UNA sola illustrazione del medesimo Muffin ufficiale di BauBook, NON una reinterpretazione. Allega i master individuali approvati in visuals/muffin_master/1000076331.png–1000076336.png e il neutral C01 approvato quando disponibile; usa il file di riferimento specifico per la posa, non ritagliare il collage 1000076337.png. Il lato sinistro DELL'OSSERVATORE è canino: pelo crema/dorato mai tigrato, orecchio lungo pendente, occhio rotondo marrone con pupilla rotonda, zampa canina con 3 dita senza artigli. Il lato destro è felino: pelo arancione tigrato, orecchio a punta con interno rosa, occhio giallo-verde con pupilla verticale naturale, vibrisse solo a destra, zampa felina tigrata con 3 dita e piccoli artigli. Naso rosa a cuore, muso bianco-crema, collare blu cucito e medaglietta rotonda dorata a zampa. Esattamente due zampe anteriori, nessuna zampa extra, nessuna zampa posteriore, coda o anatomia umana. Mantieni ciuffo, proporzioni, texture quasi realistica del pelo, geometria del viso, colori, qualità e livello di dettaglio dei master. Non ribaltare mai orizzontalmente il personaggio. Se un riferimento ha difetti anatomici, applica questi vincoli consolidati.

Muffin mangia una porzione virtuale: espressione soddisfatta, musetto abbassato di pochissimo verso un punto di interazione davanti a sé, bocca in gesto di masticazione, due zampe appoggiate. Non inserire ciotola, cibo, biscotto, tavolo o mano: il cibo verrà animato esternamente. Lascia margine sotto il muso.

Composizione: mezzo busto frontale, stesso ingombro e allineamento di C01, margine libero 8–12% all'intorno (orecchio, baffi e zampe compresi), luce morbida da alto sinistra, nessun bordo di sticker, sfondo realmente trasparente, nessuna scacchiera stampata, nessun testo, lettering, fumetto, simbolo o watermark. Output: singolo PNG RGBA 1024×1024 (o massima risoluzione quadrata disponibile), pronto per esportazione WebP con alpha; nessuna scena incorporata. Evita cartoon piatto, look plastificato, occhi sproporzionati, strisce sul lato canino, artigli sul lato cane e alterazioni del collare.
```

### C07 — drinking (P0, Mancante)
**File previsto:** `assets/muffingotchi/characters/drinking.webp`  
**Reference da allegare:** C01.

```text
Genera UNA sola illustrazione del medesimo Muffin ufficiale di BauBook, NON una reinterpretazione. Allega i master individuali approvati in visuals/muffin_master/1000076331.png–1000076336.png e il neutral C01 approvato quando disponibile; usa il file di riferimento specifico per la posa, non ritagliare il collage 1000076337.png. Il lato sinistro DELL'OSSERVATORE è canino: pelo crema/dorato mai tigrato, orecchio lungo pendente, occhio rotondo marrone con pupilla rotonda, zampa canina con 3 dita senza artigli. Il lato destro è felino: pelo arancione tigrato, orecchio a punta con interno rosa, occhio giallo-verde con pupilla verticale naturale, vibrisse solo a destra, zampa felina tigrata con 3 dita e piccoli artigli. Naso rosa a cuore, muso bianco-crema, collare blu cucito e medaglietta rotonda dorata a zampa. Esattamente due zampe anteriori, nessuna zampa extra, nessuna zampa posteriore, coda o anatomia umana. Mantieni ciuffo, proporzioni, texture quasi realistica del pelo, geometria del viso, colori, qualità e livello di dettaglio dei master. Non ribaltare mai orizzontalmente il personaggio. Se un riferimento ha difetti anatomici, applica questi vincoli consolidati.

Muffin beve virtualmente: viso orientato frontalmente, sguardo dolce verso il basso, piccola lingua rosa naturale appena visibile, due zampe appoggiate. Non deformare il naso a cuore. Non includere liquidi, gocce, ciotola o mano: saranno separati.

Composizione: mezzo busto frontale, stesso ingombro e allineamento di C01, margine libero 8–12% all'intorno (orecchio, baffi e zampe compresi), luce morbida da alto sinistra, nessun bordo di sticker, sfondo realmente trasparente, nessuna scacchiera stampata, nessun testo, lettering, fumetto, simbolo o watermark. Output: singolo PNG RGBA 1024×1024 (o massima risoluzione quadrata disponibile), pronto per esportazione WebP con alpha; nessuna scena incorporata. Evita cartoon piatto, look plastificato, occhi sproporzionati, strisce sul lato canino, artigli sul lato cane e alterazioni del collare.
```

### C08 — playing (P0, Mancante)
**File previsto:** `assets/muffingotchi/characters/playing.webp`  
**Reference da allegare:** C01; assets/muffin_wizard_5.webp come reference espressiva.

```text
Genera UNA sola illustrazione del medesimo Muffin ufficiale di BauBook, NON una reinterpretazione. Allega i master individuali approvati in visuals/muffin_master/1000076331.png–1000076336.png e il neutral C01 approvato quando disponibile; usa il file di riferimento specifico per la posa, non ritagliare il collage 1000076337.png. Il lato sinistro DELL'OSSERVATORE è canino: pelo crema/dorato mai tigrato, orecchio lungo pendente, occhio rotondo marrone con pupilla rotonda, zampa canina con 3 dita senza artigli. Il lato destro è felino: pelo arancione tigrato, orecchio a punta con interno rosa, occhio giallo-verde con pupilla verticale naturale, vibrisse solo a destra, zampa felina tigrata con 3 dita e piccoli artigli. Naso rosa a cuore, muso bianco-crema, collare blu cucito e medaglietta rotonda dorata a zampa. Esattamente due zampe anteriori, nessuna zampa extra, nessuna zampa posteriore, coda o anatomia umana. Mantieni ciuffo, proporzioni, texture quasi realistica del pelo, geometria del viso, colori, qualità e livello di dettaglio dei master. Non ribaltare mai orizzontalmente il personaggio. Se un riferimento ha difetti anatomici, applica questi vincoli consolidati.

Muffin pronto a giocare, sguardo interessato leggermente verso destra senza ruotare o specchiare il personaggio, sorriso aperto con lingua appena visibile; una zampa anteriore può essere sollevata naturalmente mentre l'altra resta appoggiata. Nessuna pallina incorporata o accessorio.

Composizione: mezzo busto frontale, stesso ingombro e allineamento di C01, margine libero 8–12% all'intorno (orecchio, baffi e zampe compresi), luce morbida da alto sinistra, nessun bordo di sticker, sfondo realmente trasparente, nessuna scacchiera stampata, nessun testo, lettering, fumetto, simbolo o watermark. Output: singolo PNG RGBA 1024×1024 (o massima risoluzione quadrata disponibile), pronto per esportazione WebP con alpha; nessuna scena incorporata. Evita cartoon piatto, look plastificato, occhi sproporzionati, strisce sul lato canino, artigli sul lato cane e alterazioni del collare.
```

### C09 — grooming (P0, Candidato)
**File previsto:** `assets/muffingotchi/characters/grooming.webp`  
**Reference da allegare:** assets/muffin_wizard_3.webp; C02.

```text
Genera UNA sola illustrazione del medesimo Muffin ufficiale di BauBook, NON una reinterpretazione. Allega i master individuali approvati in visuals/muffin_master/1000076331.png–1000076336.png e il neutral C01 approvato quando disponibile; usa il file di riferimento specifico per la posa, non ritagliare il collage 1000076337.png. Il lato sinistro DELL'OSSERVATORE è canino: pelo crema/dorato mai tigrato, orecchio lungo pendente, occhio rotondo marrone con pupilla rotonda, zampa canina con 3 dita senza artigli. Il lato destro è felino: pelo arancione tigrato, orecchio a punta con interno rosa, occhio giallo-verde con pupilla verticale naturale, vibrisse solo a destra, zampa felina tigrata con 3 dita e piccoli artigli. Naso rosa a cuore, muso bianco-crema, collare blu cucito e medaglietta rotonda dorata a zampa. Esattamente due zampe anteriori, nessuna zampa extra, nessuna zampa posteriore, coda o anatomia umana. Mantieni ciuffo, proporzioni, texture quasi realistica del pelo, geometria del viso, colori, qualità e livello di dettaglio dei master. Non ribaltare mai orizzontalmente il personaggio. Se un riferimento ha difetti anatomici, applica questi vincoli consolidati.

Muffin rilassato durante la spazzolatura, occhi delicatamente chiusi e sorriso appagato, piccola inclinazione della testa senza modificare le proporzioni. Entrambe le zampe appoggiate. Non includere spazzola, mano, bolle, schiuma o acqua; effetti a parte. Possibile riuso di C02.

Composizione: mezzo busto frontale, stesso ingombro e allineamento di C01, margine libero 8–12% all'intorno (orecchio, baffi e zampe compresi), luce morbida da alto sinistra, nessun bordo di sticker, sfondo realmente trasparente, nessuna scacchiera stampata, nessun testo, lettering, fumetto, simbolo o watermark. Output: singolo PNG RGBA 1024×1024 (o massima risoluzione quadrata disponibile), pronto per esportazione WebP con alpha; nessuna scena incorporata. Evita cartoon piatto, look plastificato, occhi sproporzionati, strisce sul lato canino, artigli sul lato cane e alterazioni del collare.
```

### C10 — surprised (P1, Adattamento)
**File previsto:** `assets/muffingotchi/characters/surprised.webp`  
**Reference da allegare:** assets/stickers/muffin_25.webp; visuals/muffin/sorpreso.png; C01.

```text
Genera UNA sola illustrazione del medesimo Muffin ufficiale di BauBook, NON una reinterpretazione. Allega i master individuali approvati in visuals/muffin_master/1000076331.png–1000076336.png e il neutral C01 approvato quando disponibile; usa il file di riferimento specifico per la posa, non ritagliare il collage 1000076337.png. Il lato sinistro DELL'OSSERVATORE è canino: pelo crema/dorato mai tigrato, orecchio lungo pendente, occhio rotondo marrone con pupilla rotonda, zampa canina con 3 dita senza artigli. Il lato destro è felino: pelo arancione tigrato, orecchio a punta con interno rosa, occhio giallo-verde con pupilla verticale naturale, vibrisse solo a destra, zampa felina tigrata con 3 dita e piccoli artigli. Naso rosa a cuore, muso bianco-crema, collare blu cucito e medaglietta rotonda dorata a zampa. Esattamente due zampe anteriori, nessuna zampa extra, nessuna zampa posteriore, coda o anatomia umana. Mantieni ciuffo, proporzioni, texture quasi realistica del pelo, geometria del viso, colori, qualità e livello di dettaglio dei master. Non ribaltare mai orizzontalmente il personaggio. Se un riferimento ha difetti anatomici, applica questi vincoli consolidati.

Sorpresa allegra dopo un tap sul naso: occhi più aperti ma non ingranditi, bocca a O piccola, orecchie e ciuffo invariati, entrambe le zampe sul bordo invisibile. Rimuovi punti esclamativi, linee gialle e contorno adesivo; nessun sudore o paura.

Composizione: mezzo busto frontale, stesso ingombro e allineamento di C01, margine libero 8–12% all'intorno (orecchio, baffi e zampe compresi), luce morbida da alto sinistra, nessun bordo di sticker, sfondo realmente trasparente, nessuna scacchiera stampata, nessun testo, lettering, fumetto, simbolo o watermark. Output: singolo PNG RGBA 1024×1024 (o massima risoluzione quadrata disponibile), pronto per esportazione WebP con alpha; nessuna scena incorporata. Evita cartoon piatto, look plastificato, occhi sproporzionati, strisce sul lato canino, artigli sul lato cane e alterazioni del collare.
```

### C11 — affectionate (P1, Adattamento)
**File previsto:** `assets/muffingotchi/characters/affectionate.webp`  
**Reference da allegare:** assets/stickers/muffin_03.webp o muffin_10.webp; C01.

```text
Genera UNA sola illustrazione del medesimo Muffin ufficiale di BauBook, NON una reinterpretazione. Allega i master individuali approvati in visuals/muffin_master/1000076331.png–1000076336.png e il neutral C01 approvato quando disponibile; usa il file di riferimento specifico per la posa, non ritagliare il collage 1000076337.png. Il lato sinistro DELL'OSSERVATORE è canino: pelo crema/dorato mai tigrato, orecchio lungo pendente, occhio rotondo marrone con pupilla rotonda, zampa canina con 3 dita senza artigli. Il lato destro è felino: pelo arancione tigrato, orecchio a punta con interno rosa, occhio giallo-verde con pupilla verticale naturale, vibrisse solo a destra, zampa felina tigrata con 3 dita e piccoli artigli. Naso rosa a cuore, muso bianco-crema, collare blu cucito e medaglietta rotonda dorata a zampa. Esattamente due zampe anteriori, nessuna zampa extra, nessuna zampa posteriore, coda o anatomia umana. Mantieni ciuffo, proporzioni, texture quasi realistica del pelo, geometria del viso, colori, qualità e livello di dettaglio dei master. Non ribaltare mai orizzontalmente il personaggio. Se un riferimento ha difetti anatomici, applica questi vincoli consolidati.

Muffin affettuoso durante una carezza: sorriso dolce, occhi socchiusi, postura rilassata con entrambe le zampe ben identificabili e collare visibile. Rimuovi cuore tenuto fra le zampe, cuori fluttuanti, bordo adesivo e altri elementi. Non produrre gesto umano di abbraccio.

Composizione: mezzo busto frontale, stesso ingombro e allineamento di C01, margine libero 8–12% all'intorno (orecchio, baffi e zampe compresi), luce morbida da alto sinistra, nessun bordo di sticker, sfondo realmente trasparente, nessuna scacchiera stampata, nessun testo, lettering, fumetto, simbolo o watermark. Output: singolo PNG RGBA 1024×1024 (o massima risoluzione quadrata disponibile), pronto per esportazione WebP con alpha; nessuna scena incorporata. Evita cartoon piatto, look plastificato, occhi sproporzionati, strisce sul lato canino, artigli sul lato cane e alterazioni del collare.
```

### C12 — celebratory (P1, Adattamento)
**File previsto:** `assets/muffingotchi/characters/celebratory.webp`  
**Reference da allegare:** assets/stickers/muffin_01.webp o assets/muffin_wizard_6.webp; C01.

```text
Genera UNA sola illustrazione del medesimo Muffin ufficiale di BauBook, NON una reinterpretazione. Allega i master individuali approvati in visuals/muffin_master/1000076331.png–1000076336.png e il neutral C01 approvato quando disponibile; usa il file di riferimento specifico per la posa, non ritagliare il collage 1000076337.png. Il lato sinistro DELL'OSSERVATORE è canino: pelo crema/dorato mai tigrato, orecchio lungo pendente, occhio rotondo marrone con pupilla rotonda, zampa canina con 3 dita senza artigli. Il lato destro è felino: pelo arancione tigrato, orecchio a punta con interno rosa, occhio giallo-verde con pupilla verticale naturale, vibrisse solo a destra, zampa felina tigrata con 3 dita e piccoli artigli. Naso rosa a cuore, muso bianco-crema, collare blu cucito e medaglietta rotonda dorata a zampa. Esattamente due zampe anteriori, nessuna zampa extra, nessuna zampa posteriore, coda o anatomia umana. Mantieni ciuffo, proporzioni, texture quasi realistica del pelo, geometria del viso, colori, qualità e livello di dettaglio dei master. Non ribaltare mai orizzontalmente il personaggio. Se un riferimento ha difetti anatomici, applica questi vincoli consolidati.

Muffin festeggia un traguardo: ampio sorriso, occhi chiusi in risata gioiosa naturale, le due sole zampe leggermente sollevate o una sola in saluto, base del busto allineabile. Nessun cappellino, trombetta, coriandolo, stella o parola incorporata: verranno animati separatamente.

Composizione: mezzo busto frontale, stesso ingombro e allineamento di C01, margine libero 8–12% all'intorno (orecchio, baffi e zampe compresi), luce morbida da alto sinistra, nessun bordo di sticker, sfondo realmente trasparente, nessuna scacchiera stampata, nessun testo, lettering, fumetto, simbolo o watermark. Output: singolo PNG RGBA 1024×1024 (o massima risoluzione quadrata disponibile), pronto per esportazione WebP con alpha; nessuna scena incorporata. Evita cartoon piatto, look plastificato, occhi sproporzionati, strisce sul lato canino, artigli sul lato cane e alterazioni del collare.
```

### C13 — hungry (P1, Mancante)
**File previsto:** `assets/muffingotchi/characters/hungry.webp`  
**Reference da allegare:** C01.

```text
Genera UNA sola illustrazione del medesimo Muffin ufficiale di BauBook, NON una reinterpretazione. Allega i master individuali approvati in visuals/muffin_master/1000076331.png–1000076336.png e il neutral C01 approvato quando disponibile; usa il file di riferimento specifico per la posa, non ritagliare il collage 1000076337.png. Il lato sinistro DELL'OSSERVATORE è canino: pelo crema/dorato mai tigrato, orecchio lungo pendente, occhio rotondo marrone con pupilla rotonda, zampa canina con 3 dita senza artigli. Il lato destro è felino: pelo arancione tigrato, orecchio a punta con interno rosa, occhio giallo-verde con pupilla verticale naturale, vibrisse solo a destra, zampa felina tigrata con 3 dita e piccoli artigli. Naso rosa a cuore, muso bianco-crema, collare blu cucito e medaglietta rotonda dorata a zampa. Esattamente due zampe anteriori, nessuna zampa extra, nessuna zampa posteriore, coda o anatomia umana. Mantieni ciuffo, proporzioni, texture quasi realistica del pelo, geometria del viso, colori, qualità e livello di dettaglio dei master. Non ribaltare mai orizzontalmente il personaggio. Se un riferimento ha difetti anatomici, applica questi vincoli consolidati.

Lieve appetito: sguardo curioso e dolce verso la ciotola virtuale sotto il viso, labbra rilassate, espressione di aspettativa. Non disegnare lacrime, costole, sofferenza, cibo incorporato o simboli. Invito positivo, non immagine di abbandono.

Composizione: mezzo busto frontale, stesso ingombro e allineamento di C01, margine libero 8–12% all'intorno (orecchio, baffi e zampe compresi), luce morbida da alto sinistra, nessun bordo di sticker, sfondo realmente trasparente, nessuna scacchiera stampata, nessun testo, lettering, fumetto, simbolo o watermark. Output: singolo PNG RGBA 1024×1024 (o massima risoluzione quadrata disponibile), pronto per esportazione WebP con alpha; nessuna scena incorporata. Evita cartoon piatto, look plastificato, occhi sproporzionati, strisce sul lato canino, artigli sul lato cane e alterazioni del collare.
```

### C14 — thirsty (P1, Mancante)
**File previsto:** `assets/muffingotchi/characters/thirsty.webp`  
**Reference da allegare:** C01.

```text
Genera UNA sola illustrazione del medesimo Muffin ufficiale di BauBook, NON una reinterpretazione. Allega i master individuali approvati in visuals/muffin_master/1000076331.png–1000076336.png e il neutral C01 approvato quando disponibile; usa il file di riferimento specifico per la posa, non ritagliare il collage 1000076337.png. Il lato sinistro DELL'OSSERVATORE è canino: pelo crema/dorato mai tigrato, orecchio lungo pendente, occhio rotondo marrone con pupilla rotonda, zampa canina con 3 dita senza artigli. Il lato destro è felino: pelo arancione tigrato, orecchio a punta con interno rosa, occhio giallo-verde con pupilla verticale naturale, vibrisse solo a destra, zampa felina tigrata con 3 dita e piccoli artigli. Naso rosa a cuore, muso bianco-crema, collare blu cucito e medaglietta rotonda dorata a zampa. Esattamente due zampe anteriori, nessuna zampa extra, nessuna zampa posteriore, coda o anatomia umana. Mantieni ciuffo, proporzioni, texture quasi realistica del pelo, geometria del viso, colori, qualità e livello di dettaglio dei master. Non ribaltare mai orizzontalmente il personaggio. Se un riferimento ha difetti anatomici, applica questi vincoli consolidati.

Muffin desidera acqua: occhi attenti leggermente rivolti verso il basso, bocca appena dischiusa, naso a cuore intatto, due zampe rilassate. Nessuna disidratazione realistica, lingua penzolante, lacrime, gocce o ciotola incorporata. Espressione distinta da quella affamata ma sempre serena.

Composizione: mezzo busto frontale, stesso ingombro e allineamento di C01, margine libero 8–12% all'intorno (orecchio, baffi e zampe compresi), luce morbida da alto sinistra, nessun bordo di sticker, sfondo realmente trasparente, nessuna scacchiera stampata, nessun testo, lettering, fumetto, simbolo o watermark. Output: singolo PNG RGBA 1024×1024 (o massima risoluzione quadrata disponibile), pronto per esportazione WebP con alpha; nessuna scena incorporata. Evita cartoon piatto, look plastificato, occhi sproporzionati, strisce sul lato canino, artigli sul lato cane e alterazioni del collare.
```

### R01 — living room base (P0, Mancante)
**File previsto:** `assets/muffingotchi/rooms/living_room_base.webp`  
**Reference da allegare:** C01 per scala e stile; nessun Muffin nell'output.

```text
Crea un singolo asset grafico di gioco 2.5D per MuffinGotchi, coerente con il design BauBook: illustrazione digitale morbida, dettagli materici realistici ma stilizzati, palette crema calda, blu cielo e oro miele, colori leggibili; prospettiva quasi frontale con lieve vista dall'alto, illuminazione morbida dall'alto a sinistra. Usa il riferimento specifico allegato per geometria, scala e stile.

Crea SOLO il fondale della casetta: stanza accogliente, camera fissa quasi frontale, pavimento in legno miele in prospettiva moderata, parete azzurro pastello, battiscopa crema, finestra con telaio bianco caldo nella parte alta destra e apertura interna piatta azzurra uniforme; piccolo scaffale nella parte alta sinistra. Lascia completamente libero il centro e il 55% inferiore per Muffin, cuccia e oggetti separati. Luce dall'alto a sinistra, materiali delicati, non isometria estrema. Nessuna cuccia, tappeto, ciotola, giocattolo, animale, bambino o persona. Fondale opaco, 4:5 verticale, 1280×1600, riempie il canvas senza bordo.

Nessun testo, watermark, logo, bordo adesivo o scacchiera disegnata nello sfondo. Rispetta inquadratura e formato indicati; un solo asset per file, margine di sicurezza 8–12% se non richiesto diversamente. Per gli asset alpha, output PNG RGBA con trasparenza reale, senza sfondo opaco e senza ombra staccata; esportazione runtime WebP con alpha dopo verifica. Per i fondali opachi, output PNG RGB di partenza e WebP ottimizzato. Non includere interfacce o personaggi salvo richiesta esplicita.
```

### R02 — window day (P0, Mancante)
**File previsto:** `assets/muffingotchi/rooms/window_day.webp`  
**Reference da allegare:** R01 approvato; apertura finestra.

```text
Crea un singolo asset grafico di gioco 2.5D per MuffinGotchi, coerente con il design BauBook: illustrazione digitale morbida, dettagli materici realistici ma stilizzati, palette crema calda, blu cielo e oro miele, colori leggibili; prospettiva quasi frontale con lieve vista dall'alto, illuminazione morbida dall'alto a sinistra. Usa il riferimento specifico allegato per geometria, scala e stile.

Esclusivamente la vista attraverso la finestra: cielo azzurro, due nuvole morbide e accenno di chioma verde nell'angolo inferiore. Stesso orientamento della luce, colori e prospettiva di R01. Nessun telaio, cornice interna, stanza o personaggio; verrà ritagliata da maschera Flutter. 512×512 opaca, margine per ritaglio.

Nessun testo, watermark, logo, bordo adesivo o scacchiera disegnata nello sfondo. Rispetta inquadratura e formato indicati; un solo asset per file, margine di sicurezza 8–12% se non richiesto diversamente. Per gli asset alpha, output PNG RGBA con trasparenza reale, senza sfondo opaco e senza ombra staccata; esportazione runtime WebP con alpha dopo verifica. Per i fondali opachi, output PNG RGB di partenza e WebP ottimizzato. Non includere interfacce o personaggi salvo richiesta esplicita.
```

### R03 — window night (P1, Mancante)
**File previsto:** `assets/muffingotchi/rooms/window_night.webp`  
**Reference da allegare:** R02 e R01 approvati.

```text
Crea un singolo asset grafico di gioco 2.5D per MuffinGotchi, coerente con il design BauBook: illustrazione digitale morbida, dettagli materici realistici ma stilizzati, palette crema calda, blu cielo e oro miele, colori leggibili; prospettiva quasi frontale con lieve vista dall'alto, illuminazione morbida dall'alto a sinistra. Usa il riferimento specifico allegato per geometria, scala e stile.

Usa R02 come riferimento compositivo esatto: medesima posizione di alberi e orizzonte. Sostituisci cielo diurno con blu notte morbido, luna discreta e poche stelle minute; mantieni silhouette alberi. Non aggiungere telaio o mobili. 512×512 opaca, ritagliabile alla stessa apertura R02. La luce interna notturna sarà modulata da Flutter.

Nessun testo, watermark, logo, bordo adesivo o scacchiera disegnata nello sfondo. Rispetta inquadratura e formato indicati; un solo asset per file, margine di sicurezza 8–12% se non richiesto diversamente. Per gli asset alpha, output PNG RGBA con trasparenza reale, senza sfondo opaco e senza ombra staccata; esportazione runtime WebP con alpha dopo verifica. Per i fondali opachi, output PNG RGB di partenza e WebP ottimizzato. Non includere interfacce o personaggi salvo richiesta esplicita.
```

### F01 — rug basic (P0, Mancante)
**File previsto:** `assets/muffingotchi/items/rug_basic.webp`  
**Reference da allegare:** R01.

```text
Crea un singolo asset grafico di gioco 2.5D per MuffinGotchi, coerente con il design BauBook: illustrazione digitale morbida, dettagli materici realistici ma stilizzati, palette crema calda, blu cielo e oro miele, colori leggibili; prospettiva quasi frontale con lieve vista dall'alto, illuminazione morbida dall'alto a sinistra. Usa il riferimento specifico allegato per geometria, scala e stile.

Tappeto ovale soffice crema e azzurro polvere, trama tessile fine, lieve bordo cucito. Vista leggermente dall'alto quasi frontale, coerente con pavimento R01; forma appiattita dalla prospettiva. Un solo tappeto isolato senza pavimento, mobili o ombra estesa. 768×512 orizzontale, alpha.

Nessun testo, watermark, logo, bordo adesivo o scacchiera disegnata nello sfondo. Rispetta inquadratura e formato indicati; un solo asset per file, margine di sicurezza 8–12% se non richiesto diversamente. Per gli asset alpha, output PNG RGBA con trasparenza reale, senza sfondo opaco e senza ombra staccata; esportazione runtime WebP con alpha dopo verifica. Per i fondali opachi, output PNG RGB di partenza e WebP ottimizzato. Non includere interfacce o personaggi salvo richiesta esplicita.
```

### F02 — bed basic full (P0, Mancante)
**File previsto:** `assets/muffingotchi/items/bed_basic_full.webp`  
**Reference da allegare:** R01 e C01 approvati.

```text
Crea un singolo asset grafico di gioco 2.5D per MuffinGotchi, coerente con il design BauBook: illustrazione digitale morbida, dettagli materici realistici ma stilizzati, palette crema calda, blu cielo e oro miele, colori leggibili; prospettiva quasi frontale con lieve vista dall'alto, illuminazione morbida dall'alto a sinistra. Usa il riferimento specifico allegato per geometria, scala e stile.

Cuccia/cuscino a cestino morbido per appoggiare le due zampe di Muffin, tessuto crema con bordo azzurro cucito, apertura ampia, parte posteriore poco alta e bordo anteriore basso. Misure apparenti proporzionate a C01: non coprire muso, medaglietta o zampe. Camera quasi frontale lieve vista dall'alto; separazione visiva fra interno, retro e bordo anteriore. Un oggetto intero isolato, nessun personaggio o pavimento. 768×768 alpha; master di montaggio per F03/F04.

Nessun testo, watermark, logo, bordo adesivo o scacchiera disegnata nello sfondo. Rispetta inquadratura e formato indicati; un solo asset per file, margine di sicurezza 8–12% se non richiesto diversamente. Per gli asset alpha, output PNG RGBA con trasparenza reale, senza sfondo opaco e senza ombra staccata; esportazione runtime WebP con alpha dopo verifica. Per i fondali opachi, output PNG RGB di partenza e WebP ottimizzato. Non includere interfacce o personaggi salvo richiesta esplicita.
```

### F03 — bed basic back (P0, Mancante)
**File previsto:** `assets/muffingotchi/items/bed_basic_back.webp`  
**Reference da allegare:** F02 approvato, stesso canvas.

```text
Crea un singolo asset grafico di gioco 2.5D per MuffinGotchi, coerente con il design BauBook: illustrazione digitale morbida, dettagli materici realistici ma stilizzati, palette crema calda, blu cielo e oro miele, colori leggibili; prospettiva quasi frontale con lieve vista dall'alto, illuminazione morbida dall'alto a sinistra. Usa il riferimento specifico allegato per geometria, scala e stile.

Crea variante per compositing del solo retro, fondo e cuscino della cuccia F02. Elimina il bordo frontale, layer a parte. Mantieni IDENTICI posizione, prospettiva, profilo, scala, colori, cuciture e canvas 768×768; non ricentrare o zoomare. Zone rimosse realmente trasparenti, non ridisegnate. Nessun oggetto aggiuntivo.

Nessun testo, watermark, logo, bordo adesivo o scacchiera disegnata nello sfondo. Rispetta inquadratura e formato indicati; un solo asset per file, margine di sicurezza 8–12% se non richiesto diversamente. Per gli asset alpha, output PNG RGBA con trasparenza reale, senza sfondo opaco e senza ombra staccata; esportazione runtime WebP con alpha dopo verifica. Per i fondali opachi, output PNG RGB di partenza e WebP ottimizzato. Non includere interfacce o personaggi salvo richiesta esplicita.
```

### F04 — bed basic front (P0, Mancante)
**File previsto:** `assets/muffingotchi/items/bed_basic_front.webp`  
**Reference da allegare:** F02 approvato, in coppia con F03.

```text
Crea un singolo asset grafico di gioco 2.5D per MuffinGotchi, coerente con il design BauBook: illustrazione digitale morbida, dettagli materici realistici ma stilizzati, palette crema calda, blu cielo e oro miele, colori leggibili; prospettiva quasi frontale con lieve vista dall'alto, illuminazione morbida dall'alto a sinistra. Usa il riferimento specifico allegato per geometria, scala e stile.

Isola esclusivamente il bordo anteriore basso della cuccia F02, tessuto imbottito, cucitura e sagoma originali. Nessun retro, cuscino o pavimento. Stesso canvas 768×768 e collocazione originaria, senza ricentrare o cambiare angolo; tutto il resto alpha. Sovrapposto a F03 deve ricomporre F02 con Muffin inseribile fra i due livelli.

Nessun testo, watermark, logo, bordo adesivo o scacchiera disegnata nello sfondo. Rispetta inquadratura e formato indicati; un solo asset per file, margine di sicurezza 8–12% se non richiesto diversamente. Per gli asset alpha, output PNG RGBA con trasparenza reale, senza sfondo opaco e senza ombra staccata; esportazione runtime WebP con alpha dopo verifica. Per i fondali opachi, output PNG RGB di partenza e WebP ottimizzato. Non includere interfacce o personaggi salvo richiesta esplicita.
```

### O01 — bowl food full (P0, Mancante)
**File previsto:** `assets/muffingotchi/items/bowl_food_full.webp`  
**Reference da allegare:** R01.

```text
Crea un singolo asset grafico di gioco 2.5D per MuffinGotchi, coerente con il design BauBook: illustrazione digitale morbida, dettagli materici realistici ma stilizzati, palette crema calda, blu cielo e oro miele, colori leggibili; prospettiva quasi frontale con lieve vista dall'alto, illuminazione morbida dall'alto a sinistra. Usa il riferimento specifico allegato per geometria, scala e stile.

Ciotola bassa arrotondata per pappa virtuale, ceramica crema con fascia dorata e piccolo rilievo a zampa senza testo. Interno visibile con crocchette stilizzate marrone caldo, pochi dettagli leggibili a 48 dp. Vista quasi frontale inclinata dall'alto. Un solo oggetto senza ombra estesa, pavimento, animale o cibo fuori. 512×512 alpha.

Nessun testo, watermark, logo, bordo adesivo o scacchiera disegnata nello sfondo. Rispetta inquadratura e formato indicati; un solo asset per file, margine di sicurezza 8–12% se non richiesto diversamente. Per gli asset alpha, output PNG RGBA con trasparenza reale, senza sfondo opaco e senza ombra staccata; esportazione runtime WebP con alpha dopo verifica. Per i fondali opachi, output PNG RGB di partenza e WebP ottimizzato. Non includere interfacce o personaggi salvo richiesta esplicita.
```

### O02 — bowl food empty (P0, Mancante)
**File previsto:** `assets/muffingotchi/items/bowl_food_empty.webp`  
**Reference da allegare:** O01 approvato.

```text
Crea un singolo asset grafico di gioco 2.5D per MuffinGotchi, coerente con il design BauBook: illustrazione digitale morbida, dettagli materici realistici ma stilizzati, palette crema calda, blu cielo e oro miele, colori leggibili; prospettiva quasi frontale con lieve vista dall'alto, illuminazione morbida dall'alto a sinistra. Usa il riferimento specifico allegato per geometria, scala e stile.

Medesima ciotola O01 esatta in identica posizione, scala, prospettiva, canvas 512×512 e luce: rimuovi esclusivamente le crocchette mostrando il fondo interno in ceramica. Mantieni bordo, fascia e rilievo invariati; non modificare silhouette. Alpha fuori oggetto.

Nessun testo, watermark, logo, bordo adesivo o scacchiera disegnata nello sfondo. Rispetta inquadratura e formato indicati; un solo asset per file, margine di sicurezza 8–12% se non richiesto diversamente. Per gli asset alpha, output PNG RGBA con trasparenza reale, senza sfondo opaco e senza ombra staccata; esportazione runtime WebP con alpha dopo verifica. Per i fondali opachi, output PNG RGB di partenza e WebP ottimizzato. Non includere interfacce o personaggi salvo richiesta esplicita.
```

### O03 — bowl water full (P0, Mancante)
**File previsto:** `assets/muffingotchi/items/bowl_water_full.webp`  
**Reference da allegare:** R01 e O01 per scala.

```text
Crea un singolo asset grafico di gioco 2.5D per MuffinGotchi, coerente con il design BauBook: illustrazione digitale morbida, dettagli materici realistici ma stilizzati, palette crema calda, blu cielo e oro miele, colori leggibili; prospettiva quasi frontale con lieve vista dall'alto, illuminazione morbida dall'alto a sinistra. Usa il riferimento specifico allegato per geometria, scala e stile.

Ciotola bassa arrotondata in ceramica azzurro polvere con bordino crema e piccolo rilievo goccia, riempita di acqua trasparente celeste chiaro, riflesso morbido e superficie calma; visuale leggermente dall'alto, stessa scala di O01. Niente schizzi, animali o pavimento. 512×512 alpha.

Nessun testo, watermark, logo, bordo adesivo o scacchiera disegnata nello sfondo. Rispetta inquadratura e formato indicati; un solo asset per file, margine di sicurezza 8–12% se non richiesto diversamente. Per gli asset alpha, output PNG RGBA con trasparenza reale, senza sfondo opaco e senza ombra staccata; esportazione runtime WebP con alpha dopo verifica. Per i fondali opachi, output PNG RGB di partenza e WebP ottimizzato. Non includere interfacce o personaggi salvo richiesta esplicita.
```

### O04 — bowl water empty (P0, Mancante)
**File previsto:** `assets/muffingotchi/items/bowl_water_empty.webp`  
**Reference da allegare:** O03 approvato.

```text
Crea un singolo asset grafico di gioco 2.5D per MuffinGotchi, coerente con il design BauBook: illustrazione digitale morbida, dettagli materici realistici ma stilizzati, palette crema calda, blu cielo e oro miele, colori leggibili; prospettiva quasi frontale con lieve vista dall'alto, illuminazione morbida dall'alto a sinistra. Usa il riferimento specifico allegato per geometria, scala e stile.

Stessa identica ciotola O03, medesima posizione nel canvas 512×512, angolo, scala, palette e rilievo. Rimuovi solo l'acqua, mostrando la ceramica interna; nessun residuo, nessuna alterazione della silhouette. Alpha fuori oggetto.

Nessun testo, watermark, logo, bordo adesivo o scacchiera disegnata nello sfondo. Rispetta inquadratura e formato indicati; un solo asset per file, margine di sicurezza 8–12% se non richiesto diversamente. Per gli asset alpha, output PNG RGBA con trasparenza reale, senza sfondo opaco e senza ombra staccata; esportazione runtime WebP con alpha dopo verifica. Per i fondali opachi, output PNG RGB di partenza e WebP ottimizzato. Non includere interfacce o personaggi salvo richiesta esplicita.
```

### O05 — toy ball basic (P0, Mancante)
**File previsto:** `assets/muffingotchi/items/toy_ball_basic.webp`  
**Reference da allegare:** R01.

```text
Crea un singolo asset grafico di gioco 2.5D per MuffinGotchi, coerente con il design BauBook: illustrazione digitale morbida, dettagli materici realistici ma stilizzati, palette crema calda, blu cielo e oro miele, colori leggibili; prospettiva quasi frontale con lieve vista dall'alto, illuminazione morbida dall'alto a sinistra. Usa il riferimento specifico allegato per geometria, scala e stile.

Una pallina giocattolo morbida, azzurro pastello e crema con sottile cucitura, diametro piccolo rispetto alle ciotole. Prospettiva coerente con la stanza, luce morbida in alto a sinistra, superficie tessile dettagliata. Un oggetto isolato, niente mani, personaggio, sfondo o scie. 512×512 alpha.

Nessun testo, watermark, logo, bordo adesivo o scacchiera disegnata nello sfondo. Rispetta inquadratura e formato indicati; un solo asset per file, margine di sicurezza 8–12% se non richiesto diversamente. Per gli asset alpha, output PNG RGBA con trasparenza reale, senza sfondo opaco e senza ombra staccata; esportazione runtime WebP con alpha dopo verifica. Per i fondali opachi, output PNG RGB di partenza e WebP ottimizzato. Non includere interfacce o personaggi salvo richiesta esplicita.
```

### O06 — brush basic (P0, Mancante)
**File previsto:** `assets/muffingotchi/items/brush_basic.webp`  
**Reference da allegare:** R01.

```text
Crea un singolo asset grafico di gioco 2.5D per MuffinGotchi, coerente con il design BauBook: illustrazione digitale morbida, dettagli materici realistici ma stilizzati, palette crema calda, blu cielo e oro miele, colori leggibili; prospettiva quasi frontale con lieve vista dall'alto, illuminazione morbida dall'alto a sinistra. Usa il riferimento specifico allegato per geometria, scala e stile.

Singola spazzola per pelo di fantasia sicura, manico arrotondato in legno miele e parte ovale azzurro pastello, setole morbide corte non appuntite. Angolo tre quarti leggero, leggibile a 48 dp, luce da alto sinistra. Senza animale, mano, pavimento, capelli. 512×512 alpha.

Nessun testo, watermark, logo, bordo adesivo o scacchiera disegnata nello sfondo. Rispetta inquadratura e formato indicati; un solo asset per file, margine di sicurezza 8–12% se non richiesto diversamente. Per gli asset alpha, output PNG RGBA con trasparenza reale, senza sfondo opaco e senza ombra staccata; esportazione runtime WebP con alpha dopo verifica. Per i fondali opachi, output PNG RGB di partenza e WebP ottimizzato. Non includere interfacce o personaggi salvo richiesta esplicita.
```

### O07 — kibble portion (P0, Mancante)
**File previsto:** `assets/muffingotchi/items/kibble_portion.webp`  
**Reference da allegare:** O01.

```text
Crea un singolo asset grafico di gioco 2.5D per MuffinGotchi, coerente con il design BauBook: illustrazione digitale morbida, dettagli materici realistici ma stilizzati, palette crema calda, blu cielo e oro miele, colori leggibili; prospettiva quasi frontale con lieve vista dall'alto, illuminazione morbida dall'alto a sinistra. Usa il riferimento specifico allegato per geometria, scala e stile.

Piccola manciata ordinata di 5–7 crocchette stilizzate marrone dorato, forme tonde irregolari, texture delicata, vista leggermente dall'alto, singolo gruppo compatto per animazione drag verso il muso. Nessuna ciotola, mano, confezione o sfondo. 512×512 alpha.

Nessun testo, watermark, logo, bordo adesivo o scacchiera disegnata nello sfondo. Rispetta inquadratura e formato indicati; un solo asset per file, margine di sicurezza 8–12% se non richiesto diversamente. Per gli asset alpha, output PNG RGBA con trasparenza reale, senza sfondo opaco e senza ombra staccata; esportazione runtime WebP con alpha dopo verifica. Per i fondali opachi, output PNG RGB di partenza e WebP ottimizzato. Non includere interfacce o personaggi salvo richiesta esplicita.
```

### O08 — water drop (P0, Mancante)
**File previsto:** `assets/muffingotchi/items/water_drop.webp`  
**Reference da allegare:** O03.

```text
Crea un singolo asset grafico di gioco 2.5D per MuffinGotchi, coerente con il design BauBook: illustrazione digitale morbida, dettagli materici realistici ma stilizzati, palette crema calda, blu cielo e oro miele, colori leggibili; prospettiva quasi frontale con lieve vista dall'alto, illuminazione morbida dall'alto a sinistra. Usa il riferimento specifico allegato per geometria, scala e stile.

Singola goccia d'acqua stilizzata azzurro chiaro traslucido, forma morbida e riflesso delicato, volume 2.5D coerente con O03. Leggibile anche a 32 dp, niente schizzi secondari, ombre estese o contorni pesanti. 256×256 alpha.

Nessun testo, watermark, logo, bordo adesivo o scacchiera disegnata nello sfondo. Rispetta inquadratura e formato indicati; un solo asset per file, margine di sicurezza 8–12% se non richiesto diversamente. Per gli asset alpha, output PNG RGBA con trasparenza reale, senza sfondo opaco e senza ombra staccata; esportazione runtime WebP con alpha dopo verifica. Per i fondali opachi, output PNG RGB di partenza e WebP ottimizzato. Non includere interfacce o personaggi salvo richiesta esplicita.
```

### O09 — soap basic (P0, Mancante)
**File previsto:** `assets/muffingotchi/items/soap_basic.webp`  
**Reference da allegare:** R01.

```text
Crea un singolo asset grafico di gioco 2.5D per MuffinGotchi, coerente con il design BauBook: illustrazione digitale morbida, dettagli materici realistici ma stilizzati, palette crema calda, blu cielo e oro miele, colori leggibili; prospettiva quasi frontale con lieve vista dall'alto, illuminazione morbida dall'alto a sinistra. Usa il riferimento specifico allegato per geometria, scala e stile.

Piccola saponetta virtuale color crema con portasapone azzurro, forme dolci e morbide, rilievo semplice senza marchi né testo. Vista quasi frontale con lieve inclinazione dall'alto, singolo gruppo compatto; non generare bolle, acqua, mano, animale o pavimento. 512×512 alpha.

Nessun testo, watermark, logo, bordo adesivo o scacchiera disegnata nello sfondo. Rispetta inquadratura e formato indicati; un solo asset per file, margine di sicurezza 8–12% se non richiesto diversamente. Per gli asset alpha, output PNG RGBA con trasparenza reale, senza sfondo opaco e senza ombra staccata; esportazione runtime WebP con alpha dopo verifica. Per i fondali opachi, output PNG RGB di partenza e WebP ottimizzato. Non includere interfacce o personaggi salvo richiesta esplicita.
```

### O10 — food cookie special (P1, Mancante)
**File previsto:** `assets/muffingotchi/items/food_cookie_special.webp`  
**Reference da allegare:** assets/donation_cookie_one.webp solo per confronto, NON riprodurne l'aspetto.

```text
Crea un singolo asset grafico di gioco 2.5D per MuffinGotchi, coerente con il design BauBook: illustrazione digitale morbida, dettagli materici realistici ma stilizzati, palette crema calda, blu cielo e oro miele, colori leggibili; prospettiva quasi frontale con lieve vista dall'alto, illuminazione morbida dall'alto a sinistra. Usa il riferimento specifico allegato per geometria, scala e stile.

Piccolo biscotto virtuale da mangiare nel gioco, ovale con rilievo a cuore sottile e piccoli puntini, dorato chiaro, texture granulosa delicata. Diverso dal biscotto a osso delle donazioni e dalla moneta del gioco; non suggerire acquisto reale. Singolo biscotto isolato senza piatto, valuta, prezzo o mano. 512×512 alpha.

Nessun testo, watermark, logo, bordo adesivo o scacchiera disegnata nello sfondo. Rispetta inquadratura e formato indicati; un solo asset per file, margine di sicurezza 8–12% se non richiesto diversamente. Per gli asset alpha, output PNG RGBA con trasparenza reale, senza sfondo opaco e senza ombra staccata; esportazione runtime WebP con alpha dopo verifica. Per i fondali opachi, output PNG RGB di partenza e WebP ottimizzato. Non includere interfacce o personaggi salvo richiesta esplicita.
```

### U01 — cookie currency (P0, Mancante)
**File previsto:** `assets/muffingotchi/ui/cookie_currency.webp`  
**Reference da allegare:** Palette BauBook, non usare asset donazioni.

```text
Crea un singolo asset grafico di gioco 2.5D per MuffinGotchi, coerente con il design BauBook: illustrazione digitale morbida, dettagli materici realistici ma stilizzati, palette crema calda, blu cielo e oro miele, colori leggibili; prospettiva quasi frontale con lieve vista dall'alto, illuminazione morbida dall'alto a sinistra. Usa il riferimento specifico allegato per geometria, scala e stile.

Icona di valuta virtuale a forma di gettone-biscotto rotondo dorato, bordo appena rialzato, al centro rilievo a zampa, leggibile a 24 dp. Distinta dal biscotto a osso delle donazioni e dal consumabile O10. Nessun simbolo euro, prezzo, cifra o brillantezza eccessiva. 256×256 alpha.

Nessun testo, watermark, logo, bordo adesivo o scacchiera disegnata nello sfondo. Rispetta inquadratura e formato indicati; un solo asset per file, margine di sicurezza 8–12% se non richiesto diversamente. Per gli asset alpha, output PNG RGBA con trasparenza reale, senza sfondo opaco e senza ombra staccata; esportazione runtime WebP con alpha dopo verifica. Per i fondali opachi, output PNG RGB di partenza e WebP ottimizzato. Non includere interfacce o personaggi salvo richiesta esplicita.
```

### U02 — memory card back (P1, Mancante)
**File previsto:** `assets/muffingotchi/ui/memory_card_back.webp`  
**Reference da allegare:** R01 e U01.

```text
Crea un singolo asset grafico di gioco 2.5D per MuffinGotchi, coerente con il design BauBook: illustrazione digitale morbida, dettagli materici realistici ma stilizzati, palette crema calda, blu cielo e oro miele, colori leggibili; prospettiva quasi frontale con lieve vista dall'alto, illuminazione morbida dall'alto a sinistra. Usa il riferimento specifico allegato per geometria, scala e stile.

Retro di una singola carta da Memory, formato 3:4 con angoli arrotondati, base crema, bordo azzurro cucito e simbolo zampa dorato centrale. Motivo delicato non direzionale, niente testo, numeri, animali. Stessa carta riutilizzata per tutte le coppie. 384×512, alpha fuori carta, senza ombra estesa.

Nessun testo, watermark, logo, bordo adesivo o scacchiera disegnata nello sfondo. Rispetta inquadratura e formato indicati; un solo asset per file, margine di sicurezza 8–12% se non richiesto diversamente. Per gli asset alpha, output PNG RGBA con trasparenza reale, senza sfondo opaco e senza ombra staccata; esportazione runtime WebP con alpha dopo verifica. Per i fondali opachi, output PNG RGB di partenza e WebP ottimizzato. Non includere interfacce o personaggi salvo richiesta esplicita.
```

### U03 — muffingotchi home badge (P1, Mancante)
**File previsto:** `assets/muffingotchi/ui/muffingotchi_home_badge.webp`  
**Reference da allegare:** C01 e F02 approvati.

```text
Genera UNA sola illustrazione del medesimo Muffin ufficiale di BauBook, NON una reinterpretazione. Allega i master individuali approvati in visuals/muffin_master/1000076331.png–1000076336.png e il neutral C01 approvato quando disponibile; usa il file di riferimento specifico per la posa, non ritagliare il collage 1000076337.png. Il lato sinistro DELL'OSSERVATORE è canino: pelo crema/dorato mai tigrato, orecchio lungo pendente, occhio rotondo marrone con pupilla rotonda, zampa canina con 3 dita senza artigli. Il lato destro è felino: pelo arancione tigrato, orecchio a punta con interno rosa, occhio giallo-verde con pupilla verticale naturale, vibrisse solo a destra, zampa felina tigrata con 3 dita e piccoli artigli. Naso rosa a cuore, muso bianco-crema, collare blu cucito e medaglietta rotonda dorata a zampa. Esattamente due zampe anteriori, nessuna zampa extra, nessuna zampa posteriore, coda o anatomia umana. Mantieni ciuffo, proporzioni, texture quasi realistica del pelo, geometria del viso, colori, qualità e livello di dettaglio dei master. Non ribaltare mai orizzontalmente il personaggio. Se un riferimento ha difetti anatomici, applica questi vincoli consolidati.

Mini-illustrazione della funzione: Muffin C01 a mezzo busto si appoggia con entrambe le zampe al bordo della cuccia F02 crema/azzurra; sorriso gentile, piccolo giocattolo discreto accanto alla cuccia. Rispetta tutti gli invarianti anatomici di C01. Nessuna stanza intera, testo, logo, contorno adesivo, altri animali. 768×768 alpha per scheda Home.

Rispetta il formato e l'alpha indicati. Nessun elemento UI, testo o watermark.
```

### A01 — bow tie (P1, Mancante)
**File previsto:** `assets/muffingotchi/accessories/bow_tie.webp`  
**Reference da allegare:** C01 approvato, anchor collo esterno.

```text
Crea un singolo asset grafico di gioco 2.5D per MuffinGotchi, coerente con il design BauBook: illustrazione digitale morbida, dettagli materici realistici ma stilizzati, palette crema calda, blu cielo e oro miele, colori leggibili; prospettiva quasi frontale con lieve vista dall'alto, illuminazione morbida dall'alto a sinistra. Usa il riferimento specifico allegato per geometria, scala e stile.

Singolo papillon piccolo rosso corallo tenue con tessuto morbido e cucitura, frontale, simmetrico e leggibile a dimensione ridotta. Proporzionato al collo di C01 ma posizionabile lateralmente/alto in modo che collare blu e medaglietta restino visibili. Non disegnare Muffin, collare, zampa, nastro pendente o sfondo. 512×512 alpha.

Nessun testo, watermark, logo, bordo adesivo o scacchiera disegnata nello sfondo. Rispetta inquadratura e formato indicati; un solo asset per file, margine di sicurezza 8–12% se non richiesto diversamente. Per gli asset alpha, output PNG RGBA con trasparenza reale, senza sfondo opaco e senza ombra staccata; esportazione runtime WebP con alpha dopo verifica. Per i fondali opachi, output PNG RGB di partenza e WebP ottimizzato. Non includere interfacce o personaggi salvo richiesta esplicita.
```

### A02 — glasses (P1, Mancante)
**File previsto:** `assets/muffingotchi/accessories/glasses.webp`  
**Reference da allegare:** C01 approvato, posizione esatta occhi.

```text
Crea un singolo asset grafico di gioco 2.5D per MuffinGotchi, coerente con il design BauBook: illustrazione digitale morbida, dettagli materici realistici ma stilizzati, palette crema calda, blu cielo e oro miele, colori leggibili; prospettiva quasi frontale con lieve vista dall'alto, illuminazione morbida dall'alto a sinistra. Usa il riferimento specifico allegato per geometria, scala e stile.

Occhiali da sapientone rotondi, montatura sottile marrone caldo con ponte delicato, dimensionata sull'asimmetria degli occhi ufficiali. Vista frontale, aste corte solo se visibili, lenti trasparenti senza dominante cromatica, non coprire naso a cuore o vibrisse. Nessun volto, personaggio, riflesso opaco o sfondo. 768×512 alpha anche nelle lenti.

Nessun testo, watermark, logo, bordo adesivo o scacchiera disegnata nello sfondo. Rispetta inquadratura e formato indicati; un solo asset per file, margine di sicurezza 8–12% se non richiesto diversamente. Per gli asset alpha, output PNG RGBA con trasparenza reale, senza sfondo opaco e senza ombra staccata; esportazione runtime WebP con alpha dopo verifica. Per i fondali opachi, output PNG RGB di partenza e WebP ottimizzato. Non includere interfacce o personaggi salvo richiesta esplicita.
```

### A03 — hat basic (P2, Mancante)
**File previsto:** `assets/muffingotchi/accessories/hat_basic.webp`  
**Reference da allegare:** C01 approvato, anchor testa.

```text
Crea un singolo asset grafico di gioco 2.5D per MuffinGotchi, coerente con il design BauBook: illustrazione digitale morbida, dettagli materici realistici ma stilizzati, palette crema calda, blu cielo e oro miele, colori leggibili; prospettiva quasi frontale con lieve vista dall'alto, illuminazione morbida dall'alto a sinistra. Usa il riferimento specifico allegato per geometria, scala e stile.

Cappellino da festa piccolo azzurro/crema con pompon dorato, leggermente inclinato per stare sul ciuffo senza coprire o deformare orecchio pendente o felino. Vista frontale, un oggetto isolato. Senza Muffin, corde, stelle, coriandoli o sfondo. 512×512 alpha.

Nessun testo, watermark, logo, bordo adesivo o scacchiera disegnata nello sfondo. Rispetta inquadratura e formato indicati; un solo asset per file, margine di sicurezza 8–12% se non richiesto diversamente. Per gli asset alpha, output PNG RGBA con trasparenza reale, senza sfondo opaco e senza ombra staccata; esportazione runtime WebP con alpha dopo verifica. Per i fondali opachi, output PNG RGB di partenza e WebP ottimizzato. Non includere interfacce o personaggi salvo richiesta esplicita.
```

### F05 — rug blue decor (P1, Mancante)
**File previsto:** `assets/muffingotchi/items/rug_blue_decor.webp`  
**Reference da allegare:** F01 approvato.

```text
Crea un singolo asset grafico di gioco 2.5D per MuffinGotchi, coerente con il design BauBook: illustrazione digitale morbida, dettagli materici realistici ma stilizzati, palette crema calda, blu cielo e oro miele, colori leggibili; prospettiva quasi frontale con lieve vista dall'alto, illuminazione morbida dall'alto a sinistra. Usa il riferimento specifico allegato per geometria, scala e stile.

Versione decorativa acquistabile del tappeto F01, identica dimensione apparente, prospettiva e canvas 768×512. Cambia solo colore in azzurro più intenso e motivo discreto a stelline crema, tessuto e cuciture coerenti. Nessun elemento fisso della stanza. Alpha fuori sagoma.

Nessun testo, watermark, logo, bordo adesivo o scacchiera disegnata nello sfondo. Rispetta inquadratura e formato indicati; un solo asset per file, margine di sicurezza 8–12% se non richiesto diversamente. Per gli asset alpha, output PNG RGBA con trasparenza reale, senza sfondo opaco e senza ombra staccata; esportazione runtime WebP con alpha dopo verifica. Per i fondali opachi, output PNG RGB di partenza e WebP ottimizzato. Non includere interfacce o personaggi salvo richiesta esplicita.
```

### F06 — bed deluxe full (P1, Mancante)
**File previsto:** `assets/muffingotchi/items/bed_deluxe_full.webp`  
**Reference da allegare:** F02 approvato.

```text
Crea un singolo asset grafico di gioco 2.5D per MuffinGotchi, coerente con il design BauBook: illustrazione digitale morbida, dettagli materici realistici ma stilizzati, palette crema calda, blu cielo e oro miele, colori leggibili; prospettiva quasi frontale con lieve vista dall'alto, illuminazione morbida dall'alto a sinistra. Usa il riferimento specifico allegato per geometria, scala e stile.

Cuccia premium estetica dal medesimo ingombro e angolazione di F02: imbottitura crema, tessuto dorato tenue con impunture raffinate e cuscino azzurro, bordo basso per non nascondere le zampe o medaglietta. Non renderla un trono enorme; differenze solo estetiche. 768×768 alpha, stessa posizione nel canvas F02.

Nessun testo, watermark, logo, bordo adesivo o scacchiera disegnata nello sfondo. Rispetta inquadratura e formato indicati; un solo asset per file, margine di sicurezza 8–12% se non richiesto diversamente. Per gli asset alpha, output PNG RGBA con trasparenza reale, senza sfondo opaco e senza ombra staccata; esportazione runtime WebP con alpha dopo verifica. Per i fondali opachi, output PNG RGB di partenza e WebP ottimizzato. Non includere interfacce o personaggi salvo richiesta esplicita.
```

### F07 — bed deluxe back (P1, Mancante)
**File previsto:** `assets/muffingotchi/items/bed_deluxe_back.webp`  
**Reference da allegare:** F06 approvato.

```text
Crea un singolo asset grafico di gioco 2.5D per MuffinGotchi, coerente con il design BauBook: illustrazione digitale morbida, dettagli materici realistici ma stilizzati, palette crema calda, blu cielo e oro miele, colori leggibili; prospettiva quasi frontale con lieve vista dall'alto, illuminazione morbida dall'alto a sinistra. Usa il riferimento specifico allegato per geometria, scala e stile.

Isola retro, fondo e cuscino della cuccia F06; elimina solo bordo anteriore. Mantieni esattamente geometria, posizione, prospettiva, texture e canvas originale 768×768, alpha nelle zone rimosse. Nessun personaggio o oggetto; deve combaciare con F08.

Nessun testo, watermark, logo, bordo adesivo o scacchiera disegnata nello sfondo. Rispetta inquadratura e formato indicati; un solo asset per file, margine di sicurezza 8–12% se non richiesto diversamente. Per gli asset alpha, output PNG RGBA con trasparenza reale, senza sfondo opaco e senza ombra staccata; esportazione runtime WebP con alpha dopo verifica. Per i fondali opachi, output PNG RGB di partenza e WebP ottimizzato. Non includere interfacce o personaggi salvo richiesta esplicita.
```

### F08 — bed deluxe front (P1, Mancante)
**File previsto:** `assets/muffingotchi/items/bed_deluxe_front.webp`  
**Reference da allegare:** F06 approvato.

```text
Crea un singolo asset grafico di gioco 2.5D per MuffinGotchi, coerente con il design BauBook: illustrazione digitale morbida, dettagli materici realistici ma stilizzati, palette crema calda, blu cielo e oro miele, colori leggibili; prospettiva quasi frontale con lieve vista dall'alto, illuminazione morbida dall'alto a sinistra. Usa il riferimento specifico allegato per geometria, scala e stile.

Isola esclusivamente il bordo anteriore imbottito basso della cuccia F06; resta nella stessa posizione sul canvas 768×768. Tutto il resto trasparente. Nessun ridimensionamento, traslazione, cambio palette o prospettiva. Sovrapposto a F07 deve ricostruire F06.

Nessun testo, watermark, logo, bordo adesivo o scacchiera disegnata nello sfondo. Rispetta inquadratura e formato indicati; un solo asset per file, margine di sicurezza 8–12% se non richiesto diversamente. Per gli asset alpha, output PNG RGBA con trasparenza reale, senza sfondo opaco e senza ombra staccata; esportazione runtime WebP con alpha dopo verifica. Per i fondali opachi, output PNG RGB di partenza e WebP ottimizzato. Non includere interfacce o personaggi salvo richiesta esplicita.
```

### R04 — kitchen base (P2, Mancante)
**File previsto:** `assets/muffingotchi/rooms/kitchen_base.webp`  
**Reference da allegare:** R01 approvato.

```text
Crea un singolo asset grafico di gioco 2.5D per MuffinGotchi, coerente con il design BauBook: illustrazione digitale morbida, dettagli materici realistici ma stilizzati, palette crema calda, blu cielo e oro miele, colori leggibili; prospettiva quasi frontale con lieve vista dall'alto, illuminazione morbida dall'alto a sinistra. Usa il riferimento specifico allegato per geometria, scala e stile.

Fondale cucina futura, identica prospettiva frontale 2.5D della stanza R01, piano in legno miele, mobiletti crema, piastrelle azzurro polvere, mensola con pochi utensili decorativi in alto e finestra laterale. Lascia spazio libero centrale/inferiore per Muffin e ciotole a layer; niente alimenti o oggetti interattivi, animali o testi. 1280×1600 verticale 4:5 opaco, luce coerente.

Nessun testo, watermark, logo, bordo adesivo o scacchiera disegnata nello sfondo. Rispetta inquadratura e formato indicati; un solo asset per file, margine di sicurezza 8–12% se non richiesto diversamente. Per gli asset alpha, output PNG RGBA con trasparenza reale, senza sfondo opaco e senza ombra staccata; esportazione runtime WebP con alpha dopo verifica. Per i fondali opachi, output PNG RGB di partenza e WebP ottimizzato. Non includere interfacce o personaggi salvo richiesta esplicita.
```

### R05 — bedroom base (P2, Mancante)
**File previsto:** `assets/muffingotchi/rooms/bedroom_base.webp`  
**Reference da allegare:** R01 approvato.

```text
Crea un singolo asset grafico di gioco 2.5D per MuffinGotchi, coerente con il design BauBook: illustrazione digitale morbida, dettagli materici realistici ma stilizzati, palette crema calda, blu cielo e oro miele, colori leggibili; prospettiva quasi frontale con lieve vista dall'alto, illuminazione morbida dall'alto a sinistra. Usa il riferimento specifico allegato per geometria, scala e stile.

Fondale della camera, medesimo punto di vista e scala di R01, pareti azzurro tenue, pavimento caldo, piccola mensola crema con lampada e tendine morbide. Non incorporare cuccia, Muffin, tappeto o oggetti interattivi: lascia centro e parte bassa liberi. 1280×1600 opaco verticale 4:5.

Nessun testo, watermark, logo, bordo adesivo o scacchiera disegnata nello sfondo. Rispetta inquadratura e formato indicati; un solo asset per file, margine di sicurezza 8–12% se non richiesto diversamente. Per gli asset alpha, output PNG RGBA con trasparenza reale, senza sfondo opaco e senza ombra staccata; esportazione runtime WebP con alpha dopo verifica. Per i fondali opachi, output PNG RGB di partenza e WebP ottimizzato. Non includere interfacce o personaggi salvo richiesta esplicita.
```

### R06 — garden base (P2, Mancante)
**File previsto:** `assets/muffingotchi/rooms/garden_base.webp`  
**Reference da allegare:** R01 approvato.

```text
Crea un singolo asset grafico di gioco 2.5D per MuffinGotchi, coerente con il design BauBook: illustrazione digitale morbida, dettagli materici realistici ma stilizzati, palette crema calda, blu cielo e oro miele, colori leggibili; prospettiva quasi frontale con lieve vista dall'alto, illuminazione morbida dall'alto a sinistra. Usa il riferimento specifico allegato per geometria, scala e stile.

Giardino recintato, stile 2.5D quasi frontale compatibile con R01, prato tenue, vialetto chiaro sullo sfondo, staccionata crema, fiori discreti e cespugli ai lati. Nessuna persona, animale, ostacolo, pallina o giocattolo; ampia zona libera centrale e inferiore. Luce naturale morbida. 1280×1600 verticale 4:5, opaco.

Nessun testo, watermark, logo, bordo adesivo o scacchiera disegnata nello sfondo. Rispetta inquadratura e formato indicati; un solo asset per file, margine di sicurezza 8–12% se non richiesto diversamente. Per gli asset alpha, output PNG RGBA con trasparenza reale, senza sfondo opaco e senza ombra staccata; esportazione runtime WebP con alpha dopo verifica. Per i fondali opachi, output PNG RGB di partenza e WebP ottimizzato. Non includere interfacce o personaggi salvo richiesta esplicita.
```

### O11 — toy plush mouse (P2, Mancante)
**File previsto:** `assets/muffingotchi/items/toy_plush_mouse.webp`  
**Reference da allegare:** O05 e R06.

```text
Crea un singolo asset grafico di gioco 2.5D per MuffinGotchi, coerente con il design BauBook: illustrazione digitale morbida, dettagli materici realistici ma stilizzati, palette crema calda, blu cielo e oro miele, colori leggibili; prospettiva quasi frontale con lieve vista dall'alto, illuminazione morbida dall'alto a sinistra. Usa il riferimento specifico allegato per geometria, scala e stile.

Topolino giocattolo di stoffa azzurro e crema, forme morbide, coda corta in cordoncino cucito non tagliente, dimensioni coerenti con O05, vista quasi frontale leggermente dall'alto. Non rappresentare un animale reale; nessuna mano, Muffin o testo. 512×512 alpha.

Nessun testo, watermark, logo, bordo adesivo o scacchiera disegnata nello sfondo. Rispetta inquadratura e formato indicati; un solo asset per file, margine di sicurezza 8–12% se non richiesto diversamente. Per gli asset alpha, output PNG RGBA con trasparenza reale, senza sfondo opaco e senza ombra staccata; esportazione runtime WebP con alpha dopo verifica. Per i fondali opachi, output PNG RGB di partenza e WebP ottimizzato. Non includere interfacce o personaggi salvo richiesta esplicita.
```

### O12 — toy rope (P2, Mancante)
**File previsto:** `assets/muffingotchi/items/toy_rope.webp`  
**Reference da allegare:** O05 e R06.

```text
Crea un singolo asset grafico di gioco 2.5D per MuffinGotchi, coerente con il design BauBook: illustrazione digitale morbida, dettagli materici realistici ma stilizzati, palette crema calda, blu cielo e oro miele, colori leggibili; prospettiva quasi frontale con lieve vista dall'alto, illuminazione morbida dall'alto a sinistra. Usa il riferimento specifico allegato per geometria, scala e stile.

Piccolo giocattolo a corda intrecciata con due nodi arrotondati, azzurro/crema, trama tessile morbida dettagliata ma leggibile a dimensione ridotta; prospettiva coerente con O05, luce uniforme. Nessun animale, pavimento o mano. 512×512 alpha.

Nessun testo, watermark, logo, bordo adesivo o scacchiera disegnata nello sfondo. Rispetta inquadratura e formato indicati; un solo asset per file, margine di sicurezza 8–12% se non richiesto diversamente. Per gli asset alpha, output PNG RGBA con trasparenza reale, senza sfondo opaco e senza ombra staccata; esportazione runtime WebP con alpha dopo verifica. Per i fondali opachi, output PNG RGB di partenza e WebP ottimizzato. Non includere interfacce o personaggi salvo richiesta esplicita.
```

### O13 — agility hurdle (P2, Mancante)
**File previsto:** `assets/muffingotchi/items/agility_hurdle.webp`  
**Reference da allegare:** R06 approvato.

```text
Crea un singolo asset grafico di gioco 2.5D per MuffinGotchi, coerente con il design BauBook: illustrazione digitale morbida, dettagli materici realistici ma stilizzati, palette crema calda, blu cielo e oro miele, colori leggibili; prospettiva quasi frontale con lieve vista dall'alto, illuminazione morbida dall'alto a sinistra. Usa il riferimento specifico allegato per geometria, scala e stile.

Ostacolo giocattolo basso e arrotondato per futuro minigioco Agility, due montanti crema e traversa azzurro pastello, materiali morbidi illustrati. Vista frontale leggermente dall'alto, simmetrico, isolato senza prato, Muffin o altro ostacolo. 768×512 alpha. Non necessario per MVP.

Nessun testo, watermark, logo, bordo adesivo o scacchiera disegnata nello sfondo. Rispetta inquadratura e formato indicati; un solo asset per file, margine di sicurezza 8–12% se non richiesto diversamente. Per gli asset alpha, output PNG RGBA con trasparenza reale, senza sfondo opaco e senza ombra staccata; esportazione runtime WebP con alpha dopo verifica. Per i fondali opachi, output PNG RGB di partenza e WebP ottimizzato. Non includere interfacce o personaggi salvo richiesta esplicita.
```

## Risorse da NON generare come immagini (MVP)
- Indicatori bisogni: iconografia già disponibile in Flutter, etichette ARB e barre dinamiche; nessuna grafica con percentuali stampate.
- Cuori, bolle, stelline, coriandoli, Zzz, scintille e ombra morbida di contatto: effetti/forme e testo realizzati in Flutter. Evitare asset pesanti duplicati, bitmap con parole tradotte o loop GIF.
- Memory: riutilizzare dieci illustrazioni approvate (pallina, ciotola cibo, ciotola acqua, spazzola, saponetta, biscotto alimentare, goccia, gettone virtuale, cuccia, tappeto); le facce sono card Flutter con un singolo oggetto, il retro è U02. Nessuna tavola di venti carte da generare.
- Pulsanti, pannelli, badge, font, bordi cuciti, testi e icone navigazione: riusare BauDesign/BauPalette e localizzazioni; non generare screenshot dell'interfaccia come asset.
- Ombre e luci della scena: modulate da Flutter; il ciclo giorno/notte usa la stessa geometria di R01 con finestre R02/R03.

## Checklist di approvazione
1. Conservare originale immutato; controllare formato effettivo, dimensioni, alpha e assenza di scacchiera disegnata.
2. Per ogni posa: confronto affiancato a C01 approvato, master e manuale. Occhi non invertiti, vibrisse solo feline, 3 dita, nessun artiglio canino, collare blu e medaglietta, silhouette e proporzioni.
3. Verificare su sfondi crema, azzurro e scuro: niente frange bianche, pixel residui, contorni adesivo o ritagli di vibrisse.
4. Verificare in scena a 360/390/430 dp: allineamento base zampe, occlusione layer cuccia, hitbox indipendenti, leggibilità viso e oggetti.
5. F02–F04 e F06–F08: sovrapporre retro e fronte su canvas identico e confrontare con master completo. La generazione non garantisce il pixel-match; se non allineati chiedere revisione prima di integrare.
6. O01/O02 e O03/O04: passare fra pieno/vuoto senza scatti di scala, prospettiva o posizione.
7. Registrare stato: da produrre / candidato / in revisione / approvato. Compattare in WebP solo dopo approvazione.
8. Compatibilità con tema personalizzato, senza ricolorare il pelo. Budget incrementale MVP indicativo entro 8 MB, da verificare a fine produzione.

## Note
P2 copre le espansioni già progettate (cucina, camera, giardino e giocattoli). Minigiochi e ambienti ulteriori richiederanno cataloghi dedicati quando ne saranno approvate le meccaniche.

**Aggiornamento 27 dicembre 2026:** sono stati generati candidati PNG per tutte le 47 schede P0/P1/P2 e varianti espressive aggiuntive. File, conteggi e stato sono documentati in `assets/muffingotchi/ASSET_STATUS.md`. Nessuna immagine è stata integrata nel codice o promossa ad asset definitivo; non sono stati eseguiti test Flutter.

