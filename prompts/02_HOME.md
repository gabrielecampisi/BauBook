# Protocollo vincolante per BauBook

**Ambito:** Fase 1, soltanto layout generale, Home e wizard iniziale. Repository Flutter esistente, branch `feature/baubook-redesign`. Non ricostruire l'app da zero.

**Prima risposta SOLO ANALISI E PIANO.** Non modificare file, non aggiungere dipendenze, non installare pacchetti, non effettuare commit/push/merge. Dopo approvazione esplicita, implementa una singola sottofase, mostra diff, screenshot e test, quindi fermati.

**Priorità:** (1) codice reale per funzionalità e dati, (2) decisioni consolidate, (3) Home approvata singolarmente, (4) template smartphone, (5) icona e immagini individuali ufficiali Muffin. I mockup sono illustrativi: non hardcodare nomi, numeri, scadenze o dati di esempio.

**Protezione assoluta:** nessuna perdita di dati, impostazioni, backup, allegati, PDF, QR, notifiche, navigazione, assistente AI, validazioni, localizzazioni it/en/fr/es/de. Non cambiare modelli, persistenza, API o flussi funzionali senza una decisione separata. Qualunque nuova funzione proposta non già presente va segnalata come gap e non simulata con pulsanti finti.

**Muffin:** usa solo asset individuali approvati. Metà cane sinistra crema/dorata MAI tigrata, occhio marrone rotondo, zampa con tre dita e senza artigli; metà gatto destra arancione tigrata, occhio giallo-verde con pupilla verticale, vibrisse solo feline, zampa con tre dita e piccoli artigli; due sole zampe anteriori, naso rosa a cuore, collare blu cucito con medaglietta dorata a zampa. Nessuna reinterpretazione. Se manca l'asset richiesto, fallback all'icona originale, non generare una mascotte nuova. Fumetti UI separati dagli asset e con coda collegata alla bocca.

**Responsive:** smartphone verticale 360, 390 e 430 dp come priorità; una colonna nei moduli; scroll naturale, SafeArea, tastiera, text scaling 1.0/1.3/1.6, foldable senza perdita di informazioni. Test cinque lingue, light/dark dove esistenti, screen reader e touch target.

**Controlli:** `flutter analyze`, `flutter test`, build Android quando disponibile, screenshot prima/dopo, inventario campi e azioni pre/post. Ogni controllo va etichettato PASS, FAIL o NON ESEGUITO con motivazione. Nessuna affermazione di test superato senza esecuzione.

## Compito
Leggi `docs/02_HOME_SPECIFICA.md`, `visuals/approved/BauBook_Home_Approvata.png` e il codice reale `lib/screens/dog_list_screen.dart`. Mappa ogni componente attuale ai nuovi componenti senza perdere funzioni. Un animale per riga, età/scadenze, contatori, Aggiungi, azioni rapide, Agent flottante unico. Rimuovi la piccola icona a sinistra del titolo soltanto dopo approvazione; Muffin Accogliente una sola volta in header. Niente dati fittizi.

## Dopo approvazione
Modifica solo Home e componenti comuni autorizzati; verifica 0/1/7/20 animali, badge, età, tap e screenshot. Se una delle tre azioni rapide richiede nuova logica, segnala il gap e attendi istruzioni, senza inventare funzionalità.
