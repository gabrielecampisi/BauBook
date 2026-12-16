import {test} from 'node:test';
import assert from 'node:assert/strict';
import {GoogleDriveProvider,FREE_DRIVE_CHUNK} from '../runtime/family/drive-provider.mjs';
import {createDriveBudget} from '../runtime/family/gateway.mjs';
import {storageFixture} from './storage-shim.mjs';
import {hash} from '../runtime/family/security.mjs';
import {handleFamilyApi,dispatchEnvelope} from '../runtime/family/api.mjs';

test('Free profile uploads max 20MB in 10 chunks with integrity, under external subrequest limit',async()=>{
  const data=Buffer.alloc(20_000_000,41),file={drive_id:'remote',folder_id:'folder',binding:'binding',bytes:data.length,sha:hash(data)};
  const meta={id:'remote',parents:['folder'],trashed:false,size:String(data.length),sha256Checksum:file.sha,appProperties:{bbBinding:'binding'}};
  let calls=0,chunks=0,offset=0;
  const p=new GoogleDriveProvider({chunkBytes:FREE_DRIVE_CHUNK,fetcher:async(url,o)=>{
    calls++;
    if(o.method==='POST')return new Response(null,{headers:{Location:'https://www.googleapis.com/upload/drive/v3/files?uploadType=resumable&upload_id=fixture'}});
    if(o.method==='PUT'){
      const end=offset+o.body.length;
      assert.equal(o.headers['Content-Range'],'bytes '+offset+'-'+(end-1)+'/'+data.length);
      assert.equal(hash(o.body),hash(data.subarray(offset,end)));
      offset=end;chunks++;
      if(offset<data.length){assert.equal(o.body.length,FREE_DRIVE_CHUNK);return new Response(null,{status:308,headers:{Range:'bytes=0-'+(offset-1)}});}
      return Response.json(meta);
    }
    return new Response(null,{status:404});
  }});
  await p.upload('token',file,data);
  assert.equal(chunks,10);assert.equal(calls,12);assert.equal(offset,data.length);
  assert.equal(p.uploadRequestBound(data.length),16);
  assert.throws(()=>new GoogleDriveProvider({chunkBytes:300000}),{code:'DRIVE_NOT_CONFIGURED'});
});

test('Daily budget preflight prevents remote allocation and reserves revocation headroom',async t=>{
  const {storage}=storageFixture(t);let now=100000;
  const budget=createDriveBudget(storage,{now:()=>now,maxPerDay:10,reserveForRevocation:2});
  const p=new GoogleDriveProvider({chunkBytes:FREE_DRIVE_CHUNK,budget,fetcher:async()=>{throw new Error('must not fetch');}});
  assert.equal(p.uploadRequestBound(600000),7);
  await p.preflightUpload(600000,{newFile:true});
  budget();budget();
  await assert.rejects(p.preflightUpload(600000,{newFile:true}),{code:'DRIVE_BUDGET'});
  for(let i=0;i<6;i++)budget();
  assert.throws(()=>budget(),{code:'DRIVE_BUDGET'});
  budget('revoke');budget('revoke');
  assert.throws(()=>budget('revoke'),{code:'DRIVE_BUDGET'});
  const restart=createDriveBudget(storage,{now:()=>now,maxPerDay:10,reserveForRevocation:2});
  assert.throws(()=>restart(),{code:'DRIVE_BUDGET'});
  now+=86400000;await restart.checkCapacity(8);restart();
});

test('D1 daily exhaustion returns sanitized HTTP 429 + UTC retry; unrelated errors stay internal',async()=>{
  const response=await handleFamilyApi(new Request('https://fixture.invalid/v1/sync/manifest',{
    method:'POST',headers:{Authorization:'Bearer '+'a'.repeat(43),'Content-Type':'application/json'},body:'{"familyId":"family"}'
  }),r=>dispatchEnvelope({dispatch:async()=>{throw new Error("D1_ERROR: Your account has exceeded D1's free tier daily row read limit. private details");}},r));
  assert.equal(response.status,429);assert.deepEqual(await response.json(),{ok:false,error:'FREE_TIER_LIMIT'});
  assert.ok(Number(response.headers.get('Retry-After'))>0&&Number(response.headers.get('Retry-After'))<=86400);
  const failure=await dispatchEnvelope({dispatch:async()=>{throw new Error('private database error');}},{});
  assert.equal(failure.code,'INTERNAL_ERROR');
});
