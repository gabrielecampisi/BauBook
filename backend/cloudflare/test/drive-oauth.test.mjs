import {test} from 'node:test';
import assert from 'node:assert/strict';
import {openD1} from './d1-shim.mjs';
import {storageFixture} from './storage-shim.mjs';
import {TransferCoordinatorEngine} from '../runtime/coordinator.mjs';
import {FamilyGateway,createDriveBudget} from '../runtime/family/gateway.mjs';
import {handleFamilyApi,dispatchEnvelope} from '../runtime/family/api.mjs';
import {DriveVault} from '../runtime/family/drive-vault.mjs';
import {hash,FamilyError} from '../runtime/family/security.mjs';

test('F33 OAuth callback, exact live device/session, replay denial, Drive binary gateway and temporary fallback',async t=>{
  const db=openD1({sync:true});t.after(()=>db.close());
  const {storage}=storageFixture(t);let clock=100000;
  const now=()=>clock,remote=new Map();let calls=0,consent=true,budgetAvailable=true,googleAccount='fixture-account';
  const provider={
    exchange:async({code,verifier,redirectUri})=>{assert.equal(code,'synthetic-code');assert.match(verifier,/^[A-Za-z0-9_-]{43}$/);assert.equal(redirectUri,'https://fixture.invalid/v1/drive/callback');return 'fixture-refresh';},
    refresh:async()=>{if(!consent)throw new FamilyError('DRIVE_CONSENT_REQUIRED');return 'fixture-token';},
    accountIdentity:async()=>googleAccount,verifyFolder:async()=>{},
    createFolder:async()=> 'folder',
    preflightUpload:async()=>{if(!budgetAvailable)throw new FamilyError('DRIVE_BUDGET');},
    generateId:async()=> 'file'+ ++calls,
    upload:async(_t,f,data)=>remote.set(f.drive_id,Buffer.from(data)),
    download:async(_t,f)=>remote.get(f.drive_id),
    revoke:async()=>{},
  };
  const g=new FamilyGateway(db,new TransferCoordinatorEngine(storage,{now}),{now,providers:['google'],requireDeviceRegistration:true,deviceTransfers:true,boundAttachments:true,
    driveOptions:{provider,vault:new DriveVault('ab'.repeat(32)),clientId:'fixture',redirectUri:'https://fixture.invalid/v1/drive/callback'},
    verifier:async({provider,idToken})=>({provider,subject:idToken.split(':').at(-1)})});
  const login=async subject=>{const c=await g.identity.challenge('google');return g.identity.complete({provider:'google',nonce:c.nonce,idToken:'fixture:'+c.nonce+':'+subject});};
  const o=await login('owner'),s=await login('owner'),m=await login('member'),od='a'.repeat(32);
  const call=(account,action,payload)=>g.dispatch({session:account.session,action,payload});
  await g.family.recordVerifiedEntitlement({entitlementId:'ent',ownerId:o.accountId,state:'active',validUntil:now()+9999999});
  const {familyId}=await call(o,'createFamily',{entitlementId:'ent'}),family={familyId},animal='pet',pet={...family,animal};
  await call(o,'shareAnimal',pet);await call(o,'registerDevice',{deviceId:od});await call(s,'registerDevice',{deviceId:'b'.repeat(32)});
  const {token}=await call(o,'createInvite',{...family,role:'member'});await call(m,'acceptInvite',{token});await call(m,'registerDevice',{deviceId:'c'.repeat(32)});
  const http=(path,{account=o,body,method='POST',enableDrive=true,headers={}}={})=>handleFamilyApi(new Request('https://fixture.invalid'+path,{method,headers:{...(account?{Authorization:'Bearer '+account.session}:{}),...(body===undefined?{}:{'Content-Type':'application/json'}),...headers},body:body===undefined?undefined:body instanceof Uint8Array?body:JSON.stringify(body)}),r=>dispatchEnvelope(g,r),{enableDrive,source:'fixture'});
  const api=async(path,body,account=o)=>{const r=await http(path,{body,account});return {status:r.status,...await r.json()};};
  assert.equal((await http('/v1/drive/status',{body:family,enableDrive:false})).status,404);
  assert.equal((await api('/v1/drive/start',family,m)).status,403);
  const begin=await api('/v1/drive/start',family);assert.equal(begin.ok,true);
  const {state,authorizationUrl}=begin.data,u=new URL(authorizationUrl);
  assert.equal(u.origin,'https://accounts.google.com');assert.equal(u.searchParams.get('state'),state);assert.equal(u.searchParams.get('code_challenge_method'),'S256');assert.equal(u.searchParams.get('scope'),'https://www.googleapis.com/auth/drive.file');
  assert.equal((await api('/v1/drive/finish',{...family,state})).data.state,'pending');
  assert.equal((await api('/v1/drive/finish',{...family,state},s)).error,'DRIVE_INVALID_STATE');
  assert.equal((await http('/v1/drive/callback?state='+state+'&code=synthetic-code',{account:null,method:'GET'})).status,303);
  assert.ok(!JSON.stringify(db.raw.prepare('SELECT * FROM bb_drive_oauth').get()).includes('synthetic-code'));
  assert.equal((await http('/v1/drive/callback?state='+state+'&code=synthetic-code',{account:null,method:'GET'})).status,400);
  assert.equal((await api('/v1/drive/finish',{...family,state},s)).error,'DRIVE_INVALID_STATE');
  assert.equal((await api('/v1/drive/finish',{...family,state})).data.state,'connected');
  assert.equal((await api('/v1/drive/finish',{...family,state})).error,'DRIVE_INVALID_STATE');
  assert.equal((await api('/v1/drive/status',family,m)).data.mode,'drive');
  const sc=(await call(o,'syncManifest',family)).animals[0],wire={...pet,scopeId:sc.scopeId,accessId:sc.accessId};
  const data=Buffer.from('synthetic binary'),sha=hash(data);
  const change=(kind,recordId,data)=>({kind,recordId,baseRevision:0,data,deleted:false});
  const desc={parentKind:'entry',parentId:'visit',sha,bytes:data.length,mime:'application/pdf',order:0};
  await call(o,'syncPush',{...wire,cursor:0,deviceId:od,mutationId:'first',changes:[change('profile','profile',{name:'Synthetic',type:'dog',birthDate:'2020-01-01'}),change('entry','visit',{type:'visit',date:'2026-01-01',title:'Synthetic'}),change('attachment','doc',desc),change('attachment','doc2',{...desc,order:1})]});
  await call(o,'syncPublish',{...wire,expectedHead:1,expectedCount:4});
  const p={...wire,attachmentId:'doc',attachmentRevision:1,sha,bytes:data.length};
  const upload=(binding,account=o)=>http('/v1/drive/upload',{account,body:data,headers:{'Content-Type':'application/octet-stream','X-BauBook-Binding':Buffer.from(JSON.stringify(binding)).toString('base64url')}});
  assert.equal((await upload(p)).status,200);assert.equal((await upload(p)).status,200);assert.equal(calls,1);
  assert.equal((await http('/v1/drive/download',{body:p,account:m})).status,403);
  await call(o,'grant',{...pet,target:m.accountId,permission:'read'});
  const ms=(await call(m,'syncManifest',family)).animals[0],mp={...p,accessId:ms.accessId};
  const res=await http('/v1/drive/download',{body:mp,account:m});assert.equal(res.status,200);assert.deepEqual(Buffer.from(await res.arrayBuffer()),data);
  await call(o,'revokeGrant',{...pet,target:m.accountId});
  assert.equal((await http('/v1/drive/download',{body:mp,account:m})).status,403);
  consent=false;
  const fallback=await upload({...p,attachmentId:'doc2'});assert.equal((await fallback.json()).error,'DRIVE_FALLBACK_ALLOWED');assert.equal(calls,1);
  consent=true;budgetAvailable=false;
  const budgetFallback=await upload({...p,attachmentId:'doc2'});assert.equal((await budgetFallback.json()).error,'DRIVE_FALLBACK_ALLOWED');assert.equal(calls,1);
  budgetAvailable=true;
  const unlinked=await api('/v1/drive/disconnect',family);assert.equal(unlinked.data.revokedAtGoogle,true);
  assert.equal((await api('/v1/drive/status',family)).data.mode,'temporary');
  assert.equal(remote.size,1);
  consent=true;googleAccount='other-account';
  let retry=(await api('/v1/drive/start',family)).data.state;
  await http('/v1/drive/callback?state='+retry+'&code=synthetic-code',{account:null,method:'GET'});
  assert.equal((await api('/v1/drive/finish',{...family,state:retry})).error,'DRIVE_ACCOUNT_MISMATCH');
  assert.equal((await api('/v1/drive/status',family)).data.mode,'temporary');
  googleAccount='fixture-account';
  retry=(await api('/v1/drive/start',family)).data.state;
  await http('/v1/drive/callback?state='+retry+'&code=synthetic-code',{account:null,method:'GET'});
  assert.equal((await api('/v1/drive/finish',{...family,state:retry})).data.state,'connected');
  assert.deepEqual(Buffer.from(await (await http('/v1/drive/download',{body:p})).arrayBuffer()),data);
  assert.equal(calls,1);

});
test('Drive request budget is durable and resets next UTC day',t=>{
  const {storage}=storageFixture(t);let clock=100000;
  const limit=createDriveBudget(storage,{now:()=>clock,maxPerDay:2});
  limit();limit();
  assert.throws(createDriveBudget(storage,{now:()=>clock,maxPerDay:2}),{code:'DRIVE_BUDGET'});
  clock+=86400000;limit();
});
