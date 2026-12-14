import { test } from 'node:test';
import assert from 'node:assert/strict';
import { TransferCoordinatorEngine } from '../runtime/coordinator.mjs';
import { sha256 } from '../runtime/transfer-core.mjs';

/** Model Cloudflare's synchronous SQL cursor, ArrayBuffer BLOBs, transactions and alarm clock.
 * Does not emulate workerd scheduling, metering, internal replication or backup retention. */
import { storageFixture } from './storage-shim.mjs';
const policy={active:true,members:[{id:'owner',animals:[{id:'pet',role:'write'}]},{id:'a',animals:[{id:'pet',role:'read'}]},{id:'b',animals:[{id:'pet',role:'read'}]}]};
const member=(user,family='f')=>({user,family});
const owner=member('owner'), a=member('a'), b=member('b');
const data=new TextEncoder().encode('abcdefghij'), sha=sha256(data);
const limits={familyBytes:15,globalBytes:20,fileBytes:12,chunkBytes:4,retentionMs:100,uploadMs:20};
const begin=(e,id='x',actor=owner)=>e.invoke(actor,'begin',{id,animal:'pet',bytes:data.length,sha});
async function upload(e,id='x',actor=owner){await begin(e,id,actor);for(let i=0;i<3;i++) await e.invoke(actor,'putChunk',{id,index:i,data:data.slice(i*4,i*4+4)});return e.invoke(actor,'commit',{id});}
const ack=(e,actor,id='x')=>e.invoke(actor,'acknowledge',{id,sha});
function engineFixture(t){let now=1000;const {storage,metrics}=storageFixture(t);const e=new TransferCoordinatorEngine(storage,{now:()=>now,limits});return {e,storage,metrics,advance:v=>now+=v,restart:()=>new TransferCoordinatorEngine(storage,{now:()=>now,limits})};}

test('Durable SQL adapter binary roundtrip, delta, ACKs, alarm cleanup',async t=>{
  const {e,storage}=engineFixture(t);await e.configureFamily('f',policy);
  assert.equal(await storage.getAlarm(),null); await begin(e); assert.equal(await storage.getAlarm(),1020);
  for(let i=0;i<3;i++)await e.invoke(owner,'putChunk',{id:'x',index:i,data:data.slice(i*4,i*4+4)});
  assert.equal((await e.invoke(owner,'commit',{id:'x'})).state,'ready');assert.equal(await storage.getAlarm(),1100);
  assert.deepEqual(await e.invoke(a,'readChunk',{id:'x',index:1}),data.slice(4,8));
  const result=await e.invoke(a,'changes',{after:0});assert.equal(result.changes.length,1);
  assert.equal((await e.invoke(a,'changes',{after:result.cursor})).changes.length,0);
  await ack(e,a);assert.equal(await storage.getAlarm(),1100);assert.equal((await ack(e,b)).state,'delivered');
  assert.equal(await storage.getAlarm(),null);assert.equal(e.core.usage('f').globalBytes,0);
});
test('earliest alarm, expiry without client reconnect, abandoned upload and repeated wake',async t=>{
  const {e,storage,advance,restart}=engineFixture(t);await e.configureFamily('f',policy);await e.configureFamily('g',policy);
  await upload(e);advance(5);await begin(e,'second',member('owner','g'));assert.equal(await storage.getAlarm(),1025);
  // Simulate eviction/restart with persisted state and alarm.
  const reopened=restart();advance(20);assert.equal(await storage.fire(reopened),1);assert.equal(await storage.getAlarm(),1100);
  assert.equal(reopened.core.usage('g').familyBytes,0);advance(75);assert.equal(await storage.fire(reopened),1);assert.equal(await storage.getAlarm(),null);
  assert.equal(await storage.fire(reopened),0);assert.equal(await storage.getAlarm(),null);assert.equal(reopened.core.usage('f').globalBytes,0);
});
test('concurrent quota reservation, no impersonation through payload and isolated families',async t=>{
  const {e,storage}=engineFixture(t);for(const family of ['f','g','h'])await e.configureFamily(family,policy);
  const results=await Promise.allSettled([begin(e,'x'),begin(e,'y'),begin(e,'x',member('owner','g')),begin(e,'x',member('owner','h'))]);
  assert.equal(results.filter(r=>r.status==='fulfilled').length,2);assert.deepEqual(results.filter(r=>r.status==='rejected').map(r=>r.reason.code).sort(),['FAMILY_QUOTA','GLOBAL_QUOTA']);
  await assert.rejects(e.invoke(a,'begin',{family:'g',sender:'owner',id:'spoof',animal:'pet',bytes:1,sha}),x=>x.code==='FORBIDDEN');
  await assert.rejects(e.invoke(member('stranger'),'status',{user:'owner',family:'f',id:'x'}),x=>x.code==='FORBIDDEN');
  assert.equal(e.core.usage('f').globalBytes,20);assert.equal(await storage.getAlarm(),1020);
});
test('alarm failure before mutation fails closed; restart and retry after lost response',async t=>{
  const {e,storage,restart}=engineFixture(t);await e.configureFamily('f',policy);const original=storage.setAlarm;
  storage.setAlarm=async()=>{throw new Error('alarm unavailable');};await assert.rejects(begin(e),/alarm unavailable/);assert.equal(e.core.usage('f').globalBytes,0);
  storage.setAlarm=original;await begin(e);const restarted=restart();assert.equal((await begin(restarted)).state,'uploading');assert.equal(restarted.core.usage('f').globalBytes,10);
});
test('delta poll without mutations does not rewrite an unchanged alarm',async t=>{
  const {e,metrics}=engineFixture(t);await e.configureFamily('f',policy);await upload(e);const initial=await e.invoke(a,'changes',{after:0});
  const writes=metrics.alarmWrites,statements=metrics.statements;
  for(let i=0;i<10;i++)assert.equal((await e.invoke(a,'changes',{after:initial.cursor})).changes.length,0);
  assert.equal(metrics.alarmWrites,writes);assert.ok(metrics.statements-statements<=50);
});

test('maximum 20 MB transfer to all five invited recipients; local operation count',async t=>{
  const {storage,metrics}=storageFixture(t);
  const e=new TransferCoordinatorEngine(storage,{now:()=>1000});
  const members=[{id:'owner',animals:[{id:'pet',role:'write'}]},...Array.from({length:5},(_,i)=>({id:`u${i}`,animals:[{id:'pet',role:'read'}]}))];
  await e.configureFamily('f',{active:true,members});
  const size=20_000_000, bytes=new Uint8Array(size).fill(37), hash=sha256(bytes);
  const start=metrics.statements;
  let calls=0;
  const invoke=async(...args)=>{calls++;return e.invoke(...args);};
  const transfer=await invoke(owner,'begin',{id:'maximum',animal:'pet',bytes:size,sha:hash});
  const chunks=Math.ceil(size/transfer.chunkBytes);
  for(let i=0;i<chunks;i++)await invoke(owner,'putChunk',{id:'maximum',index:i,data:bytes.subarray(i*transfer.chunkBytes,(i+1)*transfer.chunkBytes)});
  await invoke(owner,'commit',{id:'maximum'});
  for(let u=0;u<5;u++){
    const actor=member(`u${u}`), received=new Uint8Array(size);
    for(let i=0;i<chunks;i++)received.set(await invoke(actor,'readChunk',{id:'maximum',index:i}),i*transfer.chunkBytes);
    assert.equal(sha256(received),hash);
    await invoke(actor,'acknowledge',{id:'maximum',sha:hash});
  }
  assert.equal(e.core.usage('f').globalBytes,0);assert.equal(e.core.get('SELECT COUNT(*) n FROM chunks').n,0);
  assert.equal(chunks,40);assert.equal(calls,247);
  t.diagnostic(`20 MB, 5 receivers, ${chunks} chunks, ${calls} internal calls, ${metrics.statements-start} SQL statements after setup; NOT Cloudflare metered rows or CPU.`);
});
