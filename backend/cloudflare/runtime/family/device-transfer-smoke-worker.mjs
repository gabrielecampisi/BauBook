import { DurableObject } from 'cloudflare:workers';
import { TransferCoordinatorEngine } from '../coordinator.mjs';
import { FamilyGateway,createAuthThrottle } from './gateway.mjs';
import { dispatchEnvelope } from './api.mjs';
import { deviceTransferSmoke } from './device-transfer-smoke-scenario.mjs';
export class LocalDeviceTransferCoordinator extends DurableObject {
  constructor(ctx,env){
    super(ctx,env);this.engine=new TransferCoordinatorEngine(ctx.storage);
    this.gateway=new FamilyGateway(env.FAMILY_DB,this.engine,{
      providers:['google'],requireDeviceRegistration:true,deviceTransfers:true,rateLimit:createAuthThrottle(ctx.storage),
      verifier:async({provider,nonce,idToken})=>{if(!idToken.startsWith(`fixture:${nonce}:`))throw new Error('fixture mismatch');return {provider,subject:idToken.split(':').at(-1)};}
    });
  }
  async dispatch(r){if(this.env.F31_LOCAL_SMOKE!=='synthetic-only')throw new Error('disabled');return dispatchEnvelope(this.gateway,r);}
  async seed(e){if(this.env.F31_LOCAL_SMOKE!=='synthetic-only')throw new Error('disabled');return this.gateway.family.recordVerifiedEntitlement({...e,validUntil:Date.now()+600_000});}
  async alarm(){await this.engine.alarm();}
  async cleanup(){if(this.env.F31_LOCAL_SMOKE!=='synthetic-only')throw new Error('disabled');await this.ctx.storage.deleteAlarm();await this.ctx.storage.deleteAll();}
}
export default {async fetch(request,env){
  const u=new URL(request.url);
  if(env.F31_LOCAL_SMOKE!=='synthetic-only'||!['127.0.0.1','localhost'].includes(u.hostname)||u.pathname!=='/device-transfer-smoke'||request.method!=='POST')return new Response('Not found',{status:404});
  const stub=env.DEVICE_TRANSFER_COORDINATOR.get(env.DEVICE_TRANSFER_COORDINATOR.newUniqueId());
  try{return Response.json(await deviceTransferSmoke(r=>stub.dispatch(r),e=>stub.seed(e)));}
  catch(error){return Response.json({ok:false,detail:String(error?.message??error)},{status:500});}
  finally{await stub.cleanup();}
}};
