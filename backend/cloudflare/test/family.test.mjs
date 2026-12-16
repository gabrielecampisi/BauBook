import { test } from 'node:test';
import assert from 'node:assert/strict';
import { createHash, generateKeyPairSync, sign } from 'node:crypto';
import { Buffer } from 'node:buffer';
import { openD1 } from './d1-shim.mjs';
import { IdentityService, AUTH_LIMITS } from '../runtime/family/identity.mjs';
import { FamilyService, FAMILY_LIMITS } from '../runtime/family/family-service.mjs';
import { createOidcVerifier } from '../runtime/family/oidc-verifier.mjs';
const reject=(promise,code)=>assert.rejects(promise,e=>e.code===code);
const key=generateKeyPairSync('rsa',{modulusLength:2048});
const jwk={...key.publicKey.export({format:'jwk'}),kid:'test-key',alg:'RS256',use:'sig'};
const other=generateKeyPairSync('rsa',{modulusLength:2048});
const enc=v=>Buffer.from(JSON.stringify(v)).toString('base64url');
const jwt=(claims,signer=key.privateKey,header={alg:'RS256',kid:'test-key'})=>{const body=`${enc(header)}.${enc(claims)}`;return `${body}.${sign('RSA-SHA256',Buffer.from(body),signer).toString('base64url')}`;};
function setup(t){
  const db=openD1();t.after(()=>db.close());let time=1_800_000_000_000;
  const now=()=>time;
  const verifier=createOidcVerifier({audiences:{google:['google-test'],apple:['apple-test']},now,fetcher:async (url,options)=>{
    assert.equal(options.redirect,'manual');assert.ok(['https://www.googleapis.com/oauth2/v3/certs','https://appleid.apple.com/auth/keys'].includes(url));return new Response(JSON.stringify({keys:[jwk]}),{headers:{'Cache-Control':'max-age=300'}});
  }});
  const auth=new IdentityService(db,{verifier,now}),families=new FamilyService(db,{now});
  const claims=(provider,nonce,sub)=>({iss:provider==='google'?'https://accounts.google.com':'https://appleid.apple.com',aud:`${provider}-test`,sub,nonce,iat:Math.floor(time/1000),exp:Math.floor(time/1000)+300});
  async function login(provider='google',sub='owner'){const c=await auth.challenge(provider);return auth.complete({provider,nonce:c.nonce,idToken:jwt(claims(provider,c.nonce,sub))});}
  async function family(){const owner=await login();await families.recordVerifiedEntitlement({entitlementId:'purchase-1',ownerId:owner.accountId,validUntil:time+1_000_000_000,state:'active'});const {familyId}=await families.createFamily(owner.accountId,'purchase-1');return {owner,familyId};}
  return {db,auth,families,login,family,claims,advance:v=>time+=v,now};
}
const digest=v=>createHash('sha256').update(v).digest('hex');
test('verified provider subject maps to stable account, never by email; sessions hashed, expiry and logout',async t=>{
  const {db,auth,login,advance}=setup(t);const g=await login(),repeat=await login(),apple=await login('apple');
  assert.equal(g.accountId,repeat.accountId);assert.notEqual(g.accountId,apple.accountId);assert.notEqual(g.session,repeat.session);
  assert.equal(await auth.authenticate(g.session),g.accountId);assert.equal(db.raw.prepare('SELECT token_hash FROM bb_sessions WHERE token_hash=?').get(digest(g.session)).token_hash,digest(g.session));
  assert.equal(db.raw.prepare('SELECT count(*) n FROM bb_sessions WHERE token_hash=?').get(g.session).n,0);
  await auth.logout(g.session);await reject(auth.authenticate(g.session),'UNAUTHENTICATED');advance(AUTH_LIMITS.sessionMs);await reject(auth.authenticate(repeat.session),'UNAUTHENTICATED');await auth.pruneExpired();assert.equal(db.raw.prepare('SELECT count(*) n FROM bb_sessions').get().n,0);
});
test('invalid signatures, issuer, audience, nonce, time and challenge replay fail closed',async t=>{
  const {db,auth,claims,advance,now}=setup(t);const challenge=await auth.challenge('google');const c=claims('google',challenge.nonce,'person');
  const attempt=token=>auth.complete({provider:'google',nonce:challenge.nonce,idToken:token});
  await reject(attempt(jwt(c,other.privateKey)),'INVALID_SIGNATURE');await reject(attempt(jwt({...c,iss:'https://example.com'})),'INVALID_CLAIMS');await reject(attempt(jwt({...c,aud:'untrusted'})),'INVALID_AUDIENCE');
  await reject(attempt(jwt({...c,nonce:'wrong'})),'INVALID_NONCE');await reject(attempt(jwt({...c,exp:Math.floor(now()/1000)-1})),'INVALID_TOKEN_TIME');await reject(attempt(jwt(c,key.privateKey,{alg:'none',kid:'test-key'})),'INVALID_TOKEN');
  assert.equal(db.raw.prepare('SELECT count(*) n FROM bb_accounts').get().n,0);
  const results=await Promise.allSettled([attempt(jwt(c)),attempt(jwt(c))]);assert.equal(results.filter(r=>r.status==='fulfilled').length,1);assert.equal(db.raw.prepare('SELECT count(*) n FROM bb_sessions').get().n,1);
  await reject(attempt(jwt(c)),'INVALID_CHALLENGE');const expired=await auth.challenge('apple');advance(AUTH_LIMITS.challengeMs);await reject(auth.complete({provider:'apple',nonce:expired.nonce,idToken:jwt(claims('apple',expired.nonce,'person'))}),'INVALID_CHALLENGE');
});
test('missing provider configuration cannot issue a session',async t=>{const {db,now}=setup(t);const auth=new IdentityService(db,{now,verifier:createOidcVerifier({now,audiences:{}})});const c=await auth.challenge('google');await reject(auth.complete({provider:'google',nonce:c.nonce,idToken:'bad'}),'AUTH_NOT_CONFIGURED');});
test('family creation requires verified active entitlement and is idempotent; no purchase reuse',async t=>{
  const {families,login,family}=setup(t);const user=await login();await reject(families.createFamily(user.accountId,'missing'),'ENTITLEMENT_REQUIRED');const {owner,familyId}=await family();assert.equal((await families.createFamily(owner.accountId,'purchase-1')).familyId,familyId);const stranger=await login('google','stranger');await reject(families.createFamily(stranger.accountId,'purchase-1'),'ENTITLEMENT_REQUIRED');await reject(families.recordVerifiedEntitlement({entitlementId:'purchase-1',ownerId:stranger.accountId,validUntil:9999999999999,state:'active'}),'ENTITLEMENT_OWNER_MISMATCH');
});
test('six people max, invitation acceptance concurrent, one-use, no seat consumed on failed join',async t=>{
  const {db,families,login,family}=setup(t);const {owner,familyId}=await family();const guests=await Promise.all(Array.from({length:6},(_,i)=>login('google',`person${i}`)));const invites=await Promise.all(guests.map(()=>families.createInvite(owner.accountId,familyId,'member')));
  const results=await Promise.allSettled(guests.map((g,i)=>families.acceptInvite(g.accountId,invites[i].token)));assert.equal(results.filter(x=>x.status==='fulfilled').length,5);assert.equal(results.filter(x=>x.status==='rejected')[0].reason.code,'FAMILY_FULL');assert.equal(db.raw.prepare('SELECT count(*) n FROM bb_members WHERE family_id=?').get(familyId).n,6);
  assert.equal((await families.acceptInvite(guests[0].accountId,invites[0].token)).familyId,familyId);await reject(families.acceptInvite(guests[1].accountId,invites[0].token),'INVALID_INVITE');
  await families.revokeMember(owner.accountId,familyId,guests[0].accountId);await reject(families.acceptInvite(guests[0].accountId,invites[0].token),'INVALID_INVITE');await families.acceptInvite(guests[5].accountId,invites[5].token);
  assert.equal(db.raw.prepare('SELECT count(*) n FROM bb_members WHERE family_id=?').get(familyId).n,6);
});
test('expiring/revoked invitations and permissions isolate families; guest read only',async t=>{
  const {families,login,family,advance}=setup(t);const {owner,familyId}=await family();const guest=await login('apple','guest'),member=await login('google','member'),outsider=await login('google','outside');
  const g=await families.createInvite(owner.accountId,familyId,'guest'),m=await families.createInvite(owner.accountId,familyId,'member');await families.acceptInvite(guest.accountId,g.token);await families.acceptInvite(member.accountId,m.token);
  await reject(families.createInvite(member.accountId,familyId,'member'),'FORBIDDEN');await reject(families.revokeMember(owner.accountId,familyId,owner.accountId),'OWNER_PROTECTED');await reject(families.familyView(outsider.accountId,familyId),'FORBIDDEN');
  await families.shareAnimal(owner.accountId,familyId,'harry');await families.shareAnimal(owner.accountId,familyId,'remi');const before=(await families.familyView(owner.accountId,familyId)).revision;
  assert.equal(await families.permission(member.accountId,familyId,'harry'),null);await families.grant(owner.accountId,familyId,'harry',member.accountId,'write');await families.grant(owner.accountId,familyId,'remi',guest.accountId,'read');await reject(families.grant(owner.accountId,familyId,'remi',guest.accountId,'write'),'FORBIDDEN_OR_NOT_FOUND');await reject(families.grant(member.accountId,familyId,'remi',member.accountId,'write'),'FORBIDDEN_OR_NOT_FOUND');
  const v=await families.familyView(member.accountId,familyId);assert.deepEqual(v.animals.map(x=>({...x})),[{animal_id:'harry',permission:'write'}]);assert.equal(v.members.length,0);assert.ok(v.revision>before);
  const projection=await families.transferPolicy(familyId);assert.deepEqual(projection.members.find(m=>m.id===guest.accountId).animals,[{id:'remi',role:'read'}]);await families.revokeMember(owner.accountId,familyId,member.accountId);assert.equal(await families.permission(member.accountId,familyId,'harry'),null);await reject(families.familyView(member.accountId,familyId),'FORBIDDEN');await families.unshareAnimal(owner.accountId,familyId,'remi');assert.equal(await families.permission(guest.accountId,familyId,'remi'),null);
  const revoked=await families.createInvite(owner.accountId,familyId,'guest');await families.revokeInvite(owner.accountId,familyId,revoked.token);await reject(families.acceptInvite(outsider.accountId,revoked.token),'INVALID_INVITE');const expired=await families.createInvite(owner.accountId,familyId,'guest');advance(FAMILY_LIMITS.inviteMs);await reject(families.acceptInvite(outsider.accountId,expired.token),'INVALID_INVITE');
});
test('entitlement revocation immediately blocks family operations and policy snapshot inactive',async t=>{
  const {families,family,now}=setup(t);const {owner,familyId}=await family();await families.shareAnimal(owner.accountId,familyId,'p');await families.recordVerifiedEntitlement({entitlementId:'purchase-1',ownerId:owner.accountId,validUntil:now()+1000,state:'revoked'});assert.equal(await families.permission(owner.accountId,familyId,'p'),null);await reject(families.familyView(owner.accountId,familyId),'FORBIDDEN');assert.equal((await families.transferPolicy(familyId)).active,false);
});

test('same animal identifier across unrelated families has independent grants',async t=>{
  const {families,login,family,now}=setup(t);const {owner,familyId}=await family();const second=await login('google','second-owner'),guest=await login('google','guest-two');
  await families.recordVerifiedEntitlement({entitlementId:'purchase-2',ownerId:second.accountId,validUntil:now()+1000000,state:'active'});const other=(await families.createFamily(second.accountId,'purchase-2')).familyId;
  await families.shareAnimal(owner.accountId,familyId,'same-id');await families.shareAnimal(second.accountId,other,'same-id');const invitation=await families.createInvite(second.accountId,other,'member');await families.acceptInvite(guest.accountId,invitation.token);await families.grant(second.accountId,other,'same-id',guest.accountId,'write');
  assert.equal(await families.permission(guest.accountId,other,'same-id'),'write');assert.equal(await families.permission(guest.accountId,familyId,'same-id'),null);await reject(families.familyView(guest.accountId,familyId),'FORBIDDEN');await reject(families.grant(second.accountId,familyId,'same-id',guest.accountId,'write'),'FORBIDDEN_OR_NOT_FOUND');
});
test('simultaneous single-token redemption has only one winner; no raw invite persisted',async t=>{
  const {db,families,login,family}=setup(t);const {owner,familyId}=await family();const a=await login('google','racer-a'),b=await login('apple','racer-b');const invitation=await families.createInvite(owner.accountId,familyId,'member');
  assert.equal(db.raw.prepare('SELECT count(*) n FROM bb_invites WHERE token_hash=?').get(invitation.token).n,0);assert.equal(db.raw.prepare('SELECT count(*) n FROM bb_invites WHERE token_hash=?').get(digest(invitation.token)).n,1);
  const results=await Promise.allSettled([families.acceptInvite(a.accountId,invitation.token),families.acceptInvite(b.accountId,invitation.token)]);assert.equal(results.filter(r=>r.status==='fulfilled').length,1);assert.equal(results.filter(r=>r.status==='rejected')[0].reason.code,'INVALID_INVITE');assert.equal(db.raw.prepare('SELECT count(*) n FROM bb_members WHERE family_id=?').get(familyId).n,2);
});
