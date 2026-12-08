# Home - specifica approvata

## Composizione
1. Barra di stato di sistema e SafeArea.
2. Titolo testuale **BauBook**, SENZA icona app a sinistra. Menu esistente preservato. Muffin **Accogliente** vicino al titolo, una sola istanza nella Home; eventuale fumetto dalla bocca, piccolo e non invasivo.
3. Contatori reali: cani, gatti, scadenze scadute, secondo la logica attuale.
4. Titolo “I tuoi animali”, totale libretti e azione Aggiungi.
5. Lista verticale scrollabile, **un animale per riga**: foto/avatar, nome, razza, età calcolata, eventuali scadenze con tipo/stato e accesso al libretto. Nessun campo reale perso; badge adattivi e leggibili anche su 360 dp. Niente griglia.
6. Azioni rapide: **Antiparassitario a tutti**, **Dati proprietario e veterinario** come accesso unico a entrambe le sezioni, **Spese**. Se una funzione non esiste nel codice, identificarla e non mostrare un'azione finta: richiedere autorizzazione funzionale separata.
7. In basso soltanto **pulsante flottante Agent AI**. Nessuna bottom navigation. Mantieni la navigazione esistente tramite altri controlli.

## Invarianti
Non cambiare algoritmo scadenze, conteggi, persistenza, selezione animale, foto, backup, QR, PDF o avvio wizard. Nessun dato dimostrativo hardcoded. Non introdurre duplicati di Muffin. Mantieni menu e azioni esistenti anche se non visibili nel template.

## Test
0,1,7,20 animali; età appena nata/anni e mesi; scadenza assente/oggi/superata/più scadenze; foto mancante; nomi lunghi; 5 lingue; 360/390/430 dp; tastiera/scroll; tap tutte le azioni; badge senza sovrapposizioni; screenshot prima/dopo.
