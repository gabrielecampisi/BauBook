import {test} from 'node:test';
import assert from 'node:assert/strict';
import {openD1} from './d1-shim.mjs';
import {GoogleLogin,pkce} from '../runtime/family/google-login.mjs';
import {secret} from '../runtime/family/security.mjs';
const options={clientId:'example.apps.googleusercontent.com',clientSecret:'synthetic-secret',redirectUri:'https://fixture.invalid/v1/auth/google/callback',vaultKey:'ab'.repeat(32)};
test('Google code handoff is PKCE/nonce-bound, one-use and stores no provider or session tokens',async t=>{
  const db=openD1({sync:true});t.after(()=>db.close());
  let now=100000,exchanges=0,expectedVerifier,expectedNonce;
  const login=new GoogleLogin(db,{...options,now:()=>now,fetcher:async(url,o)=>{
    exchanges++;assert.equal(url,'https://oauth2.googleapis.com/token');assert.equal(o.redirect,'manual');assert.equal(typeof o.body,'string');const form=new URLSearchParams(o.body);assert.equal(form.get('code'),'synthetic-code');assert.equal(form.get('code_verifier'),expectedVerifier);
    return Response.json({id_token:'synthetic-token',access_token:'never-store-this',refresh_token:'never-store-this'});
  },verifier:async({nonce,idToken})=>{assert.equal(nonce,expectedNonce);assert.equal(idToken,'synthetic-token');return {provider:'google',subject:'same-google-person'};}});
  async function begin(){
    expectedVerifier=secret();const started=await login.start(pkce(expectedVerifier)),u=new URL(started.authorizationUrl);
    expectedNonce=u.searchParams.get('nonce');
    assert.equal(u.searchParams.get('scope'),'openid');assert.equal(u.searchParams.get('access_type'),'online');
    assert.equal(u.searchParams.get('code_challenge'),pkce(expectedVerifier));assert.equal(u.searchParams.get('state'),started.state);
    assert.equal((await login.finish(started.state,expectedVerifier)).state,'pending');
    await assert.rejects(login.finish(started.state,secret()),{code:'INVALID_STATE'});
    await login.callback({state:started.state,code:'synthetic-code'});
    await assert.rejects(login.callback({state:started.state,code:'synthetic-code'}),{code:'INVALID_STATE'});
    assert.equal(exchanges,0+ (db.raw.prepare("SELECT COUNT(*) n FROM bb_google_login WHERE phase='consumed'").get().n));
    assert.ok(!JSON.stringify(db.raw.prepare('SELECT * FROM bb_google_login').all()).includes('synthetic-code'));
    const complete=await login.finish(started.state,expectedVerifier);
    assert.equal(complete.state,'connected');assert.equal((await login.identity.sessionInfo(complete.session)).accountId,complete.accountId);
    await assert.rejects(login.finish(started.state,expectedVerifier),{code:'INVALID_STATE'});
    assert.ok(!JSON.stringify(db.raw.prepare('SELECT * FROM bb_google_login').all()).includes('never-store-this'));
    assert.equal(db.raw.prepare("SELECT COUNT(*) n FROM bb_google_login WHERE sealed_code IS NOT NULL").get().n,0);
    return complete;
  }
  const first=await begin(),second=await begin();assert.equal(first.accountId,second.accountId);assert.notEqual(first.session,second.session);assert.equal(exchanges,2);
  await login.identity.logout(first.session);
  await assert.rejects(login.identity.sessionInfo(first.session),{code:'UNAUTHENTICATED'});
  assert.equal((await login.identity.sessionInfo(second.session)).accountId,second.accountId);
  const verifier=secret(),denied=await login.start(pkce(verifier));
  await login.callback({state:denied.state,error:'access_denied'});
  assert.equal((await login.finish(denied.state,verifier)).state,'denied');
  const cancel=await login.start(pkce(verifier));await login.cancel(cancel.state,verifier);
  await assert.rejects(login.callback({state:cancel.state,code:'synthetic-code'}),{code:'INVALID_STATE'});
  const expired=await login.start(pkce(verifier));now=expired.expiresAt;
  await assert.rejects(login.finish(expired.state,verifier),{code:'INVALID_STATE'});
  assert.equal(exchanges,2);
});

test('failed exchange consumes code; no replay and no session created',async t=>{
  const db=openD1({sync:true});t.after(()=>db.close());
  const login=new GoogleLogin(db,{...options,fetcher:async()=>new Response('error',{status:400}),verifier:async()=>{throw new Error('must not verify');}});
  const verifier=secret(),s=await login.start(pkce(verifier));
  await login.callback({state:s.state,code:'synthetic-code'});
  await assert.rejects(login.finish(s.state,verifier),{code:'GOOGLE_TOKEN_HTTP_ERROR'});
  await assert.rejects(login.finish(s.state,verifier),{code:'INVALID_STATE'});
  assert.equal(db.raw.prepare('SELECT COUNT(*) n FROM bb_sessions').get().n,0);
});


test('Google diagnostic exposes only allowlisted OAuth error names, never provider details',async t=>{
  const db=openD1({sync:true});t.after(()=>db.close());
  let error='invalid_grant';
  const login=new GoogleLogin(db,{...options,fetcher:async()=>Response.json({error,error_description:'sensitive provider details'},{status:400}),verifier:async()=>{throw new Error('must not verify');}});
  async function attempt(expected){
    const verifier=secret(),s=await login.start(pkce(verifier));
    await login.callback({state:s.state,code:'synthetic-code'});
    await assert.rejects(login.finish(s.state,verifier),e=>e.code===expected&&!String(e).includes('sensitive'));
    await assert.rejects(login.finish(s.state,verifier),{code:'INVALID_STATE'});
  }
  await attempt('GOOGLE_INVALID_GRANT');
  error='sensitive arbitrary error';
  await attempt('GOOGLE_TOKEN_HTTP_ERROR');
});


test('Google token exchange rejects redirects without following or parsing them',async t=>{
  const db=openD1({sync:true});t.after(()=>db.close());
  let requests=0;
  const login=new GoogleLogin(db,{...options,fetcher:async(url,o)=>{
    requests++;assert.equal(o.redirect,'manual');assert.equal(url,'https://oauth2.googleapis.com/token');
    return new Response(null,{status:302,headers:{Location:'https://fixture.invalid/untrusted'}});
  },verifier:async()=>{throw new Error('must not verify');}});
  const verifier=secret(),s=await login.start(pkce(verifier));
  await login.callback({state:s.state,code:'synthetic-code'});
  await assert.rejects(login.finish(s.state,verifier),{code:'GOOGLE_TOKEN_REDIRECT_DENIED'});
  assert.equal(requests,1);
});
