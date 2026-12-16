-- Account-scoped installations, not family seats. Revocation is retained to
-- prevent automatic reactivation with a formerly linked installation id.
CREATE TABLE IF NOT EXISTS bb_devices (
  account_id TEXT NOT NULL REFERENCES bb_accounts(id) ON DELETE CASCADE,
  device_id TEXT NOT NULL CHECK(length(device_id)=32),
  created_at INTEGER NOT NULL,
  last_seen INTEGER NOT NULL,
  revoked INTEGER NOT NULL DEFAULT 0 CHECK(revoked IN (0,1)),
  PRIMARY KEY(account_id,device_id)
);
CREATE INDEX IF NOT EXISTS bb_devices_activity ON bb_devices(account_id,revoked,last_seen);
CREATE TABLE IF NOT EXISTS bb_device_sessions (
  token_hash TEXT PRIMARY KEY REFERENCES bb_sessions(token_hash) ON DELETE CASCADE,
  account_id TEXT NOT NULL,
  device_id TEXT NOT NULL,
  FOREIGN KEY(account_id,device_id) REFERENCES bb_devices(account_id,device_id) ON DELETE CASCADE
);
CREATE INDEX IF NOT EXISTS bb_device_sessions_device ON bb_device_sessions(account_id,device_id);
