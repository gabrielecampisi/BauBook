import { DurableObject } from 'cloudflare:workers';
import { TransferCoordinatorEngine } from './coordinator.mjs';
import { FamilyGateway, createAuthThrottle, createDriveBudget } from './family/gateway.mjs';
import { createOidcVerifier } from './family/oidc-verifier.mjs';
import { dispatchEnvelope, handleFamilyApi } from './family/api.mjs';
import { GoogleDriveProvider,FREE_DRIVE_CHUNK } from './family/drive-provider.mjs';
import { DriveVault } from './family/drive-vault.mjs';

const enabled=env=>env.FAMILY_API_ENABLED==='true'&&!!env.FAMILY_DB;
// Separate explicit feature gate; no production resource is provisioned here.
const syncEnabled=env=>enabled(env)&&env.FAMILY_SYNC_V2_ENABLED==='true';
const driveEnabled=env=>syncEnabled(env)&&env.FAMILY_DRIVE_ENABLED==='true'&&!!env.DRIVE_CLIENT_ID&&!!env.DRIVE_CLIENT_SECRET&&!!env.DRIVE_VAULT_KEY&&!!env.DRIVE_REDIRECT_URI;
const audiences=env=>({google:(env.GOOGLE_CLIENT_IDS??'').split(',').map(x=>x.trim()).filter(Boolean),apple:(env.APPLE_CLIENT_IDS??'').split(',').map(x=>x.trim()).filter(Boolean)});
export class TransferCoordinator extends DurableObject {
  constructor(ctx,env){
    super(ctx,env);
    this.engine=new TransferCoordinatorEngine(ctx.storage);
    if(enabled(env)){
      const ids=audiences(env);
      const drive=driveEnabled(env)?{
        provider:new GoogleDriveProvider({clientId:env.DRIVE_CLIENT_ID,clientSecret:env.DRIVE_CLIENT_SECRET,chunkBytes:FREE_DRIVE_CHUNK,budget:createDriveBudget(ctx.storage,{reserveForRevocation:20})}),
        vault:new DriveVault(env.DRIVE_VAULT_KEY),clientId:env.DRIVE_CLIENT_ID,redirectUri:env.DRIVE_REDIRECT_URI
      }:undefined;
      this.gateway=new FamilyGateway(env.FAMILY_DB,this.engine,{...(syncEnabled(env)?{requireDeviceRegistration:true,deviceTransfers:true,boundAttachments:true}:{}),...(drive?{driveOptions:drive}:{}),providers:Object.keys(ids).filter(p=>ids[p].length),verifier:createOidcVerifier({audiences:ids}),rateLimit:createAuthThrottle(ctx.storage)});
    }
  }
  async dispatch(request){if(!this.gateway)return {ok:false,kind:'family',code:'AUTH_NOT_CONFIGURED'};return dispatchEnvelope(this.gateway,request);}
  async alarm(){await this.engine.alarm();}
}
export default {fetch(request,env){
  if(!enabled(env))return new Response('Not found',{status:404,headers:{'Cache-Control':'no-store'}});
  const stub=env.TRANSFER_COORDINATOR.get(env.TRANSFER_COORDINATOR.idFromName('family-transfer-global-v1'));
  let allowDrive=false;
  if(driveEnabled(env))try{allowDrive=new URL(request.url).origin===new URL(env.DRIVE_REDIRECT_URI).origin;}catch{/* fail closed */}
  return handleFamilyApi(request,r=>stub.dispatch(r),{source:request.headers.get('CF-Connecting-IP'),enableDrive:allowDrive});
}};
