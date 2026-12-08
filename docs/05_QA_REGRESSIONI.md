# Gate e test Fase 1 - layout/Home/wizard

## Gate 0: baseline
- [ ] Branch corretto, worktree controllato e backup verificato.
- [ ] Inventario route/widget, dati, funzioni, menu, campi, validazioni, test, localizzazioni.
- [ ] Screenshot baseline per Home e wizard, 360/390/430 dp.

## Gate 1: design system
- [ ] Componenti condivisi senza cambiare modelli e servizi.
- [ ] Nessun overflow, contrasto adeguato, scaling e cinque lingue.
- [ ] Diff limitato e test eseguiti.

## Gate 2: Home
- [ ] Un animale per riga con età/scadenze; contatori e azioni preservati.
- [ ] Nessuna icona a sinistra del titolo; Muffin solo in header; solo Agent flottante in basso.
- [ ] Stati 0/1/7/20 animali, età e scadenze, foto assente, testi lunghi.

## Gate 3: wizard
- [ ] Migrazione dei 3 passi esistenti pianificata e autorizzata.
- [ ] Benvenuto, primo animale, proprietario/veterinario/AI facoltativi, conclusione; nessun passo scadenze.
- [ ] Salta, indietro, ripresa, stato completamento e nessun duplicato.

## Gate 4: regressione
- [ ] `flutter analyze` senza nuovi errori.
- [ ] `flutter test` con risultati reali.
- [ ] Build Android eseguita o NON ESEGUITA motivata.
- [ ] Dati, backup, PDF, QR, allegati, notifiche, AI e impostazioni invariati.
- [ ] Approvazione esplicita Gabriele prima di procedere.
