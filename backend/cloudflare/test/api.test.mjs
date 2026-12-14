import {test} from 'node:test';
import assert from 'node:assert/strict';
import {openD1} from './d1-shim.mjs';
import {storageFixture} from './storage-shim.mjs';
import {TransferCoordinatorEngine} from '../runtime/coordinator.mjs';
import {FamilyGateway,createAuthThrottle} from '../runtime/family/gateway.mjs';
import {handleFamilyApi,dispatchEnvelope} from '../runtime/family/api.mjs';
import {apiSmoke} from '../runtime/family/api-smoke-scenario.mjs';
const fixture=t=>{const db=openD1();t.after(()=>db.close());const {storage}=storageFixture(t);let time=100000;const now=()=>time;const engine=new TransferCoordinatorEngine(storage,{now});const gateway=new FamilyGateway(db,engine,{now,providers:['google'],rateLimit:createAuthThrottle(storage,{now}),verifier:async({provider,nonce,idToken})=>{assert.ok(idToken.startsWith(`fixture:${nonce}:`));return {provider,subject:idToken.split(':').at(-1)};}});return {gateway,storage,engine,now,advance:ms=>time+=ms,dispatch:r=>dispatchEnvelope(gateway,r)};};
test('HTTP API authenticates, isolates, transfers delta/binary, revokes and expires',async t=>{const {gateway,engine,dispatch,now,advance}=fixture(t);const result=await apiSmoke(dispatch,e=>gateway.family.recordVerifiedEntitlement({...e,validUntil:now()+1000}),{advance:()=>advance(1000)});assert.equal(result.ok,true);assert.equal(engine.core.usage('irrelevant').globalBytes,0);t.diagnostic(result.checks.join(', '));});
test('API fails closed for unknown routes, oversized streams, spoofed fields and missing auth',async t=>{let called=0;const dispatch=()=>{called++;return {ok:true};};const request=(path,options={})=>handleFamilyApi(new Request(`http://localhost/v1/${path}`,options),dispatch);assert.equal((await request('families/create')).status,405);assert.equal((await request('families/create',{method:'POST'})).status,401);assert.equal((await request('auth/challenge',{method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify({provider:'google',actor:'spoof'})})).status,400);assert.equal((await request('auth/challenge',{method:'POST',headers:{'Content-Type':'application/json'},body:' '.repeat(20001)})).status,413);assert.equal((await request('transfers/f/x/chunks/0',{method:'PUT',headers:{'Content-Type':'application/octet-stream',Authorization:`Bearer ${'A'.repeat(43)}`},body:new Uint8Array(512001)})).status,413);assert.equal((await request('families/recordVerifiedEntitlement',{method:'POST'})).status,404);assert.equal(called,0);});
test('auth throttle persists across restart and resets next minute',async t=>{const {storage,now,advance}=fixture(t);const a=createAuthThrottle(storage,{now});for(let i=0;i<12;i++)a('source','challenge');const b=createAuthThrottle(storage,{now});assert.throws(()=>b('source','challenge'),e=>e.code==='RATE_LIMITED');b('other','challenge');b('source','complete');advance(60_000);b('source','challenge');});
test('serialized revocation and reconciliation retry prevent old recipient resurrection',async t=>{
  const {gateway,engine,now}=fixture(t);
  const login=async subject=>{const c=await gateway.identity.challenge('google');return gateway.identity.complete({provider:'google',nonce:c.nonce,idToken:`fixture:${c.nonce}:${subject}`});};
  const owner=await login('owner'),member=await login('member');
  const send=(account,action,payload)=>gateway.dispatch({session:account.session,action,payload});
  await gateway.family.recordVerifiedEntitlement({entitlementId:'ent',ownerId:owner.accountId,state:'active',validUntil:now()+5000});
  const {familyId}=await send(owner,'createFamily',{entitlementId:'ent'});
  const family={familyId},pet={...family,animal:'pet'},grant={...pet,target:member.accountId,permission:'read'};
  const {token}=await send(owner,'createInvite',{...family,role:'member'});await send(member,'acceptInvite',{token});
  await send(owner,'shareAnimal',pet);await send(owner,'grant',grant);
  const bytes=new TextEncoder().encode('test');
  // Actual digest, no fixture bypass.
  const {sha256}=await import('../runtime/transfer-core.mjs');const digest=sha256(bytes);
  await send(owner,'begin',{...pet,id:'file',bytes:bytes.length,sha:digest});await send(owner,'putChunk',{...family,id:'file',index:0,data:bytes});await send(owner,'commit',{...family,id:'file'});
  const configure=engine.configureFamily.bind(engine);engine.configureFamily=async()=>{throw new Error('reconciliation unavailable');};
  await assert.rejects(send(owner,'revokeGrant',{...pet,target:member.accountId}),/unavailable/);
  await assert.rejects(send(member,'readChunk',{...family,id:'file',index:0}),/unavailable/);
  await assert.rejects(send(owner,'grant',grant),/unavailable/);
  engine.configureFamily=configure;
  // A racing regrant cannot skip the missed revocation when the coordinator recovers.
  const outcomes=await Promise.allSettled([send(owner,'grant',grant),send(member,'readChunk',{...family,id:'file',index:0})]);
  assert.equal(outcomes[0].status,'fulfilled');assert.equal(outcomes[1].status,'rejected');assert.equal(outcomes[1].reason.code,'FORBIDDEN');assert.equal(engine.core.usage(familyId).globalBytes,0);
});
