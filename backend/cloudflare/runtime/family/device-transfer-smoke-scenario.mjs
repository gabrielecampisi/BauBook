/** Synthetic F3.1 HTTP scenario, shared by Node and actual local workerd. */
import { handleFamilyApi } from './api.mjs';
import { id } from './security.mjs';
import { sha256 } from '../transfer-core.mjs';

export async function deviceTransferSmoke(dispatch,seedEntitlement,{advance}={}){
  const seed=id(),checks=[];
  const check=(ok,name)=>{if(!ok)throw new Error(name);};
  const call=async(path,p,session,status=200)=>{
    const r=await handleFamilyApi(new Request('http://localhost/v1/'+path,{method:'POST',
      headers:{'Content-Type':'application/json',...(session?{Authorization:'Bearer '+session}:{})},
      body:JSON.stringify(p)}),dispatch,{source:seed});
    const body=await r.json();check(r.status===status,path+': expected '+status+', got '+r.status+' '+(body.error??''));
    return status===200?body.data:body.error;
  };
  const binary=async(method,path,session,expected=200,bytes)=>{
    const r=await handleFamilyApi(new Request('http://localhost/v1/'+path,{method,
      headers:{Authorization:'Bearer '+session,...(method==='PUT'?{'Content-Type':'application/octet-stream'}:{})},
      ...(method==='PUT'?{body:bytes}:{})}),dispatch,{source:seed});
    check(r.status===expected,method+' '+path+' expected '+expected+', got '+r.status);
    return expected===200&&method==='GET'?new Uint8Array(await r.arrayBuffer()):null;
  };
  const login=async who=>{
    const c=await call('auth/challenge',{provider:'google'});
    return call('auth/complete',{provider:'google',nonce:c.nonce,idToken:'fixture:'+c.nonce+':'+seed+'-'+who});
  };
  const owner=await login('owner'),tablet=await login('owner'),writer=await login('writer'),phone=await login('writer'),late=await login('owner');
  check(owner.accountId===tablet.accountId&&writer.accountId===phone.accountId,'account identity');
  await seedEntitlement({entitlementId:seed,ownerId:owner.accountId,state:'active'});
  const o=owner.session,t=tablet.session,w=writer.session,p=phone.session,l=late.session;
  const {familyId}=await call('families/create',{entitlementId:seed},o), family={familyId}, animal='synthetic-pet', pet={...family,animal};
  const {token}=await call('families/invite',{...family,role:'member'},o);
  await call('families/join',{token},w);
  await call('families/share-animal',pet,o);
  await call('families/grant',{...pet,target:writer.accountId,permission:'write'},o);
  const od=id(),td=id(),wd=id(),pd=id(),ld=id();
  for(const [session,deviceId] of [[o,od],[t,td],[w,wd],[p,pd]])await call('devices/register',{deviceId},session);
  const body=new TextEncoder().encode('synthetic attachment F3.1'),sha=sha256(body);
  const begin=(transferId,session=o,status=200,extra={})=>call('transfers/begin',{...pet,id:transferId,bytes:body.length,sha,...extra},session,status);
  const get=(transferId,session=o,status=200)=>call('transfers/status',{...family,id:transferId},session,status);
  const ack=(transferId,session,status=200)=>call('transfers/ack',{...family,id:transferId,sha},session,status);
  const upload=async transferId=>{
    await binary('PUT','transfers/'+familyId+'/'+transferId+'/chunks/0',o,200,body);
    return call('transfers/commit',{...family,id:transferId},o);
  };
  await begin('before-publication',o,403);
  const scope=(await call('sync/manifest',family,o)).animals[0],wire={...family,scopeId:scope.scopeId,accessId:scope.accessId};
  await call('sync/push',{...wire,cursor:0,deviceId:od,mutationId:'publish',changes:[{kind:'profile',recordId:'profile',baseRevision:0,deleted:false,data:{type:'dog',name:'Synthetic',birthDate:'2020-01-01'}}]},o);
  await call('sync/publish',{...wire,expectedHead:1,expectedCount:1},o);
  await begin('unregistered',l,403);
  await begin('spoof',o,400,{deviceId:td});
  checks.push('published scope only','registered session only','no client device spoofing');
  const first=await begin('one');
  check(first.recipients===3,'same account recipients included');
  check((await begin('one')).recipients===3,'idempotent recipient snapshot');
  check((await call('transfers/quota',family,o)).usedBytes===body.length,'single reservation');
  await call('transfers/quota',family,w,403);
  await binary('PUT','transfers/'+familyId+'/one/chunks/0',t,403,body);
  await upload('one');
  const read=await binary('GET','transfers/'+familyId+'/one/chunks/0',t);
  check(sha256(read)===sha,'binary roundtrip');
  check((await ack('one',t)).received===1,'first device ack');
  check((await ack('one',t)).received===1,'retry same ack');
  check(!(await get('one',w)).acknowledged,'another device pending');
  check((await ack('one',w)).state==='ready','second account one device insufficient');
  check((await call('transfers/quota',family,o)).usedBytes===body.length,'bytes retained');
  await call('devices/register',{deviceId:ld},l);
  await get('one',l,403);
  check((await call('transfers/changes',{...family,after:0},l)).changes.length===0,'new installation not added');
  check((await ack('one',p)).state==='delivered','final device ack');
  check((await call('transfers/quota',family,o)).usedBytes===0,'release');
  check((await ack('one',p)).state==='delivered','final ACK retry');
  checks.push('same account independent ACK','single byte reservation','binary checksum','new device excluded','final ACK releases quota');
  const second=await begin('two');check(second.recipients===4,'new device eligible only next transfer');
  await upload('two');
  await ack('two',t);await ack('two',l);await ack('two',w);
  await call('devices/unlink',{deviceId:pd},w);
  check((await get('two')).state==='delivered','unlink releases final pending');
  await get('two',p,401);
  check((await get('two',w)).acknowledged,'other session still works');
  check((await call('transfers/quota',family,o)).usedBytes===0,'unlink quota release');
  checks.push('device unlink removes pending receipt','other sessions unaffected');
  await begin('three');await upload('three');
  await call('families/revoke-grant',{...pet,target:writer.accountId},o);
  await call('families/grant',{...pet,target:writer.accountId,permission:'write'},o);
  await get('three',w,403);
  await ack('three',t);
  check((await ack('three',l)).state==='delivered','regrant cannot resurrect receipt');
  checks.push('grant revocation permanent per transfer');
  if(advance){
    await begin('expiry');await upload('expiry');await ack('expiry',t);
    await advance(7*86400_000);
    check((await get('expiry')).state==='expired','seven day expiry');
    check((await call('transfers/quota',family,o)).usedBytes===0,'expiry releases quota');
    checks.push('seven day expiry');
  }
  return {ok:true,checks};
}
