// Local-only synthetic fixture. Never deploy this entrypoint.
import { DurableObject } from 'cloudflare:workers';
import { TransferCoordinatorEngine } from '../coordinator.mjs';
import { FamilyGateway,createAuthThrottle } from './gateway.mjs';
import { dispatchEnvelope,handleFamilyApi } from './api.mjs';
import { id,ensure,hash } from './security.mjs';
import { DriveVault } from './drive-vault.mjs';

const f33=env=>env.F33_LOCAL_SMOKE==='synthetic-only';
const f32=env=>f33(env)||env.F32_LOCAL_SMOKE==='synthetic-only';
const enabled=env=>f32(env)||env.F25_LOCAL_SMOKE==='synthetic-only';
// Local synthetic provider, absolutely no Google calls.
function fixtureDrive(storage){
  return {
    exchange:async({code})=>{ensure(code==='synthetic-consent','DRIVE_CONSENT_REQUIRED');return 'synthetic-refresh';},
    refresh:async value=>{ensure(value==='synthetic-refresh','DRIVE_CONSENT_REQUIRED');return 'synthetic-access';},
    accountIdentity:async()=>'synthetic-drive-account',
    verifyFolder:async()=>{},
    createFolder:async()=>id(),
    generateId:async()=>id(),
    upload:async(_t,f,data)=>{ensure(hash(data)===f.sha,'DRIVE_INTEGRITY');for(let i=0;i<data.length;i+=65536)await storage.put('fixture-drive:'+f.drive_id+':'+i,data.slice(i,i+65536));},
    download:async(_t,f)=>{const data=new Uint8Array(f.bytes);for(let i=0;i<f.bytes;i+=65536){const part=await storage.get('fixture-drive:'+f.drive_id+':'+i);ensure(part,'DRIVE_NOT_FOUND');data.set(part,i);}ensure(hash(data)===f.sha,'DRIVE_INTEGRITY');return data;},
    revoke:async()=>{},
  };
}
export class LocalClientCoordinator extends DurableObject {
  constructor(ctx,env){
    super(ctx,env);
    this.engine=new TransferCoordinatorEngine(ctx.storage);
    this.gateway=new FamilyGateway(env.FAMILY_DB,this.engine,{
      ...(f33(env)?{driveOptions:{provider:fixtureDrive(ctx.storage),vault:new DriveVault('ab'.repeat(32)),clientId:'synthetic-local-only',redirectUri:'http://127.0.0.1:8795/v1/drive/callback',allowLoopback:true}}:{}),
      providers:['google'],requireDeviceRegistration:true,deviceTransfers:f32(env),boundAttachments:f32(env),rateLimit:createAuthThrottle(ctx.storage),
      verifier:async({provider,nonce,idToken})=>{
        if(!idToken.startsWith(`fixture:${nonce}:`))throw new Error('fixture mismatch');
        return {provider,subject:idToken.split(':').at(-1)};
      }
    });
  }
  async alarm(){await this.engine.alarm();}
  async dispatch(r){
    if(!enabled(this.env))throw new Error('disabled');
    return dispatchEnvelope(this.gateway,r);
  }
  async fixture(){
    if(!enabled(this.env))throw new Error('disabled');
    const seed=id();
    const call=async(action,payload,session)=>{
      const r=await this.dispatch({action,payload,session,source:seed});
      if(!r.ok)throw new Error('fixture setup failed');
      return r.value;
    };
    const login=async name=>{
      const c=await call('challenge',{provider:'google'});
      return call('complete',{provider:'google',nonce:c.nonce,idToken:`fixture:${c.nonce}:${seed}-${name}`});
    };
    const owner=await login('owner'), second=await login('owner'), member=await login('member');
    if(owner.accountId!==second.accountId)throw new Error('identity mismatch');
    await this.gateway.family.recordVerifiedEntitlement({entitlementId:seed,ownerId:owner.accountId,state:'active',validUntil:Date.now()+600_000});
    const {familyId}=await call('createFamily',{entitlementId:seed},owner.session);
    const animal='synthetic-pet';
    await call('shareAnimal',{familyId,animal},owner.session);
    const {token}=await call('createInvite',{familyId,role:'member'},owner.session);
    await call('acceptInvite',{token},member.session);
    await call('grant',{familyId,animal,target:member.accountId,permission:'write'},owner.session);
    const scope=(await this.gateway.sync.manifest(owner.accountId,{familyId})).animals.find(a=>a.animal===animal);
    return {familyId,animal,scopeId:scope.scopeId,owner,second,member};
  }
}
export default {async fetch(request,env){
  const u=new URL(request.url);
  if(!enabled(env)||!['127.0.0.1','localhost'].includes(u.hostname)||(!f32(env)&&request.method!=='POST'))
    return new Response('Not found',{status:404});
  const stub=env.CLIENT_SMOKE_COORDINATOR.get(env.CLIENT_SMOKE_COORDINATOR.idFromName('local-synthetic-only'));
  if(u.pathname==='/fixture'&&request.method==='POST'){
    try{return Response.json({ok:true,data:await stub.fixture()},{headers:{'Cache-Control':'no-store'}});}
    catch{return Response.json({ok:false,error:'FIXTURE_FAILED'},{status:500});}
  }
  if(!u.pathname.startsWith('/v1/sync/')&&!u.pathname.startsWith('/v1/devices/')&&!(f32(env)&&u.pathname.startsWith('/v1/transfers/'))&&!(f33(env)&&u.pathname.startsWith('/v1/drive/')))return new Response('Not found',{status:404});
  return handleFamilyApi(request,r=>stub.dispatch(r),{source:'synthetic-client',enableDrive:f33(env)});
}};
