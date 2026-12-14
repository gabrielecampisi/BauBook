/** Synthetic F2.3 HTTP/RPC exercise; no caller-supplied data. */
import { handleFamilyApi } from './api.mjs';
import { id } from './security.mjs';
export async function conflictSmoke(dispatch,seedEntitlement){
  const seed=id(),checks=[];const assert=(v,label)=>{if(!v)throw new Error(label);};
  const call=async(path,p,s,status=200)=>{const r=await handleFamilyApi(new Request(`http://localhost/v1/${path}`,{method:'POST',headers:{'Content-Type':'application/json',...(s?{Authorization:`Bearer ${s}`}:{})},body:JSON.stringify(p)}),dispatch,{source:'synthetic-f23'});const body=await r.json();assert(r.status===status,`${path}: expected ${status}, got ${r.status} ${body.error??''}`);return body.data;};
  const login=async n=>{const c=await call('auth/challenge',{provider:'google'});return call('auth/complete',{provider:'google',nonce:c.nonce,idToken:`fixture:${c.nonce}:${seed}-${n}`});};
  const owner=await login('o'),member=await login('m'),o=owner.session,m=member.session;
  await seedEntitlement({entitlementId:seed,ownerId:owner.accountId,state:'active'});const {familyId}=await call('families/create',{entitlementId:seed},o),family={familyId},pet={...family,animal:'pet'};
  const {token}=await call('families/invite',{...family,role:'member'},o);await call('families/join',{token},m);await call('families/share-animal',pet,o);await call('families/grant',{...pet,target:member.accountId,permission:'write'},o);
  const scope=async s=>{const a=(await call('sync/manifest',family,s)).animals[0];return {...family,scopeId:a.scopeId,accessId:a.accessId};};
  const a=await scope(o),change=(kind,recordId,baseRevision,data,deleted=false)=>({kind,recordId,baseRevision,data,deleted});
  const push=(sc,cursor,mutationId,changes,s,status=200)=>call('sync/push',{...sc,cursor,mutationId,deviceId:'device',changes},s,status);
  const preview=(sc,cursor,changes,s,status=200)=>call('sync/preview',{...sc,cursor,mutationId:'preview',deviceId:'device',changes},s,status);
  const profile=change('profile','profile',0,{name:'Synthetic Pet',type:'dog',birthDate:'2020-01-01',coat:'white'}),therapy=change('entry','therapy',0,{type:'therapy',title:'Synthetic',date:'2026-12-14'}),visit=change('entry','visit',0,{type:'visit',title:'Synthetic',date:'2026-12-14'}),attachment=change('attachment','file',0,{parentKind:'entry',parentId:'visit',sha:'a'.repeat(64),bytes:100,mime:'application/pdf',order:0});
  await push(a,0,'initial',[profile,therapy,visit,attachment],o);await call('sync/publish',{...a,expectedHead:1,expectedCount:4},o);const b=await scope(m);
  const day={...change('dose_day','therapy',0,{done:true}),day:'2026-12-14'};await push(b,1,'dose1',[day],m);const equivalent=await push(a,1,'dose2',[day],o);assert(equivalent.alreadyApplied&&equivalent.revision===2,'equivalent receipt');assert((await push(a,1,'dose2',[day],o)).replayed,'equivalent receipt retry');await push(a,1,'dose2',[{...day,data:{done:false}}],o,409);await push(a,1,'opposite',[{...day,data:{done:false}}],o,409);checks.push('equivalent day confirmation','durable no-op receipt','opposite day conflict');
  await push(a,2,'coat',[{...profile,baseRevision:1,data:{...profile.data,coat:'black'}}],o);
  const local={...profile,baseRevision:1,data:{...profile.data,name:'Changed name'}};const suggestion=await preview(b,2,[local],m);assert(suggestion.records[0].status==='safe_merge'&&suggestion.records[0].suggestion.data.coat==='black','cosmetic merge');
  const clinical=await preview(b,2,[{...local,data:{...profile.data,allergies:'synthetic note'}}],m);assert(clinical.records[0].status==='manual_review','clinical review');
  await push(b,suggestion.head,'merge',[suggestion.records[0].suggestion],m);checks.push('cosmetic rebase proposal','clinical manual review');
  await push(a,4,'replace',[{...attachment,baseRevision:1,data:{...attachment.data,sha:'b'.repeat(64)}}],o);await push(b,4,'racing-file',[{...attachment,baseRevision:1,data:{...attachment.data,sha:'c'.repeat(64)}}],m,409);
  await push(b,5,'move',[{...attachment,baseRevision:5,data:{...attachment.data,parentKind:'profile',parentId:'profile'}}],m,409);
  await push(a,5,'delete',[change('entry','visit',1,null,true)],o);await push(b,6,'edit-archived',[{...attachment,baseRevision:5,data:{...attachment.data,sha:'d'.repeat(64)}}],m,409);
  const gone=await preview(b,5,[{...visit,baseRevision:1,data:{...visit.data,title:'changed'}}],m);assert(gone.records[0].status==='deleted_on_server','delete wins without resurrection');
  const audit=await call('sync/audit',family,o);assert(audit.entries.length===6&&audit.entries[0].changes[0].childPolicy==='archive','audit no false event');checks.push('attachment replacement conflict','immutable attachment parent','archived children','deleted record preview','audit actual changes only');
  await call('families/revoke-grant',{...pet,target:member.accountId},o);await preview(b,5,[local],m,403);await call('families/grant',{...pet,target:member.accountId,permission:'write'},o);const fresh=await scope(m);await preview(b,6,[local],m,409);await preview(fresh,5,[local],m,409);const after=await preview(fresh,6,[local],m);assert(after.records[0].status==='manual_review'&&!after.records[0].suggestion,'no history before grant');checks.push('revoked preview denied','new epoch requires snapshot','no pre-grant history merge');
  return {ok:true,checks};
}
