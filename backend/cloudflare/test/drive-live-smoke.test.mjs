import {test} from 'node:test';
import assert from 'node:assert/strict';
import {parseCredentials,runDriveSmoke,REDIRECT,safeDiagnostic,openConsentBrowser} from '../tools/drive-live-smoke.mjs';
import {hash} from '../runtime/family/security.mjs';
import {GoogleDriveProvider} from '../runtime/family/drive-provider.mjs';

test('F3.4 validates web OAuth client and exact localhost redirect offline',()=>{
  const web={client_id:'fixture.apps.googleusercontent.com',client_secret:'fixture-secret',redirect_uris:[REDIRECT]};
  assert.deepEqual(parseCredentials({web}),{clientId:web.client_id,clientSecret:web.client_secret});
  assert.throws(()=>parseCredentials({installed:web}),{code:'INVALID_OAUTH_CLIENT_JSON'});
  assert.throws(()=>parseCredentials({web:{...web,redirect_uris:['http://localhost:8796/v1/drive/callback']}}),{code:'INVALID_OAUTH_CLIENT_JSON'});
});
test('F3.4 local real-smoke scenario is correct with simulated provider; revocation performed',async()=>{
  let generated=0,uploaded=0,revoked=0;const remote=new Map();
  const provider={
    exchange:async({code,redirectUri})=>{assert.equal(code,'synthetic-only');assert.equal(redirectUri,REDIRECT);return 'refresh';},
    refresh:async()=> 'access',accountIdentity:async()=> 'opaque-account',createFolder:async()=> 'test-folder',
    generateId:async()=> 'id'+ ++generated,
    upload:async(_t,f,data)=>{uploaded++;remote.set(f.drive_id,Buffer.from(data));},
    download:async(_t,f)=>remote.get(f.drive_id),
    revoke:async()=>{revoked++;},
  };
  const out=await runDriveSmoke({provider,clientId:'fixture',consent:async(start,dispatch)=>{
    assert.equal(new URL(start.authorizationUrl).searchParams.get('redirect_uri'),REDIRECT);
    const r=await dispatch({action:'driveCallback',payload:{state:start.state,code:'synthetic-only'}});
    assert.equal(r.ok,true);
  }});
  assert.equal(out.ok,true,JSON.stringify(out));assert.equal(out.checks.length,7);
  assert.equal(generated,1);assert.equal(uploaded,1);assert.equal(revoked,1);
});
test('Drive missing optional checksum requires actual binary verification before ready',async()=>{
  const data=Buffer.from('fixture'),f={drive_id:'remote',folder_id:'folder',binding:'binding',bytes:data.length,sha:hash(data)};
  const meta={id:'remote',parents:['folder'],trashed:false,size:String(f.bytes),appProperties:{bbBinding:'binding'}};
  let reads=0,corrupt=false;
  const provider=new GoogleDriveProvider({fetcher:async url=>{
    if(url.includes('alt=media')){reads++;return new Response(corrupt?Buffer.alloc(data.length):data);}
    return Response.json(meta);
  }});
  await provider.upload('token',f,data);assert.equal(reads,1);
  corrupt=true;
  await assert.rejects(provider.upload('token',f,data),{code:'DRIVE_INTEGRITY'});
  assert.equal(reads,2);
});

test('F3.4 diagnostic does not disclose messages, tokens or local paths',()=>{
  const e=new Error('sensitive-token-123');e.code='EADDRINUSE';
  e.stack='Error: sensitive-token-123\n at example (/private/secret/path/drive-live-smoke.mjs:123:4)\n at secret (/private/secret/file:5:6)';
  const d=safeDiagnostic(e),encoded=JSON.stringify(d);
  assert.equal(d.code,'EADDRINUSE');assert.deepEqual(d.frames,['drive-live-smoke.mjs:123:4']);
  assert.ok(!encoded.includes('sensitive-token'));assert.ok(!encoded.includes('/private'));
});

test('F3.4 opens only the expected Google consent URL using macOS open without a shell',async()=>{
  const url='https://accounts.google.com/o/oauth2/v2/auth?state=synthetic';
  let calls=0;
  const launch=(file,args,options,callback)=>{
    calls++;assert.equal(file,'/usr/bin/open');assert.deepEqual(args,[url]);assert.equal(options.timeout,5000);callback(null);
  };
  assert.equal(await openConsentBrowser(url,{platform:'darwin',launch}),true);
  assert.equal(await openConsentBrowser('https://accounts.google.com.evil.example/o/oauth2/v2/auth',{platform:'darwin',launch}),false);
  assert.equal(await openConsentBrowser('https://accounts.google.com/other',{platform:'darwin',launch}),false);
  assert.equal(await openConsentBrowser(url,{platform:'linux',launch}),false);
  assert.equal(calls,1);
  assert.equal(await openConsentBrowser(url,{platform:'darwin',launch:(_f,_a,_o,cb)=>cb(new Error('synthetic failure'))}),false);
});
