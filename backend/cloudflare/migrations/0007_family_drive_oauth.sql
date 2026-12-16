-- Short-lived, one-use authorization flow. Callback secrets encrypted in D1.
CREATE TABLE IF NOT EXISTS bb_drive_oauth (
 state_hash TEXT PRIMARY KEY,
 family_id TEXT NOT NULL REFERENCES bb_families(id) ON DELETE CASCADE,
 owner_id TEXT NOT NULL REFERENCES bb_accounts(id) ON DELETE CASCADE,
 session_hash TEXT NOT NULL REFERENCES bb_sessions(token_hash) ON DELETE CASCADE,
 device_id TEXT NOT NULL,
 verifier TEXT NOT NULL,
 code TEXT,
 phase TEXT NOT NULL CHECK(phase IN ('pending','returned','denied','consumed')),
 expires_at INTEGER NOT NULL
);
CREATE INDEX IF NOT EXISTS bb_drive_oauth_expiry ON bb_drive_oauth(expires_at);
