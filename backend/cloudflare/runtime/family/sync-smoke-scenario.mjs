/** Fixed synthetic exercise, used by Node tests and separate local Wrangler. */
import { handleFamilyApi } from './api.mjs';
import { id } from './security.mjs';
export async function syncSmoke(dispatch,seedEntitlement,{source='synthetic-sync'}={}){
  const seed=id(),checks=[];
  const check=(ok,label)=>{if(!ok)throw new Error(label);};
  const call=async(path,p,s,status=200)=>{const r=await handleFamilyApi(new Request(`http://localhost/v1/${path}`,{method:'POST',headers:{'Content-Type':'application/json',...(s?{Authorization:`Bearer ${s}`}:{})},body:JSON.stringify(p)}),dispatch,{source});const b=await r.json();check(r.status===status,`${path}: expected ${status}, got ${r.status} ${b.error??''}`);return status===200?b.data:b.error;};
  const login=async name=>{const c=await call('auth/challenge',{provider:'google'});return call('auth/complete',{provider:'google',nonce:c.nonce,idToken:`fixture:${c.nonce}:${seed}-${name}`});};
  const owner=await login('owner'),writer=await login('writer'),guest=await login('guest'),other=await login('other');
  const o=owner.session,w=writer.session,g=guest.session,x=other.session;
  await seedEntitlement({entitlementId:seed,ownerId:owner.accountId,state:'active'});
  const {familyId}=await call('families/create',{entitlementId:seed},o),family={familyId},pet={...family,animal:'pet'};
  await call('sync/manifest',family,x,403);
  for(const [account,role] of [[writer,'member'],[guest,'guest']]){const {token}=await call('families/invite',{...family,role},o);await call('families/join',{token},account.session);}
  await call('families/share-animal',pet,o);await call('families/share-animal',{...family,animal:'private'},o);
  await call('families/grant',{...pet,target:writer.accountId,permission:'write'},o);await call('families/grant',{...pet,target:guest.accountId,permission:'read'},o);
  const manifest=async s=>call('sync/manifest',family,s),sc=async s=>{const r=(await manifest(s)).animals.find(a=>a.animal==='pet');return {...family,scopeId:r.scopeId,accessId:r.accessId};};
  const a=await sc(o);check((await manifest(g)).animals.length===0,'unpublished hidden');await call('sync/snapshot',{...a,accessId:0},g,403);
  const change=(kind,recordId,baseRevision,data,deleted=false)=>({kind,recordId,baseRevision,data,deleted});
  const profile=change('profile','profile',0,{name:'Synthetic pet',type:'dog',birthDate:'2020-01-01'});
  const entry=change('entry','old:legacy-id',0,{type:'vaccine',date:'2025-01-01',title:'Synthetic vaccine',nextDate:'2026-01-01'});
  const push=(scope,cursor,mutationId,changes,session=o,status=200)=>call('sync/push',{...scope,cursor,mutationId,deviceId:'device',changes},session,status);
  const first=await push(a,0,'initial',[profile,entry]);check(first.revision===1,'initial commit');
  check((await push(a,0,'initial',[profile,entry])).replayed,'retry');
  await push(a,0,'initial',[{...profile,data:{...profile.data,name:'changed'}}],o,409);
  check((await manifest(g)).animals.length===0,'draft hidden after write');
  await call('sync/publish',{...a,expectedHead:1,expectedCount:1},o,409);
  await call('sync/publish',{...a,expectedHead:1,expectedCount:2},o);
  const b=await sc(w),c=await sc(g);check((await manifest(g)).animals.length===1,'selective after publish');checks.push('draft publication','selective access','one commit retry');
  const snap=await call('sync/snapshot',b,w);check(snap.watermark===1&&snap.records.length===2,'snapshot');
  await call('sync/pull',{...b,after:0},w,409);await call('sync/push',{...c,cursor:1,mutationId:'guest',deviceId:'d',changes:[change('journal','j',0,{kind:'note',date:'2026-01-01',text:'test'})]},g,403);
  const next=change('entry','new-id',0,{type:'vaccine',date:'2026-01-01',title:'Synthetic vaccine',nextDate:'2027-01-01'}),old=change('entry',entry.recordId,1,{...entry.data,nextDate:null,nextDateExplicit:true,renewedById:'new-id'});
  const renewed=await push(b,1,'renew',[old,next],w);check(renewed.revision===2,'renew');
  const delta=await call('sync/pull',{...c,after:1},g);check(delta.groups.length===1&&delta.groups[0].records.length===2&&delta.cursor===2,'atomic delta');
  check((await call('sync/pull',{...c,after:2},g)).groups.length===0,'empty delta');
  await push(a,1,'conflict',[old,change('journal','not-created',0,{kind:'note',date:'2026-01-01',text:'never'})],o,409);
  check((await call('sync/snapshot',a,o)).records.length===3,'conflict no partial write');checks.push('snapshot','read-only guest','atomic renewal delta','empty delta','conflict rollback');
  await push(b,2,'delete-unsafe',[change('entry','new-id',2,null,true)],w,409);
  const reopen={...change('entry',entry.recordId,2,{...entry.data,nextDateExplicit:true,renewedById:null,previousNextDate:null}),intent:'reopen_renewal'};
  await push(b,2,'delete',[reopen,change('entry','new-id',2,null,true)],w);
  const deleted=await call('sync/pull',{...c,after:2},g);check(deleted.groups[0].records.some(r=>r.deleted),'tombstone');
  await push(b,3,'recreate',[{...next,baseRevision:3}],w,409);
  const audit=await call('sync/audit',family,o);check(audit.entries.length===3&&audit.entries[0].actorId===writer.accountId&&audit.entries[0].changes.some(c=>c.action==='delete'),'audit');check(!JSON.stringify(audit).includes('Synthetic vaccine'),'no audit values');await call('sync/audit',family,w,403);checks.push('tombstone','no resurrection','administrator audit');
  await call('families/revoke-grant',{...pet,target:guest.accountId},o);await call('sync/pull',{...c,after:3},g,403);
  await call('families/grant',{...pet,target:guest.accountId,permission:'read'},o);const fresh=await sc(g);check(fresh.accessId!==c.accessId,'fresh epoch');await call('sync/pull',{...c,after:3},g,409);await call('sync/snapshot',{...fresh,watermark:1},g,409);
  await call('families/unshare-animal',pet,o);await call('sync/snapshot',a,o,403);check((await call('sync/audit',family,o)).entries.length===3,'audit survives unshare');checks.push('revocation','new grant epoch','audit survives unshare');
  return {ok:true,checks};
}
