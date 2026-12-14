import { DurableObject } from 'cloudflare:workers';
import { TransferCoordinatorEngine } from './coordinator.mjs';
import { FamilyGateway, createAuthThrottle } from './family/gateway.mjs';
import { createOidcVerifier } from './family/oidc-verifier.mjs';
import { dispatchEnvelope, handleFamilyApi } from './family/api.mjs';

const enabled=env=>env.FAMILY_API_ENABLED==='true'&&!!env.FAMILY_DB;
const audiences=env=>({google:(env.GOOGLE_CLIENT_IDS??'').split(',').map(x=>x.trim()).filter(Boolean),apple:(env.APPLE_CLIENT_IDS??'').split(',').map(x=>x.trim()).filter(Boolean)});
export class TransferCoordinator extends DurableObject {
  constructor(ctx,env){
    super(ctx,env);
    this.engine=new TransferCoordinatorEngine(ctx.storage);
    if(enabled(env)){
      const ids=audiences(env);
      this.gateway=new FamilyGateway(env.FAMILY_DB,this.engine,{providers:Object.keys(ids).filter(p=>ids[p].length),verifier:createOidcVerifier({audiences:ids}),rateLimit:createAuthThrottle(ctx.storage)});
    }
  }
  async dispatch(request){if(!this.gateway)return {ok:false,kind:'family',code:'AUTH_NOT_CONFIGURED'};return dispatchEnvelope(this.gateway,request);}
  async alarm(){await this.engine.alarm();}
}
export default {fetch(request,env){
  if(!enabled(env))return new Response('Not found',{status:404,headers:{'Cache-Control':'no-store'}});
  const stub=env.TRANSFER_COORDINATOR.get(env.TRANSFER_COORDINATOR.idFromName('family-transfer-global-v1'));
  return handleFamilyApi(request,r=>stub.dispatch(r),{source:request.headers.get('CF-Connecting-IP')});
}};
