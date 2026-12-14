-- F2.2: owner stages an initial import; other members see it only after publish.
ALTER TABLE bb_sync_scopes ADD COLUMN published INTEGER NOT NULL DEFAULT 0 CHECK(published IN (0,1));
ALTER TABLE bb_sync_scopes ADD COLUMN published_revision INTEGER NOT NULL DEFAULT 0 CHECK(published_revision>=0);
ALTER TABLE bb_sync_access ADD COLUMN start_revision INTEGER NOT NULL DEFAULT 0 CHECK(start_revision>=0);
UPDATE bb_sync_access SET start_revision=COALESCE((SELECT head_revision FROM bb_sync_scopes s WHERE s.family_id=bb_sync_access.family_id AND s.animal_id=bb_sync_access.animal_id),0);
CREATE TRIGGER bb_sync_access_start AFTER INSERT ON bb_sync_access
BEGIN UPDATE bb_sync_access SET start_revision=COALESCE((SELECT head_revision FROM bb_sync_scopes s WHERE s.family_id=NEW.family_id AND s.animal_id=NEW.animal_id),0) WHERE access_id=NEW.access_id; END;
CREATE TRIGGER bb_sync_publication_monotonic BEFORE UPDATE OF published,published_revision ON bb_sync_scopes
WHEN OLD.published=1 AND (NEW.published<>1 OR NEW.published_revision<>OLD.published_revision)
BEGIN SELECT RAISE(ABORT,'PUBLICATION_IMMUTABLE'); END;
-- Manifest paginators must notice owner publication even if grants are unchanged.
CREATE TRIGGER bb_sync_publication_policy AFTER UPDATE OF published ON bb_sync_scopes
WHEN OLD.published=0 AND NEW.published=1
BEGIN UPDATE bb_policy_revisions SET revision=revision+1 WHERE family_id=NEW.family_id; END;
