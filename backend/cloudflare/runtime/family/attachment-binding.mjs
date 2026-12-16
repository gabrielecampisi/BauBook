import {ensure} from './security.mjs';
import {recordKey,integer} from './record-validation.mjs';
export class AttachmentBindingService {
  constructor(db,sync){this.db=db;this.sync=sync;}
  stmt(sql,...args){return this.db.prepare(sql).bind(...args);}
  async begin(actor,p,{write=true}={}){
    ensure(typeof p.attachmentId==='string'&&p.attachmentId.length>0&&p.attachmentId.length<=256&&p.attachmentId.trim()===p.attachmentId&&integer(p.attachmentRevision,1),'INVALID_BINDING');
    const scope=await this.sync.access(actor,p,{write});
    ensure(scope.published&&scope.animal===p.animal,'FORBIDDEN');
    const key=recordKey('attachment',p.attachmentId);
    const row=await this.stmt(`SELECT v.* FROM bb_sync_heads h JOIN bb_sync_versions v USING(scope_id,revision,kind,record_key)
      WHERE h.scope_id=? AND h.kind='attachment' AND h.record_key=? AND h.revision=? AND v.deleted=0`,scope.scopeId,key,p.attachmentRevision).first();
    ensure(row,'BINDING_CONFLICT');
    const data=JSON.parse(row.payload).data;
    ensure(data.sha===p.sha&&data.bytes===p.bytes,'BINDING_CONFLICT');
    const binding={scopeId:scope.scopeId,recordKey:key,attachmentId:p.attachmentId,revision:row.revision,
      parentKind:data.parentKind,parentId:data.parentId,parentKey:recordKey(data.parentKind,data.parentId),mime:data.mime,order:data.order};
    const valid=await this.current(p.familyId,[{id:p.id,animal:p.animal,sha:p.sha,bytes:p.bytes,binding}]);
    ensure(valid.has(p.id),'BINDING_CONFLICT');
    return binding;
  }
  async current(family,items){
    if(!items.length)return new Set();
    // Only trusted transfer bindings from our SQLite coordinator, never client-supplied SQL.
    const rows=(await this.stmt(`WITH input AS (
      SELECT json_extract(value,'$.id') id,json_extract(value,'$.animal') animal,
        json_extract(value,'$.sha') sha,json_extract(value,'$.bytes') bytes,
        json_extract(value,'$.binding.scopeId') scope_id,json_extract(value,'$.binding.recordKey') record_key,
        json_extract(value,'$.binding.revision') revision,json_extract(value,'$.binding.parentKind') parent_kind,
        json_extract(value,'$.binding.parentKey') parent_key FROM json_each(?))
      SELECT i.id FROM input i
      JOIN bb_sync_scopes s ON s.scope_id=i.scope_id AND s.family_id=? AND s.animal_id=i.animal AND s.published=1
      JOIN bb_sync_heads h ON h.scope_id=s.scope_id AND h.kind='attachment' AND h.record_key=i.record_key AND h.revision=i.revision
      JOIN bb_sync_versions v ON v.scope_id=h.scope_id AND v.kind=h.kind AND v.record_key=h.record_key AND v.revision=h.revision AND v.deleted=0
      JOIN bb_sync_heads ph ON ph.scope_id=s.scope_id AND ph.kind=i.parent_kind AND ph.record_key=i.parent_key
      JOIN bb_sync_versions pv ON pv.scope_id=ph.scope_id AND pv.kind=ph.kind AND pv.record_key=ph.record_key AND pv.revision=ph.revision AND pv.deleted=0
      WHERE json_extract(v.payload,'$.data.sha')=i.sha AND json_extract(v.payload,'$.data.bytes')=i.bytes`,JSON.stringify(items),family).run()).results;
    return new Set(rows.map(r=>r.id));
  }
}
