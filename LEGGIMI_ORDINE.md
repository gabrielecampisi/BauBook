# BauBook - Kit operativo: layout, Home e wizard

Questo pacchetto contiene **5 prompt indipendenti**, **7 documenti di specifica/QA**, i riferimenti grafici già approvati e i 7 master statici di Muffin. Non contiene modifiche al codice Flutter.

## Ordine
1. `prompts/00_AUDIT_SOLO_LETTURA.md` (Codex/OpenCode, solo piano).
2. `prompts/01_LAYOUT_GENERALE.md` (Codex, dopo approvazione audit).
3. `prompts/02_HOME.md` (Codex, dopo approvazione Design System).
4. `prompts/03_WIZARD.md` (Codex, dopo approvazione Home).
5. `prompts/04_VERIFICA_FINALE.md` (Codex o revisore indipendente).

## Modalità
- Apri Codex nel checkout `feature/baubook-redesign`.
- Prima risposta per ogni prompt: solo piano, nessuna modifica.
- Approva una sola sottofase, controlla diff/test/screenshot e poi procedi.
- Il codice reale è fonte di verità funzionale. Non sovrascrivere automaticamente file del repository con questo ZIP.

## Cosa resta fuori
Donazioni, sticker WhatsApp, Billing, Plus, Family, modifiche funzionali AI e altre schermate. Questi lavori sono fasi separate.
