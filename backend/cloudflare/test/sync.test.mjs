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
