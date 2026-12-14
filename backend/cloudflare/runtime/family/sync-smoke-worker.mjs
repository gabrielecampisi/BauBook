import { DurableObject } from 'cloudflare:workers';
import { TransferCoordinatorEngine } from '../coordinator.mjs';
import { FamilyGateway,createAuthThrottle } from './gateway.mjs';
import { dispatchEnvelope } from './api.mjs';
import { syncSmoke } from './sync-smoke-scenario.mjs';
import { conflictSmoke } from './conflict-smoke-scenario.mjs';
export class LocalSyncCoordinator extends DurableObject {
  constructor(ctx,env){super(ctx,env);this.engine=new TransferCoordinatorEngine(ctx.storage);this.gateway=new FamilyGateway(env.FAMILY_DB,this.engine,{providers:['google'],rateLimit:createAuthThrottle(ctx.storage),verifier:async({provider,nonce,idToken})=>{
    if(!idToken.startsWith(`fixture:${nonce}:`))throw new Error('fixture mismatch');return {provider,subject:idToken.split(':').at(-1)};
  }});}
  async dispatch(r){if(this.env.F22_LOCAL_SMOKE!=='synthetic-only'&&this.env.F23_LOCAL_SMOKE!=='synthetic-only')throw new Error('disabled');return dispatchEnvelope(this.gateway,r);}
  async seed(e){if(this.env.F22_LOCAL_SMOKE!=='synthetic-only'&&this.env.F23_LOCAL_SMOKE!=='synthetic-only')throw new Error('disabled');return this.gateway.family.recordVerifiedEntitlement({...e,validUntil:Date.now()+600_000});}
  async alarm(){await this.engine.alarm();}
  async cleanup(){if(this.env.F22_LOCAL_SMOKE!=='synthetic-only'&&this.env.F23_LOCAL_SMOKE!=='synthetic-only')throw new Error('disabled');await this.ctx.storage.deleteAlarm();await this.ctx.storage.deleteAll();}
}
export default {async fetch(request,env){
  const u=new URL(request.url),f23=env.F23_LOCAL_SMOKE==='synthetic-only';if((!f23&&env.F22_LOCAL_SMOKE!=='synthetic-only')||!['127.0.0.1','localhost'].includes(u.hostname)||u.pathname!==(f23?'/conflict-smoke':'/sync-smoke')||request.method!=='POST')return new Response('Not found',{status:404});
  const stub=env.SYNC_SMOKE_COORDINATOR.get(env.SYNC_SMOKE_COORDINATOR.newUniqueId());
  try{const base=await syncSmoke(r=>stub.dispatch(r),e=>stub.seed(e));if(!f23)return Response.json(base);const added=await conflictSmoke(r=>stub.dispatch(r),e=>stub.seed(e));return Response.json({ok:base.ok&&added.ok,checks:[...base.checks,...added.checks]});}
  catch(error){return Response.json({ok:false,detail:String(error?.message??error)},{status:500});}
  finally{await stub.cleanup();}
}};
