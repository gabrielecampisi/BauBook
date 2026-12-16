import {test} from 'node:test';
import assert from 'node:assert/strict';
import {openD1} from './d1-shim.mjs';
import {storageFixture} from './storage-shim.mjs';
import {TransferCoordinatorEngine} from '../runtime/coordinator.mjs';
import {FamilyGateway} from '../runtime/family/gateway.mjs';
import {dispatchEnvelope} from '../runtime/family/api.mjs';
import {syncSmoke} from '../runtime/family/sync-smoke-scenario.mjs';
import {validateChange,recordKey} from '../runtime/family/record-validation.mjs';
const fixture=t=>{const db=openD1({sync:true});t.after(()=>db.close());const {storage}=storageFixture(t);let clock=100000;const now=()=>clock;const engine=new TransferCoordinatorEngine(storage,{now});const gateway=new FamilyGateway(db,engine,{now,providers:['google'],verifier:async({provider,nonce,idToken})=>{assert.ok(idToken.startsWith(`fixture:${nonce}:`));return {provider,subject:idToken.split(':').at(-1)};}});return {db,gateway,now,advance:ms=>clock+=ms,dispatch:r=>dispatchEnvelope(gateway,r)};};
test('protected sync HTTP end-to-end: publication/delta/atomicity/retry/tombstone/audit/revocation',async t=>{const {gateway,dispatch,now}=fixture(t);const r=await syncSmoke(dispatch,e=>gateway.family.recordVerifiedEntitlement({...e,validUntil:now()+10000}));assert.equal(r.ok,true);t.diagnostic(r.checks.join(', '));});
test('strict validation accepts composite legacy identifiers and rejects personal fields, files and invalid doses',()=>{
  const c={kind:'entry',recordId:'template:animal',baseRevision:0,deleted:false,data:{type:'therapy',date:'2026-12-14T00:00:00.000',title:'Synthetic',reminders:[{everyDays:1,hour:8,minute:30}]}};
  assert.equal(validateChange(c).key,recordKey('entry','template:animal'));
  for(const data of [{...c.data,path:'/local/file'},{...c.data,extraPaths:[]},{...c.data,apiKey:'secret'},{...c.data,notes:'data:image/png;base64,aaaa'},{...c.data,date:'2026-02-30'},{...c.data,reminders:[{everyDays:1,hour:25,minute:0}]}])assert.throws(()=>validateChange({...c,data}),e=>e.code==='INVALID_RECORD');
  assert.throws(()=>validateChange({kind:'profile',recordId:'profile',baseRevision:0,deleted:false,data:{name:'Pet',type:'dog',birthDate:'2020-01-01',ownerPhone:'123'}}),e=>e.code==='INVALID_RECORD');
  assert.throws(()=>validateChange({kind:'dose_day',recordId:'x',day:'2026-02-29',baseRevision:0,deleted:false,data:{done:true}}),e=>e.code==='INVALID_RECORD');
});
async function setup(f){
  const {gateway,now}=f;const account=async name=>{const c=await gateway.identity.challenge('google');return gateway.identity.complete({provider:'google',nonce:c.nonce,idToken:`fixture:${c.nonce}:${name}`});};
  const o=await account('owner'),m=await account('member');const send=(a,action,payload)=>gateway.dispatch({session:a.session,action,payload});
  await gateway.family.recordVerifiedEntitlement({entitlementId:'ent',ownerId:o.accountId,validUntil:now()+10000,state:'active'});
  const {familyId}=await send(o,'createFamily',{entitlementId:'ent'}),family={familyId},pet={...family,animal:'pet'};
  const {token}=await send(o,'createInvite',{...family,role:'member'});await send(m,'acceptInvite',{token});await send(o,'shareAnimal',pet);await send(o,'grant',{...pet,target:m.accountId,permission:'write'});
  const manifest=async a=>(await send(a,'syncManifest',family)).animals[0];const scope=async a=>{const r=await manifest(a);return {...family,scopeId:r.scopeId,accessId:r.accessId};};
  const change=(kind,recordId,baseRevision,data)=>({kind,recordId,baseRevision,deleted:false,data});
  const push=async(a,sc,cursor,mutationId,changes)=>send(a,'syncPush',{...sc,cursor,deviceId:'device',mutationId,changes});
  const os=await scope(o);const profile=change('profile','profile',0,{name:'Synthetic',type:'dog',birthDate:'2020-01-01'});
  return {o,m,send,scope,push,os,profile,change,pet,family};
}
test('snapshot pagination stays at watermark while concurrent edits and deletes occur; pull groups never split',async t=>{
  const f=fixture(t),{o,m,send,scope,push,os,profile,change}=await setup(f);
  const journal=(id,rev,text)=>change('journal',id,rev,{kind:'note',date:'2026-12-14',text});
  await push(o,os,0,'one',[profile,...Array.from({length:11},(_,i)=>journal(`j${i}`,0,`original ${i}`))]);
  await push(o,os,1,'two',[journal('j11',0,'original 11'),journal('j12',0,'original 12')]);
  await send(o,'syncPublish',{...os,expectedHead:2,expectedCount:14});const ms=await scope(m);
  const page=await send(m,'syncSnapshot',ms);assert.equal(page.watermark,2);assert.equal(page.records.length,12);assert.equal(page.hasMore,true);
  // Modify and delete records not yet fetched in page 1. Page 2 must return historical values.
  const pending=['j0','j1','j2','j3','j4','j5','j6','j7','j8','j9','j10','j11','j12'].filter(id=>!page.records.some(r=>r.value.recordId===id));assert.ok(pending.length>0);
  const target=pending[0],base=['j11','j12'].includes(target)?2:1;
  await push(o,os,2,'three',[journal(target,base,'edited after first page'),journal('later',0,'new later')]);
  const second=await send(m,'syncSnapshot',{...ms,watermark:page.watermark,after:page.after});assert.equal(second.hasMore,false);assert.equal(page.records.length+second.records.length,14);assert.ok(second.records.some(r=>r.value.recordId===target&&r.value.data.text.startsWith('original')));assert.ok(!second.records.some(r=>r.value.recordId==='later'));
  const delta=await send(m,'syncPull',{...ms,after:2});assert.equal(delta.groups.length,1);assert.equal(delta.groups[0].records.length,2);assert.equal(delta.cursor,3);
  f.db.raw.prepare('UPDATE bb_sync_scopes SET floor_revision=3 WHERE scope_id=?').run(os.scopeId);await assert.rejects(send(m,'syncSnapshot',{...ms,watermark:2,after:page.after}),e=>e.code==='RESET_REQUIRED');
});
test('clinical mutation failure rolls back data, head, receipt and audit; duplicate no-op rejected',async t=>{
  const f=fixture(t),{o,send,push,os,profile,change}=await setup(f);await push(o,os,0,'one',[profile]);
  await assert.rejects(push(o,os,1,'noop',[{...profile,baseRevision:1}]),e=>e.code==='NO_CHANGE');
  f.db.raw.exec("CREATE TRIGGER reject_audit BEFORE INSERT ON bb_sync_audit BEGIN SELECT RAISE(ABORT,'fixture failure'); END;");
  const edit=change('profile','profile',1,{...profile.data,name:'changed'});
  await assert.rejects(push(o,os,1,'fail',[edit]));
  const snap=await send(o,'syncSnapshot',os);assert.equal(snap.watermark,1);assert.equal(snap.records[0].value.data.name,'Synthetic');
  for(const table of ['bb_sync_commits','bb_sync_versions','bb_sync_audit'])assert.equal(f.db.raw.prepare(`SELECT count(*) n FROM ${table}`).get().n,1);
  f.db.raw.exec('DROP TRIGGER reject_audit');await push(o,os,1,'fail',[edit]);assert.equal((await send(o,'syncAudit',{familyId:os.familyId})).entries.length,2);
});
test('day-level medicine state, conflict, and entitlement re-check',async t=>{
  const f=fixture(t),{o,m,send,scope,push,os,profile,change}=await setup(f);
  const entry=change('entry','therapy:pet',0,{type:'therapy',title:'T',date:'2026-12-14'});
  await push(o,os,0,'one',[profile,entry]);await send(o,'syncPublish',{...os,expectedHead:1,expectedCount:2});const ms=await scope(m);
  const dose={...change('dose_day','therapy:pet',0,{done:true}),day:'2026-12-14'};await push(m,ms,1,'done',[dose]);
  await assert.rejects(push(o,os,1,'race',[{...dose,data:{done:false}}]),e=>e.code==='REVISION_CONFLICT');
  await push(o,os,2,'undo',[{...dose,baseRevision:2,data:{done:false}}]);assert.equal((await send(m,'syncPull',{...ms,after:2})).groups[0].records[0].value.data.done,false);
  f.advance(10000);await assert.rejects(send(m,'syncPull',{...ms,after:3}),e=>e.code==='FORBIDDEN');await assert.rejects(send(o,'syncAudit',{familyId:os.familyId}),e=>e.code==='FORBIDDEN');
});
test('write gate aborts whole batch if a grant is revoked between preflight and commit',async t=>{
  const f=fixture(t),{o,m,send,scope,push,os,profile,change,pet}=await setup(f);
  await push(o,os,0,'one',[profile]);await send(o,'syncPublish',{...os,expectedHead:1,expectedCount:1});const ms=await scope(m);
  const batch=f.db.batch.bind(f.db);let injected=false;
  f.db.batch=async statements=>{if(!injected&&statements[0].sql.includes('INSERT INTO bb_sync_commits')){injected=true;f.db.raw.prepare('DELETE FROM bb_animal_grants WHERE family_id=? AND animal_id=? AND account_id=?').run(pet.familyId,pet.animal,m.accountId);}return batch(statements);};
  await assert.rejects(push(m,ms,1,'revoked',[change('journal','x',0,{kind:'note',date:'2026-12-14',text:'not committed'})]),e=>e.code==='FORBIDDEN');assert.equal(injected,true);
  assert.equal((await send(o,'syncSnapshot',os)).watermark,1);assert.equal((await send(o,'syncAudit',{familyId:os.familyId})).entries.length,1);
});
test('publication checks returned target row, not D1 metadata including trigger side effects',async t=>{
  const f=fixture(t),{o,m,send,scope,push,os,profile,family}=await setup(f);
  await push(o,os,0,'initial',[profile]);
  // Simulate D1's different accounting: the direct update plus policy trigger.
  const original=f.db.prepare.bind(f.db);f.db.prepare=sql=>{
    const stmt=original(sql);if(!sql.startsWith('UPDATE bb_sync_scopes SET published=1'))return stmt;
    return {bind(...args){const bound=stmt.bind(...args);return {async run(){const result=await bound.run();return {...result,meta:{...result.meta,changes:result.results.length?2:0}};}};}};
  };
  const before=(await send(o,'syncManifest',family)).policyRevision;
  await assert.rejects(send(o,'syncPublish',{...os,expectedHead:1,expectedCount:2}),e=>e.code==='PUBLICATION_CONFLICT');
  assert.equal((await send(m,'syncManifest',family)).animals.length,0);
  const result=await send(o,'syncPublish',{...os,expectedHead:1,expectedCount:1});assert.equal(result.published,true);assert.equal(result.revision,1);
  assert.equal((await send(o,'syncManifest',family)).policyRevision,before+1);assert.equal((await scope(m)).scopeId,os.scopeId);
  const retry=await send(o,'syncPublish',{...os,expectedHead:1,expectedCount:1});assert.deepEqual(retry,result);assert.equal((await send(o,'syncManifest',family)).policyRevision,before+1);
});
test('F2.3: equivalent concurrent day confirmation returns durable receipt, never duplicates revision or audit',async t=>{
  const f=fixture(t),{o,m,send,scope,push,os,profile,change}=await setup(f);
  await push(o,os,0,'initial',[profile,change('entry','therapy',0,{type:'therapy',title:'Synthetic',date:'2026-12-14'})]);await send(o,'syncPublish',{...os,expectedHead:1,expectedCount:2});const ms=await scope(m);
  const dose={...change('dose_day','therapy',0,{done:true}),day:'2026-12-14'};
  await push(m,ms,1,'first',[dose]);const result=await push(o,os,1,'second',[dose]);assert.equal(result.alreadyApplied,true);assert.equal(result.revision,2);assert.equal(result.replayed,false);
  const retry=await push(o,os,1,'second',[dose]);assert.equal(retry.replayed,true);assert.equal(retry.alreadyApplied,true);
  await assert.rejects(push(o,os,1,'second',[{...dose,data:{done:false}}]),e=>e.code==='MUTATION_CONFLICT');
  assert.equal((await send(o,'syncAudit',{familyId:os.familyId})).entries.length,2);assert.equal((await send(o,'syncPull',{...os,after:2})).groups.length,0);
  await assert.rejects(push(o,os,1,'opposite',[{...dose,data:{done:false}}]),e=>e.code==='REVISION_CONFLICT');
});
test('F2.3: preview proposes only independent cosmetic changes; clinical and overlapping changes need review',async t=>{
  const f=fixture(t),{o,m,send,scope,push,os,profile,change}=await setup(f);
  const p={...profile,data:{...profile.data,coat:'white',breed:'mixed',allergies:''}};await push(o,os,0,'initial',[p]);await send(o,'syncPublish',{...os,expectedHead:1,expectedCount:1});const ms=await scope(m);
  const server={...p,baseRevision:1,data:{...p.data,coat:'black'}};await push(o,os,1,'server',[server]);
  const local={...p,baseRevision:1,data:{...p.data,name:'Changed'}};
  const preview=async(c)=>send(m,'syncPreview',{...ms,cursor:1,deviceId:'device',mutationId:'proposal',changes:[c]});
  const reviewed=await preview(local);assert.equal(reviewed.records[0].status,'safe_merge');assert.equal(reviewed.records[0].suggestion.data.coat,'black');assert.equal(reviewed.records[0].suggestion.data.name,'Changed');assert.equal(reviewed.records[0].suggestion.baseRevision,2);
  assert.equal((await preview({...local,data:{...p.data,coat:'brown'}})).records[0].status,'manual_review');
  assert.equal((await preview({...local,data:{...p.data,allergies:'synthetic note'}})).records[0].status,'manual_review');
  assert.equal((await send(o,'syncAudit',{familyId:os.familyId})).entries.length,2);
  await push(m,ms,reviewed.head,'rebased',[reviewed.records[0].suggestion]);assert.equal((await send(m,'syncSnapshot',ms)).records[0].value.data.name,'Changed');
  // A second device with old proposal must still pass CAS, even after preview.
  await assert.rejects(push(o,os,2,'stale-suggestion',[{...reviewed.records[0].suggestion,data:{...reviewed.records[0].suggestion.data,breed:'other'}}]),e=>e.code==='REVISION_CONFLICT');
});
test('F2.3: deleted records cannot resurrect; stale duplicate deletion is idempotent; parent-bound attachments',async t=>{
  const f=fixture(t),{o,m,send,scope,push,os,profile,change}=await setup(f);
  const entry=change('entry','visit',0,{type:'visit',title:'Synthetic',date:'2026-12-14'}),att=change('attachment','a',0,{parentKind:'entry',parentId:'visit',sha:'a'.repeat(64),bytes:100,mime:'application/pdf',order:0});
  await push(o,os,0,'initial',[profile,entry,att]);await send(o,'syncPublish',{...os,expectedHead:1,expectedCount:3});const ms=await scope(m);
  await push(m,ms,1,'replace',[{...att,baseRevision:1,data:{...att.data,sha:'b'.repeat(64)}}]);
  await assert.rejects(push(o,os,1,'racing-file',[{...att,baseRevision:1,data:{...att.data,sha:'c'.repeat(64)}}]),e=>e.code==='REVISION_CONFLICT');
  await assert.rejects(push(o,os,2,'move',[{...att,baseRevision:2,data:{...att.data,parentKind:'profile',parentId:'profile'}}]),e=>e.code==='DEPENDENCY_CONFLICT');
  const del={kind:'entry',recordId:'visit',baseRevision:1,deleted:true,data:null};await push(o,os,2,'delete',[del]);
  const dup=await push(m,ms,2,'duplicate-delete',[del]);assert.equal(dup.alreadyApplied,true);
  const preview=await send(m,'syncPreview',{...ms,cursor:2,mutationId:'obsolete',deviceId:'d',changes:[{...entry,baseRevision:1,data:{...entry.data,title:'edited'}}]});assert.equal(preview.records[0].status,'deleted_on_server');
  await assert.rejects(push(m,ms,3,'revive',[{...entry,baseRevision:3}]),e=>e.code==='REVISION_CONFLICT');
  await assert.rejects(push(m,ms,3,'edit-orphan',[{...att,baseRevision:2,data:{...att.data,sha:'d'.repeat(64)}}]),e=>e.code==='REFERENCE_CONFLICT');
  // Children are retained for history; client must not display them without parent.
  const snap=await send(o,'syncSnapshot',os);assert.equal(snap.records.some(r=>r.kind==='entry'),false);assert.equal(snap.records.some(r=>r.kind==='attachment'),true);
  assert.equal((await send(o,'syncAudit',{familyId:os.familyId})).entries[0].changes[0].childPolicy,'archive');
});
test('F2.3: renewal links forbid duplicate successor and cycles; explicit reopen/delete pair only',async t=>{
  const f=fixture(t),{o,send,push,os,profile,change}=await setup(f);
  const v=id=>change('entry',id,0,{type:'vaccine',title:id,date:'2026-12-14',nextDate:null,nextDateExplicit:true});const a=v('a'),b=v('b');
  await push(o,os,0,'initial',[profile,a,b]);
  await assert.rejects(push(o,os,1,'cycle',[{...a,baseRevision:1,data:{...a.data,renewedById:'b'}},{...b,baseRevision:1,data:{...b.data,renewedById:'a'}}]),e=>e.code==='DEPENDENCY_CONFLICT');
  await push(o,os,1,'link',[{...a,baseRevision:1,data:{...a.data,renewedById:'b'}}]);
  await assert.rejects(push(o,os,2,'linked-twice',[{...v('c'),data:{...v('c').data,renewedById:'b'}}]),e=>e.code==='DEPENDENCY_CONFLICT');
  await send(o,'syncPublish',{...os,expectedHead:2,expectedCount:3});
  const del={kind:'entry',recordId:'b',baseRevision:1,deleted:true,data:null};await assert.rejects(push(o,os,2,'bad-delete',[del]),e=>e.code==='DEPENDENCY_CONFLICT');
  const reopened={...a,baseRevision:2,data:{...a.data,renewedById:null,previousNextDate:null},intent:'reopen_renewal'};
  await assert.rejects(push(o,os,2,'bad-reopen',[reopened]),e=>e.code==='DEPENDENCY_CONFLICT');
  await assert.rejects(push(o,os,2,'bad-extra',[{...reopened,data:{...reopened.data,title:'unrelated edit'}},del]),e=>e.code==='DEPENDENCY_CONFLICT');
  await push(o,os,2,'paired',[reopened,del]);assert.equal(f.db.raw.prepare('SELECT count(*) n FROM bb_sync_renewal_links').get().n,0);assert.equal((await send(o,'syncPull',{...os,after:2})).groups[0].records.length,2);
});
test('F2.3: bounded compaction preserves baseline, current tombstone, receipt, audit, and blocks stale devices',async t=>{
  const {compactObsoleteVersions}=await import('../runtime/family/history-compaction.mjs');
  const f=fixture(t),{o,m,send,scope,push,os,profile,change}=await setup(f);const j=change('journal','note',0,{kind:'note',date:'2026-12-14',text:'first'});
  await push(o,os,0,'initial',[profile,j]);await send(o,'syncPublish',{...os,expectedHead:1,expectedCount:2});const ms=await scope(m);
  await push(o,os,1,'second',[{...j,baseRevision:1,data:{...j.data,text:'second'}}]);
  await push(o,os,2,'third',[{...j,baseRevision:2,data:{...j.data,text:'third'}}]);
  await push(o,os,3,'fourth',[{kind:'journal',recordId:'note',baseRevision:3,deleted:true,data:null}]);
  const r=await compactObsoleteVersions(f.db,{scopeId:os.scopeId,floor:3,expectedHead:4,maxRows:1});assert.equal(r.removed,1);
  const next=await compactObsoleteVersions(f.db,{scopeId:os.scopeId,floor:3,expectedHead:4,maxRows:100});assert.equal(next.removed,1);
  const snap=await send(m,'syncSnapshot',{...ms,watermark:3});assert.equal(snap.records.find(v=>v.kind==='journal').value.data.text,'third');
  assert.equal((await send(m,'syncPull',{...ms,after:3})).groups[0].records[0].deleted,true);
  await assert.rejects(send(m,'syncPull',{...ms,after:2}),e=>e.code==='RESET_REQUIRED');
  await assert.rejects(push(m,ms,2,'offline',[{...j,baseRevision:2}]),e=>e.code==='RESET_REQUIRED');
  await assert.rejects(push(m,ms,4,'resurrect',[{...j,baseRevision:4}]),e=>e.code==='REVISION_CONFLICT');
  assert.equal((await push(o,os,0,'initial',[profile,j])).replayed,true);assert.equal((await send(o,'syncAudit',{familyId:os.familyId})).entries.length,4);
  await assert.rejects(compactObsoleteVersions(f.db,{scopeId:os.scopeId,floor:4,expectedHead:3}),e=>e.code==='INVALID_CURSOR');
});
test('F2.3 HTTP/RPC smoke scenario with conflict classifications and grant bounds',async t=>{
  const {conflictSmoke}=await import('../runtime/family/conflict-smoke-scenario.mjs');const {gateway,dispatch,now}=fixture(t);const r=await conflictSmoke(dispatch,e=>gateway.family.recordVerifiedEntitlement({...e,validUntil:now()+10000}));assert.equal(r.ok,true);t.diagnostic(r.checks.join(', '));
});
test('F2.3: an offline day confirmation cannot assume an updated therapy schedule',async t=>{
  const f=fixture(t),{o,m,send,scope,push,os,profile,change}=await setup(f);
  const therapy=change('entry','therapy',0,{type:'therapy',title:'Synthetic',date:'2026-12-14',dosage:'fixture A'});await push(o,os,0,'initial',[profile,therapy]);await send(o,'syncPublish',{...os,expectedHead:1,expectedCount:2});const ms=await scope(m);
  await push(o,os,1,'schedule',[{...therapy,baseRevision:1,data:{...therapy.data,dosage:'fixture B'}}]);
  const dose={...change('dose_day','therapy',0,{done:true}),day:'2026-12-14'};
  await assert.rejects(push(m,ms,1,'old-dose',[dose]),e=>e.code==='DEPENDENCY_CONFLICT');
  const p=await send(m,'syncPreview',{...ms,cursor:1,deviceId:'d',mutationId:'preview',changes:[dose]});assert.equal(p.records[0].status,'parent_changed');
  assert.equal((await send(o,'syncAudit',{familyId:os.familyId})).entries.length,2);
  // Only a fresh explicit decision can submit a different mutation after review.
  await push(m,ms,2,'reviewed',[dose]);assert.equal((await send(o,'syncAudit',{familyId:os.familyId})).entries.length,3);
});

test('F2.5: same account devices remain distinct, inactive after 30 days and unlink revokes only linked sessions',async t=>{
  const f=fixture(t),{o,m,send,os,profile,family}=await setup(f);
  const c=await f.gateway.identity.challenge('google');
  const second=await f.gateway.identity.complete({provider:'google',nonce:c.nonce,idToken:`fixture:${c.nonce}:owner`});
  assert.equal(second.accountId,o.accountId);
  const a='a'.repeat(32),b='b'.repeat(32);
  f.gateway.requireDeviceRegistration=true;
  await assert.rejects(send(o,'syncManifest',family),e=>e.code==='FORBIDDEN');
  await send(o,'registerDevice',{deviceId:a});await send(second,'registerDevice',{deviceId:b});
  assert.equal((await send(o,'listDevices',{})).devices.length,2);
  assert.equal((await send(m,'listDevices',{})).devices.length,0);
  await assert.rejects(send(m,'unlinkDevice',{deviceId:a}),e=>e.code==='FORBIDDEN');
  await assert.rejects(send(o,'syncPush',{...os,cursor:0,deviceId:b,mutationId:'spoof',changes:[profile]}),e=>e.code==='FORBIDDEN');
  await send(o,'syncPush',{...os,cursor:0,deviceId:a,mutationId:'first',changes:[profile]});
  assert.equal((await send(o,'syncAudit',family)).entries[0].deviceId,a);
  // Advance exactly 30 days, then renew sessions via fresh login.
  f.advance(30*86400_000);
  const login=async()=>{const cc=await f.gateway.identity.challenge('google');return f.gateway.identity.complete({provider:'google',nonce:cc.nonce,idToken:`fixture:${cc.nonce}:owner`});};
  const fresh=await login();
  assert.ok((await send(fresh,'listDevices',{})).devices.every(d=>!d.active));
  await f.gateway.family.recordVerifiedEntitlement({entitlementId:'ent',ownerId:o.accountId,validUntil:f.now()+10000,state:'active'});
  const another=await login();
  await send(fresh,'registerDevice',{deviceId:a});await send(another,'registerDevice',{deviceId:b});
  await send(fresh,'unlinkDevice',{deviceId:b});
  await assert.rejects(send(another,'syncManifest',family),e=>e.code==='UNAUTHENTICATED');
  const reauth=await login();await assert.rejects(send(reauth,'registerDevice',{deviceId:b}),e=>e.code==='FORBIDDEN');
  assert.equal((await send(fresh,'listDevices',{})).devices.find(d=>d.deviceId===a).active,true);
  assert.equal((await send(fresh,'listDevices',{})).devices.find(d=>d.deviceId===b).revoked,true);
});
