// Dedicated remote staging entrypoint. NEVER use production database or real data.
import { DurableObject } from 'cloudflare:workers';
import { TransferCoordinatorEngine } from './coordinator.mjs';
import { authorizedSmoke, stagingEnabled, reserveSmoke, infrastructureSmoke } from './f36-staging-smoke.mjs';
const headers={'Cache-Control':'no-store','X-Content-Type-Options':'nosniff'};
export class F36StagingCoordinator extends DurableObject {
  #running=false;
  async run(){
    if(!stagingEnabled(this.env))return {ok:false,error:'DISABLED'};
    if(this.#running)return {ok:false,error:'BUSY'};
    this.#running=true;
    try{
      if(!reserveSmoke(this.ctx.storage))return {ok:false,error:'DAILY_SMOKE_LIMIT'};
      return await infrastructureSmoke(this.env.FAMILY_DB,this.ctx.storage);
    }finally{this.#running=false;}
  }
  async alarm(){await new TransferCoordinatorEngine(this.ctx.storage).alarm();}
}
export default {async fetch(request,env){
  if(!authorizedSmoke(request,env))return new Response('Not found',{status:404,headers});
  try{
    const stub=env.F36_COORDINATOR.get(env.F36_COORDINATOR.idFromName('staging-smoke-v1'));
    const result=await stub.run();
    return Response.json(result,{status:result.ok?200:result.error==='DAILY_SMOKE_LIMIT'?429:result.error==='BUSY'?409:500,headers});
  }catch{return Response.json({ok:false,error:'STAGING_RUNTIME_FAILED'},{status:500,headers});}
}};
