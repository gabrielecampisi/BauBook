import { FamilyError, ensure, isId } from './security.mjs';
import { FamilyService } from './family-service.mjs';
import { SYNC_LIMITS as L, KINDS, integer, byteLength, canonical, recordKey, validatePush } from './record-validation.mjs';

// Every scope query is constrained by authenticated membership, entitlement and
// current grant. Owner uses accessId=0; non-owner epochs never use zero.
const ACCESS=`SELECT s.scope_id scopeId,s.animal_id animal,s.head_revision head,s.floor_revision floor,s.published,s.published_revision publishedRevision,m.role,
 CASE WHEN m.role='owner' THEN 'write' ELSE g.permission END permission,
 CASE WHEN m.role='owner' THEN 0 ELSE a.access_id END accessId,
 CASE WHEN m.role='owner' THEN s.floor_revision ELSE MAX(s.floor_revision,s.published_revision,a.start_revision) END minimum
 FROM bb_members m JOIN bb_families f ON f.id=m.family_id JOIN bb_entitlements e ON e.id=f.entitlement_id AND e.owner_id=f.owner_id
 JOIN bb_sync_scopes s ON s.family_id=f.id
 LEFT JOIN bb_animal_grants g ON g.family_id=f.id AND g.animal_id=s.animal_id AND g.account_id=m.account_id
 LEFT JOIN bb_sync_access a ON a.family_id=f.id AND a.animal_id=s.animal_id AND a.account_id=m.account_id
 WHERE m.account_id=? AND f.id=? AND e.state='active' AND e.valid_until>? AND
 (m.role='owner' OR (s.published=1 AND a.access_id IS NOT NULL AND g.permission IS NOT NULL))`;
const view=r=>({animal:r.animal,scopeId:r.scopeId,accessId:r.accessId,permission:r.permission,head:r.head,floor:r.minimum,published:!!r.published});
const version=r=>({kind:r.kind,recordKey:r.record_key,revision:r.revision,deleted:!!r.deleted,schemaVersion:r.schema_version,...(r.payload===null?{}:{value:JSON.parse(r.payload)})});
const validScope=p=>integer(p.scopeId,1)&&integer(p.accessId);
const keyValid=v=>typeof v==='string'&&/^[a-f0-9]{64}$/.test(v);
const same=(a,b)=>canonical(a)===canonical(b);
export class SyncService {
  constructor(db,{now=Date.now}={}){this.db=db;this.now=now;this.family=new FamilyService(db,{now});}
  stmt(sql,...args){return this.db.prepare(sql).bind(...args);}
  async rows(sql,...args){return (await this.db.batch([this.stmt(sql,...args)]))[0].results;}
  async access(actor,p,{write=false}={}){
    ensure(validScope(p),'INVALID_SCOPE');
    const r=await this.stmt(`SELECT * FROM (${ACCESS}) WHERE scopeId=?`,actor,p.familyId,this.now(),p.scopeId).first();
    ensure(r,'FORBIDDEN');ensure(r.accessId===p.accessId,'RESET_REQUIRED');
    if(write)ensure(r.permission==='write'&&r.role!=='guest','FORBIDDEN');return r;
  }
  async manifest(actor,p){
    const after=p.afterAnimal??'';ensure(after===''||isId(after),'INVALID_CURSOR');
    ensure(p.policyRevision===undefined||integer(p.policyRevision),'INVALID_CURSOR');
    await this.family.member(p.familyId,actor);
    const [pol,list]=await this.db.batch([
      this.stmt('SELECT revision FROM bb_policy_revisions WHERE family_id=?',p.familyId),
      this.stmt(`SELECT * FROM (${ACCESS}) WHERE animal>? ORDER BY animal LIMIT ?`,actor,p.familyId,this.now(),after,L.manifestRows+1)
    ]);
    const policyRevision=pol.results[0]?.revision??0;ensure(p.policyRevision===undefined||p.policyRevision===policyRevision,'RESET_REQUIRED');
    // Publication changes scope visibility without changing F1 policy. Increment
    // policy revision atomically on publish (see migration trigger below).
    const page=list.results.slice(0,L.manifestRows);return {policyRevision,animals:page.map(view),afterAnimal:page.at(-1)?.animal??after,hasMore:list.results.length>L.manifestRows};
  }
  async snapshot(actor,p){
    const a=await this.access(actor,p),watermark=p.watermark??a.head;
    ensure(integer(watermark)&&watermark<=a.head,'INVALID_CURSOR');ensure(watermark>=a.minimum,'RESET_REQUIRED');
    const after=p.after??null;ensure(after===null||(after&&Object.keys(after).length===2&&KINDS.includes(after.kind)&&keyValid(after.recordKey)),'INVALID_CURSOR');
    ensure(after===null||p.watermark!==undefined,'INVALID_CURSOR');
    // Stable snapshot: select latest version at the requested watermark for each
    // key, so concurrent writes after page 1 cannot change later page contents.
    const rows=watermark===a.head
      ?await this.rows(`SELECT v.* FROM bb_sync_heads h JOIN bb_sync_versions v USING(scope_id,revision,kind,record_key) WHERE h.scope_id=? AND (h.kind,h.record_key)>(?,?) AND v.deleted=0 ORDER BY h.kind,h.record_key LIMIT ?`,a.scopeId,after?.kind??'',after?.recordKey??'',L.snapshotRows+1)
      :await this.rows(`WITH latest AS (
      SELECT kind,record_key,MAX(revision) revision FROM bb_sync_versions
      WHERE scope_id=? AND revision<=? AND (kind,record_key)>(?,?) GROUP BY kind,record_key
    ) SELECT v.* FROM latest l JOIN bb_sync_versions v ON v.scope_id=? AND v.kind=l.kind AND v.record_key=l.record_key AND v.revision=l.revision
      WHERE v.deleted=0 ORDER BY v.kind,v.record_key LIMIT ?`,a.scopeId,watermark,after?.kind??'',after?.recordKey??'',a.scopeId,L.snapshotRows+1);
    const records=[];let bytes=0;for(const row of rows.slice(0,L.snapshotRows)){const v=version(row),n=byteLength(JSON.stringify(v));if(records.length&&bytes+n>L.pageBytes)break;records.push(v);bytes+=n;}
    const last=records.at(-1);return {scopeId:a.scopeId,accessId:a.accessId,watermark,records,after:last?{kind:last.kind,recordKey:last.recordKey}:after,hasMore:rows.length>records.length};
  }
  async pull(actor,p){
    const a=await this.access(actor,p);ensure(integer(p.after)&&p.after<=a.head,'INVALID_CURSOR');ensure(p.after>=a.minimum,'RESET_REQUIRED');
    if(p.after===a.head)return {groups:[],cursor:p.after,hasMore:false};
    const rows=await this.rows(`WITH page AS (SELECT revision,committed_at FROM bb_sync_commits WHERE scope_id=? AND revision>? AND revision<=? ORDER BY revision LIMIT ?)
      SELECT v.*,p.committed_at FROM page p JOIN bb_sync_versions v ON v.scope_id=? AND v.revision=p.revision ORDER BY v.revision,v.kind,v.record_key`,a.scopeId,p.after,a.head,L.deltaGroups,a.scopeId);
    const grouped=new Map();for(const row of rows){if(!grouped.has(row.revision))grouped.set(row.revision,{revision:row.revision,committedAt:row.committed_at,records:[]});grouped.get(row.revision).records.push(version(row));}
    const groups=[];let bytes=0,cursor=p.after;
    for(const group of grouped.values()){ensure(group.revision===cursor+1,'RESET_REQUIRED');const n=byteLength(JSON.stringify(group));if(groups.length&&bytes+n>L.pageBytes)break;groups.push(group);cursor=group.revision;bytes+=n;}
    ensure(groups.length>0,'RESET_REQUIRED');return {groups,cursor,hasMore:cursor<a.head};
  }
  async push(actor,p){
    const a=await this.access(actor,p,{write:true});const {changes,digest}=validatePush(p);
    const receipt=await this.stmt('SELECT revision,request_hash,committed_at FROM bb_sync_commits WHERE scope_id=? AND actor_id=? AND device_id=? AND mutation_id=?',a.scopeId,actor,p.deviceId,p.mutationId).first();
    if(receipt){ensure(receipt.request_hash===digest,'MUTATION_CONFLICT');return {revision:receipt.revision,committedAt:receipt.committed_at,replayed:true};}
    ensure(p.cursor>=a.minimum,'RESET_REQUIRED');ensure(p.cursor<=a.head&&changes.every(c=>c.baseRevision<=p.cursor),'INVALID_CURSOR');
    // Fetch changed rows and any parent/renewal references in a single indexed query.
    const refs=new Map(),add=(kind,key)=>refs.set(`${kind}:${key}`,{kind,key});
    for(const c of changes){add(c.kind,c.key);if(!c.deleted){if(c.kind==='dose_day')add('entry',recordKey('entry',c.recordId));if(c.kind==='attachment')add(c.data.parentKind,recordKey(c.data.parentKind,c.data.parentId));if(c.kind==='entry'&&c.data.renewedById)add('entry',recordKey('entry',c.data.renewedById));}}
    const rows=await this.rows(`SELECT v.* FROM json_each(?) j JOIN bb_sync_heads h ON h.scope_id=? AND h.kind=json_extract(j.value,'$.kind') AND h.record_key=json_extract(j.value,'$.key') JOIN bb_sync_versions v USING(scope_id,revision,kind,record_key)`,JSON.stringify([...refs.values()]),a.scopeId);
    const old=new Map(rows.map(r=>[`${r.kind}:${r.record_key}`,r])),pending=new Map(changes.map(c=>[`${c.kind}:${c.key}`,c]));
    const liveData=(kind,id)=>{const k=`${kind}:${recordKey(kind,id)}`,c=pending.get(k);if(c)return c.deleted?null:c.data;const r=old.get(k);return r&&!r.deleted?JSON.parse(r.payload).data:null;};
    const summaries=[];
    for(const c of changes){
      const previous=old.get(`${c.kind}:${c.key}`);ensure((previous?.revision??0)===c.baseRevision,'REVISION_CONFLICT');ensure(!previous?.deleted,'REVISION_CONFLICT');
      const prior=previous?JSON.parse(previous.payload).data:null;
      // Never silently change an entry's type or overwrite a closed renewal.
      if(c.kind==='entry'&&prior&&!c.deleted){ensure(prior.type===c.data.type,'INVALID_RECORD');if(prior.renewedById)ensure(prior.renewedById===c.data.renewedById,'REVISION_CONFLICT');}
      if(!c.deleted){if(c.kind==='dose_day')ensure(liveData('entry',c.recordId)?.type==='therapy','REFERENCE_CONFLICT');if(c.kind==='attachment')ensure(liveData(c.data.parentKind,c.data.parentId),'REFERENCE_CONFLICT');
        if(c.kind==='entry'&&c.data.renewedById){const next=liveData('entry',c.data.renewedById);ensure(['vaccine','parasite','deworming'].includes(c.data.type)&&next?.type===c.data.type,'REFERENCE_CONFLICT');
          // Once published, a new renewal must close and create in one commit.
          if(a.published&&!prior?.renewedById){const target=pending.get(`entry:${recordKey('entry',c.data.renewedById)}`);ensure(target&&!target.deleted&&target.baseRevision===0,'REFERENCE_CONFLICT');}
        }}
      const fields=c.deleted?[]:[...new Set([...Object.keys(prior??{}),...Object.keys(c.data)])].filter(k=>!same(prior?.[k],c.data[k])).sort();
      // Actual changes only: don't manufacture an audit entry for repeated no-op saves.
      ensure(c.deleted||!prior||fields.length>0,'NO_CHANGE');
      summaries.push({kind:c.kind,recordKey:c.key,action:c.deleted?'delete':previous?'update':'create',fields,...(c.kind==='entry'?{entryType:c.deleted?prior.type:c.data.type}:{})});
    }
    const revision=a.head+1,at=this.now();ensure(integer(revision,1),'REVISION_CONFLICT');
    // Insert with a NOT NULL guard: if the head/permission/epoch changed between
    // preflight and transaction, SQL must abort the ENTIRE batch (zero-row UPDATE
    // alone would not roll back D1). No client-supplied actor or timestamps.
    const statements=[this.stmt(`INSERT INTO bb_sync_commits(scope_id,revision,actor_id,device_id,mutation_id,request_hash,committed_at) VALUES(
      (SELECT scopeId FROM (${ACCESS}) WHERE scopeId=? AND accessId=? AND permission='write' AND role<>'guest' AND head=?),?,?,?,?,?,?)`,actor,p.familyId,at,a.scopeId,a.accessId,a.head,revision,actor,p.deviceId,p.mutationId,digest,at)];
    for(const c of changes){statements.push(this.stmt('INSERT INTO bb_sync_versions VALUES(?,?,?,?,?,?,?)',a.scopeId,revision,c.kind,c.key,1,c.deleted?1:0,c.payload));
      statements.push(this.stmt('INSERT INTO bb_sync_heads VALUES(?,?,?,?) ON CONFLICT(scope_id,kind,record_key) DO UPDATE SET revision=excluded.revision',a.scopeId,c.kind,c.key,revision));}
    statements.push(this.stmt('UPDATE bb_sync_scopes SET head_revision=? WHERE scope_id=?',revision,a.scopeId));
    statements.push(this.stmt('INSERT INTO bb_sync_audit(family_id,scope_id,animal_id,revision,actor_id,committed_at,changes) VALUES(?,?,?,?,?,?,?)',p.familyId,a.scopeId,a.animal,revision,actor,at,JSON.stringify(summaries)));
    try{await this.db.batch(statements);}catch(error){
      // Never expose D1 internals. If a write lost its response, check receipt
      // only under still-current authorization. Otherwise fail closed.
      const fresh=await this.access(actor,p,{write:true});const r=await this.stmt('SELECT revision,request_hash,committed_at FROM bb_sync_commits WHERE scope_id=? AND actor_id=? AND device_id=? AND mutation_id=?',a.scopeId,actor,p.deviceId,p.mutationId).first();
      if(r){ensure(r.request_hash===digest,'MUTATION_CONFLICT');return {revision:r.revision,committedAt:r.committed_at,replayed:true};}
      if(fresh.head!==a.head)throw new FamilyError('REVISION_CONFLICT');throw error;
    }
    return {revision,committedAt:at,replayed:false};
  }
  async publish(actor,p){
    const a=await this.access(actor,p,{write:true});ensure(a.role==='owner','FORBIDDEN');ensure(integer(p.expectedHead,1)&&integer(p.expectedCount,1),'INVALID_REQUEST');
    if(a.published){ensure(a.publishedRevision===p.expectedHead,'REVISION_CONFLICT');return {published:true,revision:a.publishedRevision};}
    const result=await this.stmt(`UPDATE bb_sync_scopes SET published=1,published_revision=head_revision WHERE scope_id=? AND published=0 AND head_revision=? AND EXISTS(SELECT 1 FROM (${ACCESS}) WHERE scopeId=? AND role='owner' AND accessId=0) AND
      (SELECT count(*) FROM bb_sync_heads h JOIN bb_sync_versions v USING(scope_id,revision,kind,record_key) WHERE h.scope_id=? AND v.deleted=0)=? AND
      EXISTS(SELECT 1 FROM bb_sync_heads h JOIN bb_sync_versions v USING(scope_id,revision,kind,record_key) WHERE h.scope_id=? AND h.kind='profile' AND v.deleted=0)
      RETURNING scope_id,published_revision`,a.scopeId,p.expectedHead,actor,p.familyId,this.now(),a.scopeId,a.scopeId,p.expectedCount,a.scopeId).run();
    // D1 metadata can count side effects (the publication policy trigger). The
    // actual target row returned by UPDATE is authoritative, not meta.changes.
    const published=result.results??[];
    ensure(published.length===1&&published[0].scope_id===a.scopeId&&published[0].published_revision===p.expectedHead,'PUBLICATION_CONFLICT');
    return {published:true,revision:published[0].published_revision};
  }
  async audit(actor,p){
    await this.family.owner(p.familyId,actor);const before=p.before??Number.MAX_SAFE_INTEGER;ensure(integer(before,1),'INVALID_CURSOR');
    const rows=await this.rows('SELECT audit_id,animal_id,scope_id,revision,actor_id,committed_at,changes FROM bb_sync_audit WHERE family_id=? AND audit_id<? ORDER BY audit_id DESC LIMIT ?',p.familyId,before,L.auditRows+1);
    const page=rows.slice(0,L.auditRows);return {entries:page.map(r=>({auditId:r.audit_id,animal:r.animal_id,scopeId:r.scope_id,revision:r.revision,actorId:r.actor_id,committedAt:r.committed_at,changes:JSON.parse(r.changes)})),before:page.at(-1)?.audit_id??before,hasMore:rows.length>L.auditRows};
  }
}
