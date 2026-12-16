import {test} from 'node:test';
import assert from 'node:assert/strict';
import {openD1} from './d1-shim.mjs';
import {storageFixture} from './storage-shim.mjs';
import {TransferCoordinatorEngine} from '../runtime/coordinator.mjs';
import {FamilyGateway} from '../runtime/family/gateway.mjs';
import {SyncService} from '../runtime/family/sync-service.mjs';
import {DriveVault} from '../runtime/family/drive-vault.mjs';
import {GoogleDriveProvider} from '../runtime/family/drive-provider.mjs';
import {FamilyDriveService} from '../runtime/family/drive-service.mjs';
import {hash,FamilyError} from '../runtime/family/security.mjs';

test('Drive vault authenticates family, owner, generation and ciphertext',()=>{
  const v=new DriveVault('ab'.repeat(32)),cipher=v.seal('synthetic-secret','f','o','g');
  assert.ok(!cipher.includes('synthetic-secret'));
  assert.notEqual(cipher,v.seal('synthetic-secret','f','o','g'));
  assert.equal(v.open(cipher,'f','o','g'),'synthetic-secret');
  for(const args of [['other','o','g'],['f','other','g'],['f','o','other']])
    assert.throws(()=>v.open(cipher,...args),{code:'DRIVE_CREDENTIAL_INVALID'});
  assert.throws(()=>v.open((cipher[0]==='a'?'b':'a')+cipher.slice(1),'f','o','g'),{code:'DRIVE_CREDENTIAL_INVALID'});
});
test('Drive adapter resumable chunks, exact ID, checksum and idempotent retry',async()=>{
  const data=Buffer.alloc(600000,7),file={drive_id:'remote',folder_id:'folder',binding:'binding',bytes:data.length,sha:hash(data)};
  const meta={id:'remote',parents:['folder'],trashed:false,size:String(data.length),sha256Checksum:file.sha,appProperties:{bbBinding:'binding'}};
  const calls=[];let exists=false;
  const provider=new GoogleDriveProvider({fetcher:async(url,o)=>{
    calls.push([url,o]);assert.equal(o.redirect,'manual');
    if(url.includes('alt=media'))return new Response(data);
    if(url.includes('fields=')&&!url.includes('uploadType'))return exists?Response.json(meta):new Response(null,{status:404});
    if(o.method==='POST'){
      assert.equal(JSON.parse(o.body).id,'remote');
      return new Response(null,{headers:{Location:'https://www.googleapis.com/upload/drive/v3/files?uploadType=resumable&upload_id=opaque'}});
    }
    assert.equal(o.method,'PUT');assert.equal(o.headers.Authorization,undefined);
    if(o.headers['Content-Range']==='bytes 0-524287/600000'){assert.equal(o.body.length,524288);return new Response(null,{status:308,headers:{Range:'bytes=0-524287'}});}
    assert.equal(o.headers['Content-Range'],'bytes 524288-599999/600000');exists=true;return Response.json(meta);
  }});
  await provider.upload('token',file,data);assert.equal(calls.length,4);
  await provider.upload('token',file,data);assert.equal(calls.length,5);
  assert.deepEqual(await provider.download('token',file),data);
  await assert.rejects(provider.download('token',{...file,sha:'a'.repeat(64)}),{code:'DRIVE_INTEGRITY'});
});
test('Drive adapter rejects untrusted resumable location and invalid grant',async()=>{
  const data=Buffer.from('x'),file={drive_id:'remote',folder_id:'folder',binding:'binding',bytes:1,sha:hash(data)};
  let calls=0;
  const provider=new GoogleDriveProvider({clientId:'fixture',clientSecret:'fixture',fetcher:async(url)=>{
    calls++;
    if(url.startsWith('https://oauth2.googleapis.com/'))return Response.json({error:'invalid_grant'},{status:400});
    if(url.includes('uploadType'))return new Response(null,{headers:{Location:'https://evil.example/upload/drive/v3/files?uploadType=resumable&upload_id=opaque'}});
    return new Response(null,{status:404});
  }});
  await assert.rejects(provider.upload('token',file,data),{code:'DRIVE_RETRY'});assert.equal(calls,2);
  await assert.rejects(provider.refresh('fixture'),{code:'DRIVE_CONSENT_REQUIRED'});assert.equal(calls,3);
});
test('Private broker: owner-only consent, selective grants, grant epochs, idempotency, revocation and fallback',async t=>{
  const db=openD1({sync:true});t.after(()=>db.close());
  const {storage}=storageFixture(t),now=()=>100000;
  const g=new FamilyGateway(db,new TransferCoordinatorEngine(storage,{now}),{now,providers:['google'],requireDeviceRegistration:true,
    verifier:async({provider,idToken})=>({provider,subject:idToken.split(':').at(-1)})});
  const login=async subject=>{const c=await g.identity.challenge('google');return g.identity.complete({provider:'google',nonce:c.nonce,idToken:'fixture:'+c.nonce+':'+subject});};
  const o=await login('owner'),m=await login('member'),guest=await login('guest'),od='a'.repeat(32);
  const call=(account,action,payload)=>g.dispatch({session:account.session,action,payload});
  await g.family.recordVerifiedEntitlement({entitlementId:'ent',ownerId:o.accountId,state:'active',validUntil:now()+999999});
  const {familyId}=await call(o,'createFamily',{entitlementId:'ent'}),family={familyId},animal='pet',pet={...family,animal};
  for(const [a,role] of [[m,'member'],[guest,'guest']]){const {token}=await call(o,'createInvite',{...family,role});await call(a,'acceptInvite',{token});}
  await call(o,'shareAnimal',pet);await call(o,'registerDevice',{deviceId:od});await call(m,'registerDevice',{deviceId:'b'.repeat(32)});await call(guest,'registerDevice',{deviceId:'c'.repeat(32)});
  const scope=(await call(o,'syncManifest',family)).animals[0],wire={...pet,scopeId:scope.scopeId,accessId:scope.accessId};
  const C=(kind,recordId,baseRevision,data,deleted=false)=>({kind,recordId,baseRevision,data,deleted});
  const data=Buffer.from('synthetic drive data'),sha=hash(data);
  const desc={parentKind:'entry',parentId:'visit',sha,bytes:data.length,mime:'application/pdf',order:0};
  await call(o,'syncPush',{...wire,cursor:0,deviceId:od,mutationId:'first',changes:[C('profile','profile',0,{name:'Synthetic',type:'dog',birthDate:'2020-01-01'}),C('entry','visit',0,{type:'visit',date:'2026-01-01',title:'Synthetic'}),C('attachment','doc',0,desc)]});
  await call(o,'syncPublish',{...wire,expectedHead:1,expectedCount:3});
  const remote=new Map();let generated=0,uploads=0,attempt=0,onRead=null;
  const provider={
    refresh:async value=>{assert.equal(value,'synthetic-refresh');return 'opaque';},
    createFolder:async()=> 'folder',
    generateId:async()=> 'file'+ ++generated,
    upload:async(_token,f,b)=>{if(!remote.has(f.drive_id)){remote.set(f.drive_id,Buffer.from(b));uploads++;}if(++attempt===1)throw new FamilyError('DRIVE_RETRY');},
    download:async(_token,f)=>{if(onRead)await onRead();return remote.get(f.drive_id);}
  };
  const drive=new FamilyDriveService(db,new SyncService(db,{now}),{now,provider,vault:new DriveVault('ab'.repeat(32))});
  const p={...wire,attachmentId:'doc',attachmentRevision:1,sha,bytes:data.length};
  assert.deepEqual(await drive.status(o.accountId,familyId),{mode:'temporary'});
  await assert.rejects(drive.connectVerified(m.accountId,familyId,'synthetic-refresh'),{code:'FORBIDDEN'});
  await assert.rejects(drive.upload(o.accountId,p,data),{code:'DRIVE_UNAVAILABLE'});
  assert.deepEqual(await drive.connectVerified(o.accountId,familyId,'synthetic-refresh'),{mode:'drive'});
  assert.ok(!JSON.stringify(db.raw.prepare('SELECT * FROM bb_drive_connections').get()).includes('synthetic-refresh'));
  await assert.rejects(drive.upload(o.accountId,p,data),{code:'DRIVE_RETRY'});
  assert.deepEqual(await drive.upload(o.accountId,p,data),{state:'ready',storage:'drive'});
  await drive.upload(o.accountId,p,data);assert.equal(generated,1);assert.equal(uploads,1);
  await assert.rejects(drive.download(m.accountId,p),{code:'FORBIDDEN'});
  await call(o,'grant',{...pet,target:m.accountId,permission:'write'});
  await call(o,'grant',{...pet,target:guest.accountId,permission:'read'});
  const ms=(await call(m,'syncManifest',family)).animals[0],gs=(await call(guest,'syncManifest',family)).animals[0];
  const mp={...p,accessId:ms.accessId,drive_id:'attacker-chosen'},gp={...p,accessId:gs.accessId};
  assert.deepEqual(await drive.download(m.accountId,mp),data);
  assert.deepEqual(await drive.download(guest.accountId,gp),data);
  await assert.rejects(drive.upload(guest.accountId,gp,data),{code:'FORBIDDEN'});
  onRead=()=>call(o,'revokeGrant',{...pet,target:m.accountId});
  await assert.rejects(drive.download(m.accountId,mp),{code:'FORBIDDEN'});onRead=null;
  await call(o,'grant',{...pet,target:m.accountId,permission:'write'});
  await assert.rejects(drive.download(m.accountId,mp),{code:'RESET_REQUIRED'});
  const newScope=(await call(m,'syncManifest',family)).animals[0];
  assert.deepEqual(await drive.download(m.accountId,{...mp,accessId:newScope.accessId}),data);
  await call(o,'syncPush',{...wire,cursor:1,deviceId:od,mutationId:'delete',changes:[C('entry','visit',1,null,true)]});
  await assert.rejects(drive.download(o.accountId,p),{code:'BINDING_CONFLICT'});
  await assert.rejects(drive.disconnect(m.accountId,familyId),{code:'FORBIDDEN'});
  assert.deepEqual(await drive.disconnect(o.accountId,familyId),{mode:'temporary'});
  assert.equal(db.raw.prepare('SELECT credential FROM bb_drive_connections').get().credential,null);
  assert.deepEqual(await drive.status(guest.accountId,familyId),{mode:'temporary'});
  assert.equal(remote.size,1); // No destructive cleanup or ownership changes.
});
