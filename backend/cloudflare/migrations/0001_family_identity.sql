-- F1.1: identity, entitled families, invitations, and per-animal grants only.
-- No clinical data or access tokens from Google or Apple are stored here.
CREATE TABLE IF NOT EXISTS bb_accounts (
  id TEXT PRIMARY KEY, created_at INTEGER NOT NULL
);
CREATE TABLE IF NOT EXISTS bb_identities (
  provider TEXT NOT NULL CHECK(provider IN ('google','apple')),
  subject TEXT NOT NULL,
  account_id TEXT NOT NULL REFERENCES bb_accounts(id) ON DELETE CASCADE,
  PRIMARY KEY(provider,subject)
);
CREATE TABLE IF NOT EXISTS bb_login_challenges (
  nonce_hash TEXT PRIMARY KEY, provider TEXT NOT NULL CHECK(provider IN ('google','apple')),
  expires_at INTEGER NOT NULL, consumed_account TEXT REFERENCES bb_accounts(id) ON DELETE CASCADE
);
CREATE INDEX IF NOT EXISTS bb_challenge_expiry ON bb_login_challenges(expires_at);
CREATE TABLE IF NOT EXISTS bb_sessions (
  token_hash TEXT PRIMARY KEY, account_id TEXT NOT NULL REFERENCES bb_accounts(id) ON DELETE CASCADE,
  expires_at INTEGER NOT NULL, created_at INTEGER NOT NULL
);
CREATE INDEX IF NOT EXISTS bb_session_expiry ON bb_sessions(expires_at);
-- Store verification is a trusted server-side operation, never a client route.
CREATE TABLE IF NOT EXISTS bb_entitlements (
  id TEXT PRIMARY KEY, owner_id TEXT NOT NULL REFERENCES bb_accounts(id),
  valid_until INTEGER NOT NULL, state TEXT NOT NULL CHECK(state IN ('active','revoked'))
);
CREATE TABLE IF NOT EXISTS bb_families (
  id TEXT PRIMARY KEY, owner_id TEXT NOT NULL REFERENCES bb_accounts(id),
  entitlement_id TEXT NOT NULL UNIQUE REFERENCES bb_entitlements(id),
  created_at INTEGER NOT NULL,
  storage_mode TEXT NOT NULL DEFAULT 'temporary' CHECK(storage_mode IN ('temporary','drive','data_only'))
);
CREATE INDEX IF NOT EXISTS bb_family_owner ON bb_families(owner_id);
CREATE TABLE IF NOT EXISTS bb_invites (
  token_hash TEXT PRIMARY KEY, family_id TEXT NOT NULL REFERENCES bb_families(id) ON DELETE CASCADE,
  role TEXT NOT NULL CHECK(role IN ('member','guest')), expires_at INTEGER NOT NULL,
  created_at INTEGER NOT NULL, consumed_by TEXT REFERENCES bb_accounts(id), revoked INTEGER NOT NULL DEFAULT 0 CHECK(revoked IN (0,1))
);
CREATE INDEX IF NOT EXISTS bb_invite_family ON bb_invites(family_id,expires_at);
CREATE TABLE IF NOT EXISTS bb_members (
  family_id TEXT NOT NULL REFERENCES bb_families(id) ON DELETE CASCADE,
  account_id TEXT NOT NULL REFERENCES bb_accounts(id),
  role TEXT NOT NULL CHECK(role IN ('owner','member','guest')),
  joined_at INTEGER NOT NULL, joined_via TEXT UNIQUE REFERENCES bb_invites(token_hash),
  PRIMARY KEY(family_id,account_id)
);
CREATE INDEX IF NOT EXISTS bb_members_account ON bb_members(account_id,family_id);
CREATE UNIQUE INDEX IF NOT EXISTS bb_single_owner ON bb_members(family_id) WHERE role='owner';
-- Last line of defense against simultaneous acceptance of multiple invitations.
CREATE TRIGGER IF NOT EXISTS bb_members_capacity BEFORE INSERT ON bb_members
WHEN (SELECT count(*) FROM bb_members WHERE family_id=NEW.family_id)>=6
BEGIN SELECT RAISE(ABORT,'FAMILY_FULL'); END;
CREATE TRIGGER IF NOT EXISTS bb_members_invite BEFORE INSERT ON bb_members
WHEN NEW.role!='owner' AND NOT EXISTS (
  SELECT 1 FROM bb_invites WHERE token_hash=NEW.joined_via AND family_id=NEW.family_id
    AND role=NEW.role AND revoked=0 AND consumed_by IS NULL AND expires_at>NEW.joined_at
)
BEGIN SELECT RAISE(ABORT,'INVALID_INVITE'); END;
CREATE TRIGGER IF NOT EXISTS bb_members_consume AFTER INSERT ON bb_members
WHEN NEW.joined_via IS NOT NULL
BEGIN UPDATE bb_invites SET consumed_by=NEW.account_id WHERE token_hash=NEW.joined_via; END;
CREATE TRIGGER IF NOT EXISTS bb_owner_protected BEFORE DELETE ON bb_members
WHEN OLD.role='owner'
BEGIN SELECT RAISE(ABORT,'OWNER_PROTECTED'); END;
CREATE TABLE IF NOT EXISTS bb_shared_animals (
  family_id TEXT NOT NULL REFERENCES bb_families(id) ON DELETE CASCADE,
  animal_id TEXT NOT NULL, PRIMARY KEY(family_id,animal_id)
);
CREATE TABLE IF NOT EXISTS bb_animal_grants (
  family_id TEXT NOT NULL, animal_id TEXT NOT NULL, account_id TEXT NOT NULL,
  permission TEXT NOT NULL CHECK(permission IN ('read','write')),
  PRIMARY KEY(family_id,animal_id,account_id),
  FOREIGN KEY(family_id,animal_id) REFERENCES bb_shared_animals(family_id,animal_id) ON DELETE CASCADE,
  FOREIGN KEY(family_id,account_id) REFERENCES bb_members(family_id,account_id) ON DELETE CASCADE
);
CREATE TRIGGER IF NOT EXISTS bb_guest_read_insert BEFORE INSERT ON bb_animal_grants
WHEN NEW.permission='write' AND (SELECT role FROM bb_members WHERE family_id=NEW.family_id AND account_id=NEW.account_id)='guest'
BEGIN SELECT RAISE(ABORT,'GUEST_READ_ONLY'); END;
CREATE TRIGGER IF NOT EXISTS bb_guest_read_update BEFORE UPDATE OF permission ON bb_animal_grants
WHEN NEW.permission='write' AND (SELECT role FROM bb_members WHERE family_id=NEW.family_id AND account_id=NEW.account_id)='guest'
BEGIN SELECT RAISE(ABORT,'GUEST_READ_ONLY'); END;
-- Global policy revision changes on access mutations. Downstream synchronization
-- must query/reconcile it; never use stale permissions from a transfer object.
CREATE TABLE IF NOT EXISTS bb_policy_revisions (
  family_id TEXT PRIMARY KEY REFERENCES bb_families(id) ON DELETE CASCADE,
  revision INTEGER NOT NULL DEFAULT 0
);
CREATE TRIGGER IF NOT EXISTS bb_member_revision_insert AFTER INSERT ON bb_members
BEGIN INSERT INTO bb_policy_revisions VALUES(NEW.family_id,1) ON CONFLICT(family_id) DO UPDATE SET revision=revision+1; END;
CREATE TRIGGER IF NOT EXISTS bb_member_revision_delete AFTER DELETE ON bb_members
BEGIN UPDATE bb_policy_revisions SET revision=revision+1 WHERE family_id=OLD.family_id; END;
CREATE TRIGGER IF NOT EXISTS bb_animal_revision_insert AFTER INSERT ON bb_shared_animals
BEGIN UPDATE bb_policy_revisions SET revision=revision+1 WHERE family_id=NEW.family_id; END;
CREATE TRIGGER IF NOT EXISTS bb_animal_revision_delete AFTER DELETE ON bb_shared_animals
BEGIN UPDATE bb_policy_revisions SET revision=revision+1 WHERE family_id=OLD.family_id; END;
CREATE TRIGGER IF NOT EXISTS bb_grant_revision_insert AFTER INSERT ON bb_animal_grants
BEGIN UPDATE bb_policy_revisions SET revision=revision+1 WHERE family_id=NEW.family_id; END;
CREATE TRIGGER IF NOT EXISTS bb_grant_revision_update AFTER UPDATE ON bb_animal_grants
WHEN OLD.permission<>NEW.permission
BEGIN UPDATE bb_policy_revisions SET revision=revision+1 WHERE family_id=NEW.family_id; END;
CREATE TRIGGER IF NOT EXISTS bb_grant_revision_delete AFTER DELETE ON bb_animal_grants
BEGIN UPDATE bb_policy_revisions SET revision=revision+1 WHERE family_id=OLD.family_id; END;
