import { ensure } from './security.mjs';
import { integer } from './record-validation.mjs';
/** Internal, synthetic-test-only prototype. No route, schedule or production
 * caller: retention and metering must be approved and serialized with sync.
 * Preserve the last version <= floor for each record AND all newer versions,
 * current heads (including tombstones), commit/receipt headers, audit. */
export async function compactObsoleteVersions(db,{scopeId,floor,expectedHead,maxRows=100}){
  ensure(integer(scopeId,1)&&integer(floor)&&integer(expectedHead)&&floor<=expectedHead&&integer(maxRows,1,100),'INVALID_CURSOR');
  const stmt=(sql,...args)=>db.prepare(sql).bind(...args);
  const [updated,deleted]=await db.batch([
    stmt(`UPDATE bb_sync_scopes SET floor_revision=? WHERE scope_id=? AND head_revision=? AND floor_revision<=? RETURNING scope_id,floor_revision`,floor,scopeId,expectedHead,floor),
    stmt(`DELETE FROM bb_sync_versions WHERE scope_id=? AND (revision,kind,record_key) IN (
      SELECT v.revision,v.kind,v.record_key FROM bb_sync_versions v JOIN bb_sync_scopes s ON s.scope_id=v.scope_id
      WHERE v.scope_id=? AND s.head_revision=? AND s.floor_revision=? AND v.revision<?
      AND EXISTS(SELECT 1 FROM bb_sync_versions n WHERE n.scope_id=v.scope_id AND n.kind=v.kind AND n.record_key=v.record_key AND n.revision>v.revision AND n.revision<=?)
      AND NOT EXISTS(SELECT 1 FROM bb_sync_heads h WHERE h.scope_id=v.scope_id AND h.kind=v.kind AND h.record_key=v.record_key AND h.revision=v.revision)
      ORDER BY v.revision,v.kind,v.record_key LIMIT ?) RETURNING revision,kind,record_key`,scopeId,scopeId,expectedHead,floor,floor,floor,maxRows)
  ]);
  ensure(updated.results?.length===1,'REVISION_CONFLICT');return {floor,removed:deleted.results?.length??0};
}
