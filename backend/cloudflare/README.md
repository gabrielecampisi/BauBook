# BauBook Family · F0 local prototype

No deploy, Cloudflare subscription, secrets, or Flutter changes.
F0.1/F0.2 share a transfer engine; the Durable Objects adapter is not a public backend.
Use synthetic data only: stored file bytes are not yet encrypted at rest.

## Tests without Wrangler

From repository root, with Node 22 (node:sqlite):

```sh
node --test backend/cloudflare/test/*.test.mjs
```

14 local tests passed, including a 20 MB transfer to five recipients. The adapter tests use a SQLite/Alarm shim, not actual workerd. At F0 the normal Worker intentionally returned HTTP 404; see F1.2 below for the disabled-by-default authenticated gateway.

## Local Cloudflare runtime (both smoke tests passed)

Wrangler 4.172.1 is installed (package and lockfile confirmed). Use Node 22 and run from repository root:

```sh
cd backend/cloudflare
npm run dev
```

Wrangler runs locally on 127.0.0.1 (default 8787) with the separate synthetic-only config. In a second terminal:

```sh
curl -X POST http://127.0.0.1:8787/smoke
curl -X POST http://127.0.0.1:8787/alarm-smoke
```

The first returned `ok: true` with eight checks on the user's Mac (after adding the required `alarm()` handler to the smoke class). The second also passed on the user's Mac: `ok:true`, `fired:true`, `state:expired`, `chunks:0`, `bytes:0`. It independently verifies actual scheduled alarm execution, expiry, zero chunks and zero reserved bytes. Its inspector does not trigger lazy expiry. Do not deploy either configuration, log in, activate billing, or use real animal or family data. Stop with Ctrl+C.

See `docs/family/ARCHITETTURA.md` for decisions and outstanding production gates.

## F1.1: identities, families, and selective sharing

The F1 migration is additive and the service is internal only. Node tests verify synthetic provider JWTs, sessions, entitlement gating, atomic invites, six-member cap, per-animal grants and revocations. Run all 23 tests with `npm test`. Provider client IDs and real OAuth/session HTTP routes are intentionally absent.

To test a **separate synthetic local D1** using the existing installed Wrangler, from `backend/cloudflare`:

```sh
npm run f1:migrate
npm run f1:dev
```

In another terminal:

```sh
curl -X POST http://127.0.0.1:8788/family-smoke
```

The smoke worker returned `ok:true` with all eight checks on the user's Mac, validating the real local D1 binding and migration. It provisions only synthetic identities and entitlements using an injected fixture, never real Google/Apple credentials. It exercises actual D1 migration and binding, not external provider verification. Repeated runs create synthetic records in the local-only database. Never deploy `wrangler.f1.local.toml`, which contains a placeholder database ID and is not a cloud resource. No production routes have been opened.

## F1.2: protected HTTP API and transfer gateway (local only)

The application Worker now has a disabled-by-default API (`FAMILY_API_ENABLED=false`). No production D1 binding, remote client IDs or billing verification are configured. Only the private `dispatch` RPC can reach the family/transfer gateway; provisioning RPCs were removed. The gateway serializes policy changes and transfer operations, authenticates the bearer session, reads current D1 entitlement and permissions, and reconciles durable transfer policy before/after mutations. No client entitlement-seeding route. Auth throttling is provisional (12 challenges/completions per source per minute each, 120 global per action); it does not guarantee Worker/DO free usage. Never connect real data yet.

All 27 Node tests pass, including HTTP parsing, binary and delta, permission revocation, expiry, rate limiting, and simulated reconciliation failure/race. Production and smoke entry points bundle locally. Actual Wrangler runtime smoke **PASS (12/12)** on the user's Mac: authenticated actor, no provisioning route, isolated membership, guest read only, selective sharing, delta, binary round trip, final acknowledgement, grant revocation, no resurrection, membership revocation, session logout. To repeat:

```sh
cd backend/cloudflare
npm run f12:migrate
npm run f12:dev
# second terminal:
curl -X POST http://127.0.0.1:8789/api-smoke
```

This uses a separate synthetic D1 and a separate Durable Object class. The only externally callable smoke endpoint runs fixed synthetic requests via the shared router and RPC; no real login, user data, credentials, remote resources or deployment. Stop with Ctrl+C. Synthetic D1 rows may remain locally. The production API has no CORS policy yet, no actual OIDC client authorization flow, no verified store receipt integration, no file encryption, and no production anti-abuse/scale validation. No changes to Flutter.

## F2.1: additive clinical record schema (not an API)

`migrations/0002_family_records.sql` adds scoped revisions, grant epochs, immutable record versions, current heads and administrative audit metadata. The tested schema does not implement health-data sync or authorization by itself. See `docs/family/F2.1_MODELLO_DATI.md` for the field inventory, automatic sync behavior, proposed retention and future atomic push/pull/audit contract. 31 Node tests passed (4 new schema tests). Actual F2 D1 runtime validation is pending; F1.2 runtime smoke was already passed. No Flutter change, deployment or real data.

## F2.2: protected scoped snapshot and incremental synchronization (local only)

`sync-service.mjs` implements manifest, stable paginated snapshot, grouped pull, validated atomic push and owner-only initial publication and audit. `0003_family_sync_publication.sql` adds staging/publication and minimum access revisions. 37 Node tests pass (6 additional); both entrypoints bundle. Actual D1/DO smoke pending:

```sh
cd backend/cloudflare
npm run f22:migrate
npm run f22:dev
# second terminal
curl -X POST http://127.0.0.1:8790/sync-smoke
```

Never deploy the synthetic config. The production Worker remains disabled; Flutter automatic sync, conflict UI, audit display, retention/compaction, real OAuth, store entitlement validation, encryption and quota protections are unfinished. See `docs/family/F2.2_MOTORE_DELTA.md` for contract and limitations.

F2.2 first workerd smoke returned a false `PUBLICATION_CONFLICT` after successful publication (confirmed in read-only synthetic D1 inspection). `syncPublish` now verifies `UPDATE ... RETURNING` target row instead of `meta.changes`, which can include trigger effects. Regression added; 38/38 Node tests pass. Repeat smoke after reload; no additional migration.

Second F2.2 workerd smoke after the fix: **PASS (14/14)** confirmed on the user's Mac. This validates the synthetic local scenario, not production readiness or Flutter synchronization.

## F2.3: conflict preview, durable equivalent-state receipts and renewal dependencies

45/45 Node tests pass; migration `0004_family_conflicts.sql`. No-op confirmations do not create duplicate audit/delta; preview proposes only disjoint cosmetic merges, all clinical conflicts need review. Explicit atomic reopen/delete for renewals, immutable attachment parent; child records stay archived. Test-only compaction prototype, not scheduled. Production disabled. See `docs/family/F2.3_CONFLITTI.md`.

```sh
cd backend/cloudflare
npm run f23:migrate
npm run f23:dev
# second terminal
curl -X POST http://127.0.0.1:8791/conflict-smoke
```

27 synthetic checks in local Wrangler pending actual result. No Flutter changes, automatic client sync, real identities, deploy or paid resources.

F2.3 actual Wrangler smoke: **PASS (27/27)** confirmed on the user's Mac. Local synthetic backend checks only; Flutter, real identities and production gates remain pending.

### F3.1 — local device transfer smoke (synthetic only)

```sh
npm run f31:migrate
npm run f31:dev
# Another terminal:
curl -X POST http://127.0.0.1:8793/device-transfer-smoke
```

Separate database and Durable Object fixture; never deploy. Device-specific recipient snapshot, SHA-256 binary transfer, individual ACK, quota, unlink and grant revocation. Seven-day expiry tested with deterministic clock in Node. See `docs/family/F3.1_TRASFERIMENTI_DISPOSITIVI.md`; Flutter attachment binding and Drive integration remain future work.

### F3.2 — bound attachment client integration (synthetic only)

    npm run f32:migrate
    npm run f32:dev
    # Another terminal, repository root:
    flutter test --no-pub --dart-define=FAMILY_ATTACHMENT_E2E=true test/family_attachment_e2e_test.dart

Separate database, localhost port 8794. Only synthetic sessions and files; never deploy. See docs/family/F3.2_ALLEGATI_CLIENT.md.

## F3.4 — collaudo Google OAuth/Drive reale solo locale
Non usare il Worker di produzione né deploy. Configurare il progetto Google test in Standard Tier (nessun billing/Scaled Tier), client OAuth Web, redirect esatto `http://127.0.0.1:8796/v1/drive/callback`. Scaricare il JSON delle credenziali fuori dal repo. Eseguire con Node >=22:

    npm run f34:smoke -- "$HOME/Downloads/baubook-drive-oauth.json"

La procedura apre esclusivamente un callback loopback, stampa l'URL OAuth da aprire personalmente e, dopo il consenso, prova i metodi reali Google su un file sintetico di 600 KB in una cartella di test dedicata. D1 e coordinatore restano simulati, in memoria; nessun servizio Cloudflare remoto e nessun dato BauBook reale. Il token è cifrato in memoria e revocato a fine test se collegato; la cartella/file sintetici rimangono nel Drive, da spostare nel cestino manualmente. Se il test fallisce prima della revoca, rimuovere l'accesso Google manualmente. Non condividere JSON, client secret, URL del consenso o callback. Vedi `docs/family/F3.4_OAUTH_REALE.md`.
