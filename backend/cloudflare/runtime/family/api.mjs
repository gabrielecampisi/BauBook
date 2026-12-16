import {Buffer} from 'node:buffer';
import { FamilyError, ensure } from './security.mjs';
import { TransferError, LIMITS } from '../transfer-core.mjs';
import { SYNC_LIMITS } from './record-validation.mjs';

const actions={
  'auth/challenge':['challenge',['provider']], 'auth/complete':['complete',['provider','nonce','idToken']], 'auth/logout':['logout',[]], 'auth/session':['sessionInfo',[]],
  'families/create':['createFamily',['entitlementId']], 'families/view':['familyView',['familyId']],
  'families/invite':['createInvite',['familyId','role']], 'families/join':['acceptInvite',['token']],
  'families/revoke-invite':['revokeInvite',['familyId','token']], 'families/revoke-member':['revokeMember',['familyId','target']],
  'families/share-animal':['shareAnimal',['familyId','animal']], 'families/unshare-animal':['unshareAnimal',['familyId','animal']],
  'families/grant':['grant',['familyId','animal','target','permission']], 'families/revoke-grant':['revokeGrant',['familyId','animal','target']],
  'devices/register':['registerDevice',['deviceId']],
  'devices/heartbeat':['heartbeatDevice',['deviceId']],
  'devices/list':['listDevices',['after']],
  'devices/unlink':['unlinkDevice',['deviceId']],
  'sync/manifest':['syncManifest',['familyId','afterAnimal','policyRevision']],
  'sync/snapshot':['syncSnapshot',['familyId','scopeId','accessId','watermark','after']],
  'sync/pull':['syncPull',['familyId','scopeId','accessId','after']],
  'sync/preview':['syncPreview',['familyId','scopeId','accessId','cursor','deviceId','mutationId','changes']],
  'sync/push':['syncPush',['familyId','scopeId','accessId','cursor','deviceId','mutationId','changes']],
  'sync/publish':['syncPublish',['familyId','scopeId','accessId','expectedHead','expectedCount']],
  'sync/audit':['syncAudit',['familyId','before']],
  'transfers/begin':['begin',['familyId','id','animal','bytes','sha','scopeId','accessId','attachmentId','attachmentRevision']], 'transfers/commit':['commit',['familyId','id']],
  'transfers/ack':['acknowledge',['familyId','id','sha']], 'transfers/status':['status',['familyId','id']],
  'transfers/changes':['changes',['familyId','after','limit']],
  'transfers/quota':['quota',['familyId']],
};
const driveBinding=['familyId','scopeId','accessId','animal','attachmentId','attachmentRevision','sha','bytes'];
const driveActions={
  'drive/status':['driveStatus',['familyId']],
  'drive/start':['driveStart',['familyId']],
  'drive/finish':['driveFinish',['familyId','state']],
  'drive/disconnect':['driveDisconnect',['familyId']],
  'drive/locate':['driveLocate',driveBinding],
  'drive/download':['driveDownload',driveBinding],
};
const headers={'Cache-Control':'no-store','X-Content-Type-Options':'nosniff'};
function json(data,status=200){return Response.json(data,{status,headers});}
async function body(request,limit){
  const declared=request.headers.get('Content-Length');
  if(declared!==null)ensure(/^\d+$/.test(declared)&&Number(declared)<=limit,'BODY_TOO_LARGE');
  if(!request.body)return new Uint8Array();
  const reader=request.body.getReader(), parts=[];let size=0;
  try{for(;;){const {done,value}=await reader.read();if(done)break;size+=value.byteLength;if(size>limit){await reader.cancel();throw new FamilyError('BODY_TOO_LARGE');}parts.push(value);}}finally{reader.releaseLock();}
  const bytes=new Uint8Array(size);let offset=0;for(const part of parts){bytes.set(part,offset);offset+=part.byteLength;}return bytes;
}
// Cloudflare D1 sends documented free-tier exhaustion errors. Match only
// those phrases, never relay arbitrary backend error messages to clients.
function quotaError(error){
  const messages=[error?.message,error?.cause?.message].filter(s=>typeof s==='string');
  return messages.some(s=>/exceeded D1['’]s free tier daily row (?:read|write) limit/i.test(s))?'FREE_TIER_LIMIT':null;
}
function errorResponse(error){
  const quota=quotaError(error);
  if(quota)error=new FamilyError(quota);
  if(!(error instanceof FamilyError)&&!(error instanceof TransferError))return json({ok:false,error:'INTERNAL_ERROR'},500);
  const code=error.code;
  if(['FREE_TIER_LIMIT','DRIVE_BUDGET','RATE_LIMITED','DRIVE_RATE_LIMITED'].includes(code)){
    const retry=code==='FREE_TIER_LIMIT'||code==='DRIVE_BUDGET'?Math.max(1,Math.ceil((86400000-Date.now()%86400000)/1000)):60;
    return Response.json({ok:false,error:code},{status:429,headers:{...headers,'Retry-After':String(retry)}});
  }
  const status=code==='UNAUTHENTICATED'?401:code==='AUTH_NOT_CONFIGURED'||code==='PROVIDER_KEYS_UNAVAILABLE'?503:code==='RATE_LIMITED'||code==='DRIVE_BUDGET'||code.endsWith('_QUOTA')?429:code==='BODY_TOO_LARGE'?413:code==='FORBIDDEN'||code==='FORBIDDEN_OR_NOT_FOUND'||code==='ENTITLEMENT_REQUIRED'||code==='OWNER_PROTECTED'?403:code==='UNKNOWN_ACTION'?404:code.endsWith('_CONFLICT')||['FAMILY_FULL','NOT_UPLOADING','NOT_AVAILABLE','INCOMPLETE_UPLOAD','NO_RECIPIENTS','RESET_REQUIRED','NO_CHANGE'].includes(code)?409:400;
  return json({ok:false,error:code},status);
}
/** Shared router. dispatch is a private RPC (or a local synthetic fixture).
 * No public provisioning, identity overrides, CORS, or entitlement-write route. */
export async function handleFamilyApi(request,dispatch,{source,enableDrive=false}={}) {
  try {
    const url=new URL(request.url), path=url.pathname;
    const key=path.startsWith('/v1/')?path.slice(4):'';
    if(enableDrive&&key==='drive/callback'&&request.method==='GET'){
      const state=url.searchParams.get('state'),code=url.searchParams.get('code'),error=url.searchParams.get('error');
      // OAuth redirect has extra Google-defined query fields; do not reflect or log any.
      ensure(url.search.length<=8192&&url.searchParams.getAll('state').length===1&&url.searchParams.getAll('code').length<=1&&url.searchParams.getAll('error').length<=1,'INVALID_REQUEST');
      const result=await dispatch({action:'driveCallback',source,payload:{state,code:code??undefined,error:error??undefined}});
      if(!result.ok)throw new FamilyError(result.code);
      return new Response(null,{status:303,headers:{...headers,Location:'/v1/drive/return','Referrer-Policy':'no-referrer'}});
    }
    if(enableDrive&&key==='drive/return'&&request.method==='GET'&&!url.search)
      return new Response('BauBook: torna all’app per completare il collegamento. / Return to the app to finish connecting.',{headers:{...headers,'Content-Type':'text/plain; charset=utf-8','Referrer-Policy':'no-referrer','Content-Security-Policy':"default-src 'none'"}});
    const driveUpload=enableDrive&&key==='drive/upload';
    const route=Object.hasOwn(actions,key)?actions[key]:enableDrive&&Object.hasOwn(driveActions,key)?driveActions[key]:null;
    const binary=/^\/v1\/transfers\/([A-Za-z0-9_-]{1,128})\/([A-Za-z0-9_-]{1,128})\/chunks\/(0|[1-9]\d{0,7})$/.exec(path);
    if(!route&&!binary&&!driveUpload)return json({ok:false,error:'NOT_FOUND'},404);
    if((route||driveUpload)&&request.method!=='POST'||binary&&!['GET','PUT'].includes(request.method))return json({ok:false,error:'METHOD_NOT_ALLOWED'},405);
    ensure(!url.search,'INVALID_REQUEST');
    const action=driveUpload?'driveUpload':route?route[0]:request.method==='PUT'?'putChunk':'readChunk';
    const auth=action==='challenge'||action==='complete';
    const session=auth?undefined:/^Bearer ([A-Za-z0-9_-]{43})$/.exec(request.headers.get('Authorization')??'')?.[1];
    if(!auth)ensure(session,'UNAUTHENTICATED');
    let payload;
    if(driveUpload){
      ensure(request.headers.get('Content-Type')==='application/octet-stream','INVALID_CONTENT_TYPE');
      const raw=request.headers.get('X-BauBook-Binding');
      ensure(typeof raw==='string'&&raw.length<=4096&&/^[A-Za-z0-9_-]+$/.test(raw),'INVALID_REQUEST');
      try{payload=JSON.parse(new TextDecoder('utf-8',{fatal:true}).decode(Buffer.from(raw,'base64url')));}catch{throw new FamilyError('INVALID_JSON');}
      ensure(payload&&typeof payload==='object'&&!Array.isArray(payload)&&Object.keys(payload).length===driveBinding.length&&Object.keys(payload).every(k=>driveBinding.includes(k)),'INVALID_REQUEST');
      ensure(Number.isSafeInteger(payload.bytes)&&payload.bytes>0&&payload.bytes<=LIMITS.fileBytes,'INVALID_REQUEST');
      payload.data=await body(request,payload.bytes);
      ensure(payload.data.length===payload.bytes,'INVALID_REQUEST');
    }else if(binary){
      payload={familyId:binary[1],id:binary[2],index:Number(binary[3])};
      if(action==='putChunk'){
        ensure(request.headers.get('Content-Type')==='application/octet-stream','INVALID_CONTENT_TYPE');
        payload.data=await body(request,LIMITS.chunkBytes);
      }
    }else{
      ensure(request.headers.get('Content-Type')?.split(';')[0].trim()==='application/json','INVALID_CONTENT_TYPE');
      try{payload=JSON.parse(new TextDecoder('utf-8',{fatal:true}).decode(await body(request,['syncPush','syncPreview'].includes(action)?SYNC_LIMITS.body:20_000)));}
      catch(error){if(error instanceof FamilyError)throw error;throw new FamilyError('INVALID_JSON');}
      ensure(payload&&typeof payload==='object'&&!Array.isArray(payload)&&Object.keys(payload).every(k=>route[1].includes(k)),'INVALID_REQUEST');
    }
    // RPC errors must be returned as data; custom Error fields may not survive RPC.
    const result=await dispatch({action,session,source:auth||action.startsWith('drive')?source:undefined,payload});
    if(!result.ok){const ErrorType=result.kind==='transfer'?TransferError:FamilyError;throw result.kind==='internal'?new Error('internal'):new ErrorType(result.code);}
    if(action==='readChunk'||action==='driveDownload')return new Response(result.value,{headers:{...headers,'Content-Type':'application/octet-stream'}});
    return json({ok:true,data:result.value??null});
  }catch(error){return errorResponse(error);}
}
export async function dispatchEnvelope(gateway,request){
  try{return {ok:true,value:await gateway.dispatch(request)};}
  catch(error){const quota=quotaError(error);if(quota)return {ok:false,kind:'family',code:quota};if(error instanceof FamilyError||error instanceof TransferError)return {ok:false,kind:error instanceof TransferError?'transfer':'family',code:error.code};return {ok:false,kind:'internal',code:'INTERNAL_ERROR'};}
}
