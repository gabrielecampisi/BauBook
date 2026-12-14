-- F2.1: additive schema only. No Flutter migration, endpoints or real data.
-- Scope/generation is allocated by the server and never reused after unsharing.
CREATE TABLE IF NOT EXISTS bb_sync_scopes (
  scope_id INTEGER PRIMARY KEY AUTOINCREMENT,
  family_id TEXT NOT NULL,
  animal_id TEXT NOT NULL,
  head_revision INTEGER NOT NULL DEFAULT 0 CHECK(head_revision>=0),
  floor_revision INTEGER NOT NULL DEFAULT 0 CHECK(floor_revision>=0 AND floor_revision<=head_revision),
  UNIQUE(family_id,animal_id),
  FOREIGN KEY(family_id,animal_id) REFERENCES bb_shared_animals(family_id,animal_id) ON DELETE CASCADE
);
-- Access epoch changes even if a grant is revoked and restored between two polls.
CREATE TABLE IF NOT EXISTS bb_sync_access (
  access_id INTEGER PRIMARY KEY AUTOINCREMENT,
  family_id TEXT NOT NULL,
  animal_id TEXT NOT NULL,
  account_id TEXT NOT NULL,
  UNIQUE(family_id,animal_id,account_id),
  FOREIGN KEY(family_id,animal_id,account_id) REFERENCES bb_animal_grants(family_id,animal_id,account_id) ON DELETE CASCADE
);
INSERT OR IGNORE INTO bb_sync_scopes(family_id,animal_id)
SELECT family_id,animal_id FROM bb_shared_animals;
INSERT OR IGNORE INTO bb_sync_access(family_id,animal_id,account_id)
SELECT family_id,animal_id,account_id FROM bb_animal_grants;
CREATE TRIGGER IF NOT EXISTS bb_sync_scope_insert AFTER INSERT ON bb_shared_animals
BEGIN INSERT INTO bb_sync_scopes(family_id,animal_id) VALUES(NEW.family_id,NEW.animal_id); END;
CREATE TRIGGER IF NOT EXISTS bb_sync_access_insert AFTER INSERT ON bb_animal_grants
BEGIN INSERT INTO bb_sync_access(family_id,animal_id,account_id) VALUES(NEW.family_id,NEW.animal_id,NEW.account_id); END;
CREATE TRIGGER IF NOT EXISTS bb_sync_access_change AFTER UPDATE OF permission ON bb_animal_grants
WHEN OLD.permission<>NEW.permission
BEGIN
  DELETE FROM bb_sync_access WHERE family_id=OLD.family_id AND animal_id=OLD.animal_id AND account_id=OLD.account_id;
  INSERT INTO bb_sync_access(family_id,animal_id,account_id) VALUES(NEW.family_id,NEW.animal_id,NEW.account_id);
END;
-- One commit revision per atomic batch per animal. Idempotency receipt is scoped
-- to the authenticated account and a device; request digest detects re-use.
CREATE TABLE IF NOT EXISTS bb_sync_commits (
  scope_id INTEGER NOT NULL REFERENCES bb_sync_scopes(scope_id) ON DELETE CASCADE,
  revision INTEGER NOT NULL CHECK(revision>0),
  actor_id TEXT NOT NULL REFERENCES bb_accounts(id),
  device_id TEXT NOT NULL CHECK(length(device_id) BETWEEN 1 AND 128),
  mutation_id TEXT NOT NULL CHECK(length(mutation_id) BETWEEN 1 AND 128),
  request_hash TEXT NOT NULL CHECK(length(request_hash)=64 AND request_hash NOT GLOB '*[^0-9a-f]*'),
  committed_at INTEGER NOT NULL CHECK(committed_at>=0),
  PRIMARY KEY(scope_id,revision),
  UNIQUE(scope_id,actor_id,device_id,mutation_id)
);
CREATE INDEX IF NOT EXISTS bb_sync_commits_time ON bb_sync_commits(scope_id,committed_at,revision);
-- Immutable row versions; latest state is referenced, not copied, by heads.
-- Payload constraints are structural only. F2.2 must validate a strict per-kind
-- allowlist before persistence, reject paths/credentials/blob strings, CAS and authorize.
CREATE TABLE IF NOT EXISTS bb_sync_versions (
  scope_id INTEGER NOT NULL,
  revision INTEGER NOT NULL,
  kind TEXT NOT NULL CHECK(kind IN ('profile','entry','journal','care_plan','dose_day','attachment')),
  record_key TEXT NOT NULL CHECK(length(record_key)=64 AND record_key NOT GLOB '*[^0-9a-f]*'),
  schema_version INTEGER NOT NULL DEFAULT 1 CHECK(schema_version>=1),
  deleted INTEGER NOT NULL CHECK(deleted IN (0,1)),
  payload TEXT,
  PRIMARY KEY(scope_id,revision,kind,record_key),
  FOREIGN KEY(scope_id,revision) REFERENCES bb_sync_commits(scope_id,revision) ON DELETE CASCADE,
  CHECK((deleted=1 AND payload IS NULL) OR (deleted=0 AND payload IS NOT NULL AND
    length(CAST(payload AS BLOB))<=65536 AND json_valid(payload) AND json_type(payload)='object'))
);
CREATE INDEX IF NOT EXISTS bb_sync_version_by_record ON bb_sync_versions(scope_id,kind,record_key,revision DESC);
CREATE TABLE IF NOT EXISTS bb_sync_heads (
  scope_id INTEGER NOT NULL REFERENCES bb_sync_scopes(scope_id) ON DELETE CASCADE,
  kind TEXT NOT NULL,
  record_key TEXT NOT NULL,
  revision INTEGER NOT NULL,
  PRIMARY KEY(scope_id,kind,record_key),
  FOREIGN KEY(scope_id,revision,kind,record_key) REFERENCES bb_sync_versions(scope_id,revision,kind,record_key) DEFERRABLE INITIALLY DEFERRED
);
-- Prevent accidental in-place edits of a published version. Compaction will
-- delete only non-current history in a future phase; no pruning is enabled here.
CREATE TRIGGER IF NOT EXISTS bb_sync_version_immutable BEFORE UPDATE ON bb_sync_versions
BEGIN SELECT RAISE(ABORT,'IMMUTABLE_VERSION'); END;
CREATE TRIGGER IF NOT EXISTS bb_sync_commit_immutable BEFORE UPDATE ON bb_sync_commits
BEGIN SELECT RAISE(ABORT,'IMMUTABLE_COMMIT'); END;
CREATE TRIGGER IF NOT EXISTS bb_sync_scope_monotonic BEFORE UPDATE OF head_revision,floor_revision ON bb_sync_scopes
WHEN NEW.head_revision<OLD.head_revision OR NEW.floor_revision<OLD.floor_revision
BEGIN SELECT RAISE(ABORT,'REVISION_REGRESSION'); END;
CREATE TRIGGER IF NOT EXISTS bb_sync_head_monotonic BEFORE UPDATE OF revision ON bb_sync_heads
WHEN NEW.revision<=OLD.revision
BEGIN SELECT RAISE(ABORT,'REVISION_REGRESSION'); END;
-- Administrative audit, separate from the short-lived version history. One row
-- per successful atomic data commit; no values, raw paths, tokens or credentials.
-- Scope/animal/account IDs are historical identifiers (intentionally no FK to
-- scope or actor). An unshare/revocation does not erase the audit prematurely.
-- Family deletion cascades. Future explicit account erasure/retention must handle
-- historical actor identifiers; the public API must never expose this table directly.
CREATE TABLE IF NOT EXISTS bb_sync_audit (
  audit_id INTEGER PRIMARY KEY AUTOINCREMENT,
  family_id TEXT NOT NULL REFERENCES bb_families(id) ON DELETE CASCADE,
  scope_id INTEGER NOT NULL CHECK(scope_id>0),
  animal_id TEXT NOT NULL,
  revision INTEGER NOT NULL CHECK(revision>0),
  actor_id TEXT NOT NULL,
  committed_at INTEGER NOT NULL CHECK(committed_at>=0),
  changes TEXT NOT NULL CHECK(length(CAST(changes AS BLOB))<=32768 AND json_valid(changes) AND json_type(changes)='array' AND json_array_length(changes)>0),
  UNIQUE(scope_id,revision)
);
CREATE INDEX IF NOT EXISTS bb_sync_audit_family ON bb_sync_audit(family_id,audit_id DESC);
CREATE INDEX IF NOT EXISTS bb_sync_audit_expiry ON bb_sync_audit(committed_at);
CREATE TRIGGER IF NOT EXISTS bb_sync_audit_immutable BEFORE UPDATE ON bb_sync_audit
BEGIN SELECT RAISE(ABORT,'IMMUTABLE_AUDIT'); END;
