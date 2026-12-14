/** Shared synthetic exercise of actual HTTP route parsing, auth, policy and transfer. */
import { handleFamilyApi } from './api.mjs';
import { sha256 } from '../transfer-core.mjs';
import { id } from './security.mjs';
export async function apiSmoke(dispatch,seedEntitlement,{source='synthetic-source',advance}={}){
  const seed=id(), checks=[];let stage='init';
  const check=(condition,label)=>{if(!condition)throw new Error(`${stage}: ${label}`);};
  const request=(path,payload,session,method='POST',type='application/json')=>handleFamilyApi(new Request(`http://localhost/v1/${path}`,{method,headers:{'Content-Type':type,...(session?{Authorization:`Bearer ${session}`}:{})},...(method==='GET'?{}:{body:type==='application/json'?JSON.stringify(payload):payload})}),dispatch,{source});
  const call=async(path,payload,session,status=200)=>{const r=await request(path,payload,session);const b=await r.json();check(r.status===status,`${path}: expected ${status}, got ${r.status} ${b.error??''}`);return b.data;};
  const login=async(subject)=>{const c=await call('auth/challenge',{provider:'google'});return call('auth/complete',{provider:'google',nonce:c.nonce,idToken:`fixture:${c.nonce}:${seed}-${subject}`});};
  stage='auth';const owner=await login('owner'),guest=await login('guest'),stranger=await login('stranger');
  await call('families/create',{entitlementId:seed},undefined,401);await call('families/create',{entitlementId:seed},owner.session,403);
  await call('families/create',{entitlementId:seed,actor:owner.accountId},guest.session,400);
  await call('families/entitlement',{entitlementId:seed},owner.session,404);checks.push('authenticated actor','no provisioning route');
  stage='family';await seedEntitlement({entitlementId:seed,ownerId:owner.accountId,state:'active'});
  const {familyId}=await call('families/create',{entitlementId:seed},owner.session);
  const family={familyId}, pet={...family,animal:'pet'};
  const invite=await call('families/invite',{...family,role:'guest'},owner.session);
  await call('families/join',{token:invite.token},guest.session);await call('families/join',{token:invite.token},stranger.session,400);
  await call('families/share-animal',pet,owner.session);await call('families/share-animal',{...family,animal:'private'},owner.session);
  await call('families/view',family,stranger.session,403);check((await call('families/view',family,guest.session)).animals.length===0,'default deny');
  const grant={...pet,target:guest.accountId,permission:'read'};
  await call('families/grant',{...grant,permission:'write'},owner.session,403);await call('families/grant',grant,owner.session);
  check((await call('families/view',family,guest.session)).animals.length===1,'selective sharing');checks.push('isolated membership','guest read only','selective sharing');
  const data=new TextEncoder().encode('synthetic binary'),sha=sha256(data);
  const upload=async(id)=>{const meta={...pet,id,bytes:data.length,sha};await call('transfers/begin',meta,owner.session);const r=await request(`transfers/${familyId}/${id}/chunks/0`,data,owner.session,'PUT','application/octet-stream');check(r.status===200,`upload chunk ${r.status}`);await call('transfers/commit',{...family,id},owner.session);};
  stage='transfer';await call('transfers/begin',{...pet,id:'denied',bytes:data.length,sha},guest.session,403);await upload('first');
  const delta=await call('transfers/changes',{...family,after:0},guest.session);check(delta.changes.length===1,'delta');check((await call('transfers/changes',{...family,after:delta.cursor},guest.session)).changes.length===0,'empty delta');
  const chunk=(session,id='first')=>request(`transfers/${familyId}/${id}/chunks/0`,null,session,'GET','application/octet-stream');
  check((await chunk(stranger.session)).status===403,'foreign read denied');const r=await chunk(guest.session);check(r.status===200&&sha256(new Uint8Array(await r.arrayBuffer()))===sha,'binary round trip');
  check((await call('transfers/ack',{...family,id:'first',sha},guest.session)).state==='delivered','ack');checks.push('delta','binary round trip','final acknowledgement');
  stage='revoke';await upload('second');await call('families/revoke-grant',{...pet,target:guest.accountId},owner.session);check((await chunk(guest.session,'second')).status===403,'revoked read');
  await call('families/grant',grant,owner.session);check((await chunk(guest.session,'second')).status===403,'grant must not resurrect former transfer');
  await upload('third');await call('families/revoke-member',{...family,target:guest.accountId},owner.session);check((await chunk(guest.session,'third')).status===403,'revoked member read');
  await call('auth/logout',{},guest.session);await call('families/view',family,guest.session,401);checks.push('grant revocation','no resurrection','membership revocation','session logout');
  if(advance){advance();await call('families/view',family,owner.session,403);checks.push('entitlement expiry');}
  return {ok:true,checks};
}
