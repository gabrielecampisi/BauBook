-- Short-lived Google login handoff. No Google access/refresh tokens or sessions.
CREATE TABLE IF NOT EXISTS bb_google_login (
  state_hash TEXT PRIMARY KEY,
  proof_hash TEXT NOT NULL,
  nonce TEXT NOT NULL,
  phase TEXT NOT NULL CHECK(phase IN ('pending','returned','denied','consumed')),
  sealed_code TEXT,
  expires_at INTEGER NOT NULL
);
CREATE INDEX IF NOT EXISTS bb_google_login_expiry ON bb_google_login(expires_at);
