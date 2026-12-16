-- F3.3a: private Drive broker, not exposed by the production gateway.
CREATE TABLE IF NOT EXISTS bb_drive_connections (
  family_id TEXT PRIMARY KEY REFERENCES bb_families(id) ON DELETE CASCADE,
  owner_id TEXT NOT NULL REFERENCES bb_accounts(id),
  generation TEXT NOT NULL UNIQUE,
  folder_id TEXT NOT NULL,
  credential TEXT,
  created_at INTEGER NOT NULL,
  disabled_at INTEGER
);
CREATE TABLE IF NOT EXISTS bb_drive_files (
  family_id TEXT NOT NULL REFERENCES bb_families(id) ON DELETE CASCADE,
  generation TEXT NOT NULL REFERENCES bb_drive_connections(generation),
  scope_id INTEGER NOT NULL,
  record_key TEXT NOT NULL,
  revision INTEGER NOT NULL,
  sha TEXT NOT NULL,
  bytes INTEGER NOT NULL,
  drive_id TEXT NOT NULL UNIQUE,
  ready INTEGER NOT NULL DEFAULT 0 CHECK(ready IN (0,1)),
  PRIMARY KEY(family_id,generation,scope_id,record_key,revision)
);
