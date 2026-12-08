# Design System Fase 1

## Identità
- Azzurro pastello con texture morbida non invasiva, crema caldo per card, marrone caldo per titoli, blu per azioni, bordi cuciti discreti e ombre leggere. Ricavare colori precisi dai riferimenti approvati, non inventare codici esadecimali senza campionamento.
- Token centralizzati per colori, tipografia, spaziature, raggi, elevazione, bordi, icone, breakpoint e componenti. Non duplicare stili nei widget.
- Background decorativo come asset indipendente, senza immagini statiche di intere schermate.
- Nessuna decorazione che riduca contrasto o tocchi controlli interattivi.

## Componenti
`BauScaffold`, `BauHeader`, `BauCard`, `BauButton`, `BauInput`, `BauStatusBadge`, `BauPetRow`, `MuffinImage`, `MuffinSpeechBubble`, `BauSectionHeader` sono nomi proposti: verificare prima componenti equivalenti esistenti e riusarli. Nessuna nuova dipendenza non approvata.

## Regole responsive
- Larghezza contenuto fluida, padding laterale coerente, altezza header non rigida, no overflow.
- TextScaleFactor e localizzazione non devono spezzare o coprire azioni.
- Supporto al foldable mediante vincoli di larghezza e layout adattivo, senza doppie colonne obbligatorie sui telefoni.
- Stato vuoto, caricamento, errore, dati lunghi e 1/7/20 animali da verificare.

## Deliverable
Mappa widget vecchi -> componenti nuovi; elenco token; prototipo Home pilota; screenshot 360/390/430; diff senza logica modificata; tabella regressioni.
