# Wizard iniziale - specifica e vincoli

## Stato del codice noto
Nel sorgente disponibile `lib/screens/wizard_screen.dart` usa `_step` con tre passaggi attuali: proprietario, veterinario, primo animale; `completeWizard()` e flusso `Navigator`. **Non sostituire direttamente con un nuovo wizard senza mappare e preservare questa logica.**

## Esperienza desiderata
- Schermata iniziale di **Benvenuto** con Muffin Entusiasta, titolo, breve spiegazione, pulsante Continua; il passo non deve causare duplicazione di dati.
- **Primo animale** con Muffin Curioso, riuso di `DogFormScreen`/modulo esistente; foto e tutti i campi originali; nessuna ricostruzione del form.
- **Proprietario facoltativo** con Muffin Rassicurante; Salta, indietro, dati e validazioni reali. Recapito per QR solo se già implementato o come modifica funzionale esplicitamente autorizzata; consenso esplicito prima di renderlo visibile a terzi.
- **Veterinario facoltativo** con Muffin Attento; campi realmente esistenti, fisso e mobile con etichette neutre, nessuna dicitura “usato per WhatsApp”. Indirizzo/navigatore se già implementati o previa approvazione funzionale.
- **Configurazione AI facoltativa** con Muffin Parlante, guida provider/API key, possibilità Salta; non obbligare a registrazione né chiavi.
- **Conclusione** con Muffin Entusiasta/Accogliente, stato completato persistente e accesso Home.
- **Nessuna schermata dedicata alle scadenze**: restano nella scheda animale.

## Regola cruciale
L'ordine sopra è un obiettivo UX, NON la prova che le relative funzionalità siano già presenti. Prima risposta: proposta di migrazione del flusso esistente, con diagramma degli stati, gestione ripresa, indietro, Salta, rotazione, chiusura forzata e ritorno dal modulo animale. Non chiamare `completeWizard()` prematuramente. Non creare animali duplicati.

## Layout
Una colonna per smartphone, indicatori di progresso, Muffin piccolo con fumetto dalla bocca, CTA visibile anche con tastiera, campi scrollabili, accessibilità, testi it/en/fr/es/de.

## Test
Installazione pulita, app con dati preesistenti, ritorno da form senza salvare, salta tutti, riapertura, chiusura a metà, riavvio, nessun animale, primo animale salvato, AI non configurata, cinque lingue e screenshot 360/390/430.
