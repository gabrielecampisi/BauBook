-- F2.3: durable receipts for equivalent concurrent single-record operations;
-- these do not allocate a revision or manufacture an audit event.
CREATE TABLE bb_sync_noop_receipts (
  scope_id INTEGER NOT NULL REFERENCES bb_sync_scopes(scope_id) ON DELETE CASCADE,
  actor_id TEXT NOT NULL REFERENCES bb_accounts(id),
  device_id TEXT NOT NULL,
  mutation_id TEXT NOT NULL,
  request_hash TEXT NOT NULL CHECK(length(request_hash)=64 AND request_hash NOT GLOB '*[^0-9a-f]*'),
  revision INTEGER NOT NULL CHECK(revision>0),
  committed_at INTEGER NOT NULL CHECK(committed_at>=0),
  PRIMARY KEY(scope_id,actor_id,device_id,mutation_id)
);
CREATE INDEX bb_sync_noop_time ON bb_sync_noop_receipts(scope_id,committed_at);
-- Reverse renewal links, independent of version-history compaction. Source is
-- the current entry; target id is the original opaque entry identifier.
CREATE TABLE bb_sync_renewal_links (
  scope_id INTEGER NOT NULL REFERENCES bb_sync_scopes(scope_id) ON DELETE CASCADE,
  source_key TEXT NOT NULL,
  source_id TEXT NOT NULL,
  target_id TEXT NOT NULL,
  PRIMARY KEY(scope_id,source_key)
);
CREATE INDEX bb_sync_renewal_target ON bb_sync_renewal_links(scope_id,target_id);
CREATE INDEX bb_sync_renewal_source ON bb_sync_renewal_links(scope_id,source_id);
-- Synthetic F2.2 databases may contain existing links. Do not rewrite history.
INSERT INTO bb_sync_renewal_links(scope_id,source_key,source_id,target_id)
SELECT h.scope_id,h.record_key,json_extract(v.payload,'$.recordId'),json_extract(v.payload,'$.data.renewedById')
FROM bb_sync_heads h JOIN bb_sync_versions v USING(scope_id,revision,kind,record_key)
WHERE h.kind='entry' AND v.deleted=0 AND json_type(v.payload,'$.data.renewedById')='text';
-- One mutation ID cannot be recorded in both receipt stores, even if future
-- internal code accidentally bypasses gateway serialization.
CREATE TRIGGER bb_sync_noop_unique BEFORE INSERT ON bb_sync_noop_receipts
WHEN EXISTS(SELECT 1 FROM bb_sync_commits c WHERE c.scope_id=NEW.scope_id AND c.actor_id=NEW.actor_id AND c.device_id=NEW.device_id AND c.mutation_id=NEW.mutation_id)
BEGIN SELECT RAISE(ABORT,'MUTATION_CONFLICT'); END;
CREATE TRIGGER bb_sync_commit_unique BEFORE INSERT ON bb_sync_commits
WHEN EXISTS(SELECT 1 FROM bb_sync_noop_receipts r WHERE r.scope_id=NEW.scope_id AND r.actor_id=NEW.actor_id AND r.device_id=NEW.device_id AND r.mutation_id=NEW.mutation_id)
BEGIN SELECT RAISE(ABORT,'MUTATION_CONFLICT'); END;
