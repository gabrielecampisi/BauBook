import {test} from 'node:test';
import assert from 'node:assert/strict';
import {openD1} from './d1-shim.mjs';
import {storageFixture} from './storage-shim.mjs';
import {TransferCoordinatorEngine} from '../runtime/coordinator.mjs';
import {FamilyGateway} from '../runtime/family/gateway.mjs';
import {dispatchEnvelope} from '../runtime/family/api.mjs';
import {deviceTransferSmoke} from '../runtime/family/device-transfer-smoke-scenario.mjs';
import {TransferStore,sha256} from '../prototype/transfer-store.mjs';

test('F3.1 authenticated per-device transfers, same account, unlink, grant and expiry',async t=>{
  const db=openD1({sync:true});t.after(()=>db.close());
  const {storage}=storageFixture(t);let now=100000;
  const engine=new TransferCoordinatorEngine(storage,{now:()=>now});
  const gateway=new FamilyGateway(db,engine,{now:()=>now,providers:['google'],requireDeviceRegistration:true,deviceTransfers:true,
    verifier:async({provider,nonce,idToken})=>({provider,subject:idToken.split(':').at(-1)})});
  const result=await deviceTransferSmoke(r=>dispatchEnvelope(gateway,r),e=>gateway.family.recordVerifiedEntitlement({...e,validUntil:now+8*86400_000}),{advance:ms=>{now+=ms;}});
  assert.equal(result.ok,true);t.diagnostic(result.checks.join(', '));
});
const id=x=>x.repeat(32);
const member=(account,devices,role='write')=>({id:account,animals:[{id:'pet',role}],devices});
const d=(letter,active=true)=>({id:id(letter),active});
test('F3.1 inactivity only affects NEW snapshots; quota warning and no recipient reserve',t=>{
  const s=new TransferStore(undefined,{limits:{familyBytes:10,globalBytes:20,fileBytes:10,chunkBytes:10}});t.after(()=>s.close());
  const cfg=(devices)=>s.configureFamily('f',{active:true,deviceMode:true,members:[member('owner',devices)]});
  const file=Buffer.from('12345678'),sha=sha256(file),family='f';
  const begin=id0=>s.begin({family,id:id0,animal:'pet',sender:'owner',device:id('a'),bytes:file.length,sha});
  cfg([d('a'),d('b',false)]);
  assert.throws(()=>begin('none'),e=>e.code==='NO_RECIPIENTS');
  assert.equal(s.usage(family).familyBytes,0);
  cfg([d('a'),d('b')]);
  assert.equal(begin('one').recipients,1);
  assert.throws(()=>begin('quota-exceeded'),e=>e.code==='FAMILY_QUOTA');
  assert.deepEqual(s.quota({family,user:'owner',device:id('a')}),{usedBytes:8,limitBytes:10,availableBytes:2,nearLimit:true});
  s.putChunk({family,id:'one',user:'owner',device:id('a'),index:0,data:file});
  s.commit({family,id:'one',user:'owner',device:id('a')});
  cfg([d('a'),d('b',false),d('c')]);
  assert.equal(s.status({family,id:'one',user:'owner',device:id('a')}).recipients,1);
  assert.throws(()=>s.readChunk({family,id:'one',user:'owner',device:id('c'),index:0}),e=>e.code==='FORBIDDEN');
  assert.equal(s.acknowledge({family,id:'one',user:'owner',device:id('b'),sha}).state,'delivered');
  assert.equal(s.usage(family).familyBytes,0);
  assert.equal(begin('two').recipients,1);
  assert.throws(()=>s.configureFamily('f',{active:true,members:[member('owner',[])]}),e=>e.code==='TRANSFER_MODE_CONFLICT');
});
