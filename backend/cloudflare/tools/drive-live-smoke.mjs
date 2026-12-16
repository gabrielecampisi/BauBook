// Local developer-only real OAuth/Drive smoke, no Cloudflare deploy or bindings.
// All BauBook data, sessions, coordination and credentials are in-memory fixtures.
// Only the explicit OAuth consent and synthetic Drive folder/file are real.
import { readFile } from 'node:fs/promises';
import { createServer } from 'node:http';
import { execFile } from 'node:child_process';
import { randomBytes } from 'node:crypto';
import { pathToFileURL } from 'node:url';
import { Buffer } from 'node:buffer';
import { openD1 } from '../test/d1-shim.mjs';
import { storageFixture } from '../test/storage-shim.mjs';
import { GoogleDriveProvider } from '../runtime/family/drive-provider.mjs';
import { DriveVault } from '../runtime/family/drive-vault.mjs';
import { FamilyGateway } from '../runtime/family/gateway.mjs';
import { TransferCoordinatorEngine } from '../runtime/coordinator.mjs';
import { handleFamilyApi,dispatchEnvelope } from '../runtime/family/api.mjs';
import { ensure,hash,id,FamilyError } from '../runtime/family/security.mjs';

export const ORIGIN='http://127.0.0.1:8796';
export const REDIRECT=ORIGIN+'/v1/drive/callback';
const folderPrefix='BauBook Family TEST F3.4';
const validClient=v=>typeof v==='string'&&v.endsWith('.apps.googleusercontent.com')&&v.length<512;
export function parseCredentials(json){
  const c=json?.web;
  ensure(c&&validClient(c.client_id)&&typeof c.client_secret==='string'&&c.client_secret.length>0&&c.client_secret.length<1024&&
    Array.isArray(c.redirect_uris)&&c.redirect_uris.includes(REDIRECT),'INVALID_OAUTH_CLIENT_JSON');
  return {clientId:c.client_id,clientSecret:c.client_secret};
}

export function safeDiagnostic(error){
  const name=typeof error?.name==='string'&&/^[A-Za-z][A-Za-z0-9_]{0,40}$/.test(error.name)?error.name:'Error';
  const code=typeof error?.code==='string'&&/^[A-Z][A-Z0-9_]{0,63}$/.test(error.code)?error.code:undefined;
  const known=/\b(drive-live-smoke|drive-provider|drive-oauth|drive-service|drive-vault|gateway|coordinator|transfer-core|sql-driver|d1-shim|storage-shim|api)\.mjs:(\d+):(\d+)\b/;
  const frames=typeof error?.stack==='string'?error.stack.split('\n').slice(1).map(l=>known.exec(l)).filter(Boolean).slice(0,4).map(m=>m[1]+'.mjs:'+m[2]+':'+m[3]):[];
  return {name,...(code?{code}:{}),node:process.version,...(frames.length?{frames}: {})};
}

// Only OAuth callback/return are reachable over TCP; no fixture provisioning,
// sessions, attachment routes or credentials exposed to other local processes.
export function callbackListener(dispatch,{origin=ORIGIN}={}){
  const expected=new URL(origin);
  return createServer(async(req,res)=>{
    try{
      ensure(req.method==='GET'&&req.headers.host===expected.host&&typeof req.url==='string'&&req.url.startsWith('/')&&req.url.length<=8192,'INVALID_REQUEST');
      const u=new URL(req.url,origin);
      ensure(u.origin===origin&&['/v1/drive/callback','/v1/drive/return'].includes(u.pathname),'INVALID_REQUEST');
      const result=await handleFamilyApi(new Request(u),dispatch,{source:'local-oauth',enableDrive:true});
      res.writeHead(result.status,Object.fromEntries(result.headers));
      res.end(Buffer.from(await result.arrayBuffer()));
    }catch{res.writeHead(404,{'Cache-Control':'no-store','Referrer-Policy':'no-referrer'});res.end('Not found');}
  });
}

export async function runDriveSmoke({provider,clientId,consent,report=()=>{},now=Date.now,fileBytes=600000,measure=false}){
  ensure(Number.isSafeInteger(fileBytes)&&fileBytes>0&&fileBytes<=20_000_000,'INVALID_FILE_SIZE');
  let db,gateway,storageMetrics,initStage='database';
  const cleanup=[];
  try{
    db=openD1({sync:true});
    initStage='sqlite-capabilities';
    ensure(typeof db.raw.prepare('SELECT 1').columns==='function','NODE_SQLITE_VERSION_UNSUPPORTED');
    initStage='coordinator';
    const {storage,metrics}=storageFixture({after:f=>cleanup.push(f)});storageMetrics=metrics;
    gateway=new FamilyGateway(db,new TransferCoordinatorEngine(storage,{now}),{
    now,providers:['google'],requireDeviceRegistration:true,deviceTransfers:true,boundAttachments:true,
    driveOptions:{provider,vault:new DriveVault(randomBytes(32).toString('hex')),clientId,redirectUri:REDIRECT,allowLoopback:true},
    verifier:async({provider,nonce,idToken})=>{
      ensure(idToken.startsWith('fixture:'+nonce+':'),'INVALID_IDENTITY');
      return {provider,subject:idToken.split(':').at(-1)};
    },
    });
  }catch(e){
    try{db?.close();}catch{}
    for(const f of cleanup)try{f();}catch{}
    return {ok:false,stage:initStage,code:e instanceof FamilyError?e.code:'LOCAL_SETUP_FAILED',diagnostic:safeDiagnostic(e),checks:[]};
  }
  const dispatch=r=>dispatchEnvelope(gateway,r);
  const api=async(path,payload,account,{binary=false,expect=200}={})=>{
    const headers={'Content-Type':binary?'application/octet-stream':'application/json',...(account?{Authorization:'Bearer '+account.session}:{})};
    let body;
    if(binary){headers['X-BauBook-Binding']=Buffer.from(JSON.stringify(payload.binding)).toString('base64url');body=payload.data;}
    else body=JSON.stringify(payload);
    const r=await handleFamilyApi(new Request(ORIGIN+'/v1/'+path,{method:'POST',headers,body}),dispatch,{source:'local-smoke',enableDrive:true});
    if(r.status!==expect){
      let code='HTTP_'+r.status;
      try{const j=await r.json();if(typeof j.error==='string'&&/^[A-Z_]{1,64}$/.test(j.error))code=j.error;}catch{}
      throw new FamilyError(code);
    }
    if(path==='drive/download'&&r.status===200)return Buffer.from(await r.arrayBuffer());
    const j=await r.json();
    if(expect===200)ensure(j.ok,'SMOKE_FAILED');
    return expect===200?j.data:j.error;
  };
  const login=async subject=>{
    const c=await api('auth/challenge',{provider:'google'});
    return api('auth/complete',{provider:'google',nonce:c.nonce,idToken:'fixture:'+c.nonce+':'+subject});
  };
  let owner,family,connected=false,stage='identity',failure;
  const checks=[];
  const pass=label=>{checks.push(label);report(label);};
  try{
    owner=await login('owner');const member=await login('member');
    const od=id(),md=id();
    await gateway.family.recordVerifiedEntitlement({entitlementId:id(),ownerId:owner.accountId,state:'active',validUntil:now()+30*60_000});
    const ent=db.raw.prepare('SELECT id FROM bb_entitlements WHERE owner_id=?').get(owner.accountId);
    family={familyId:(await api('families/create',{entitlementId:ent.id},owner)).familyId};
    const animal='synthetic-pet',pet={...family,animal};
    await api('families/share-animal',pet,owner);
    const invite=await api('families/invite',{...family,role:'member'},owner);
    await api('families/join',{token:invite.token},member);
    await api('devices/register',{deviceId:od},owner);await api('devices/register',{deviceId:md},member);
    stage='consent';
    const start=await api('drive/start',family,owner);
    await consent(start,dispatch);
    const finish=await api('drive/finish',{...family,state:start.state},owner);
    ensure(finish.state==='connected','DRIVE_CONSENT_REQUIRED');connected=true;pass('OAuth offline e cartella Drive privata');
    stage='metadata';
    const scope=(await api('sync/manifest',family,owner)).animals[0];
    const wire={...pet,scopeId:scope.scopeId,accessId:scope.accessId};
    const data=Buffer.alloc(fileBytes);
    for(let i=0;i<data.length;i++)data[i]=i%251;
    const sha=hash(data);
    const C=(kind,recordId,data)=>({kind,recordId,baseRevision:0,data,deleted:false});
    await api('sync/push',{...family,scopeId:wire.scopeId,accessId:wire.accessId,cursor:0,deviceId:od,mutationId:'f34-first',changes:[
      C('profile','profile',{name:'Synthetic F34',type:'dog',birthDate:'2020-01-01'}),
      C('entry','visit',{type:'visit',date:'2026-01-01',title:'Synthetic only'}),
      C('attachment','doc',{parentKind:'entry',parentId:'visit',sha,bytes:data.length,mime:'application/pdf',order:0}),
    ]},owner);
    await api('sync/publish',{...family,scopeId:wire.scopeId,accessId:wire.accessId,expectedHead:1,expectedCount:3},owner);
    const binding={...wire,attachmentId:'doc',attachmentRevision:1,sha,bytes:data.length};
    stage='upload';
    ensure((await api('drive/locate',binding,owner)).state==='missing','SMOKE_FAILED');
    ensure((await api('drive/upload',{binding,data},owner,{binary:true})).state==='ready','SMOKE_FAILED');
    pass(fileBytes===600000?'Upload binario reale (600 KB, più chunk)':'Upload binario ('+fileBytes+' byte)');
    const first=db.raw.prepare('SELECT drive_id FROM bb_drive_files').get()?.drive_id;
    ensure((await api('drive/upload',{binding,data},owner,{binary:true})).state==='ready','SMOKE_FAILED');
    ensure(db.raw.prepare('SELECT count(*) n FROM bb_drive_files').get().n===1&&db.raw.prepare('SELECT drive_id FROM bb_drive_files').get().drive_id===first,'SMOKE_FAILED');
    ensure((await api('transfers/quota',family,owner)).usedBytes===0,'SMOKE_FAILED');pass('Retry senza duplicati e quota temporanea zero');
    stage='selective';
    ensure(await api('drive/download',binding,member,{expect:403})==='FORBIDDEN','SMOKE_FAILED');
    await api('families/grant',{...pet,target:member.accountId,permission:'read'},owner);
    const ms=(await api('sync/manifest',family,member)).animals[0];
    const mp={...binding,accessId:ms.accessId};
    ensure((await api('drive/download',mp,member)).equals(data),'DRIVE_INTEGRITY');pass('Download da membro autorizzato, SHA-256 verificato');
    stage='late-device';
    const late=await login('owner');await api('devices/register',{deviceId:id()},late);
    ensure((await api('drive/download',binding,late)).equals(data),'DRIVE_INTEGRITY');pass('Nuovo dispositivo recupera file persistente');
    await api('families/revoke-grant',{...pet,target:member.accountId},owner);
    ensure(await api('drive/download',mp,member,{expect:403})==='FORBIDDEN','SMOKE_FAILED');pass('Revoca selettiva blocca il download');
    stage='disconnect';
  }catch(e){failure={stage,code:e instanceof FamilyError?e.code:'SMOKE_FAILED',diagnostic:safeDiagnostic(e)};}
  finally{
    if(connected)try{
      const result=await api('drive/disconnect',family,owner);
      ensure(result.mode==='temporary'&&result.revokedAtGoogle===true,'DRIVE_REVOKE_UNCONFIRMED');
      pass('Revoca OAuth Google e ritorno al percorso temporaneo');
      ensure((await api('drive/status',family,owner)).mode==='temporary','SMOKE_FAILED');
    }catch(e){failure??={stage:'disconnect',code:e instanceof FamilyError?e.code:'SMOKE_FAILED',diagnostic:safeDiagnostic(e)};}
    try{db.close();}catch(e){failure??={stage:'cleanup',code:'LOCAL_SETUP_FAILED',diagnostic:safeDiagnostic(e)};}
    for(const f of cleanup)try{f();}catch(e){failure??={stage:'cleanup',code:'LOCAL_SETUP_FAILED',diagnostic:safeDiagnostic(e)};}
  }
  const result=failure?{ok:false,...failure,checks}:{ok:true,checks};
  if(measure)result.localMetrics={d1:{...db.metrics},do:{...storageMetrics}};
  return result;
}

// The local developer CLI opens only the Google OAuth authorization page,
// never an arbitrary URL or a shell command. Manual fallback on failure.
export async function openConsentBrowser(rawUrl,{platform=process.platform,launch=execFile}={}){
  let url;
  try{url=new URL(rawUrl);}catch{return false;}
  if(platform!=='darwin'||url.origin!=='https://accounts.google.com'||url.pathname!=='/o/oauth2/v2/auth'||url.username||url.password||url.hash)return false;
  return new Promise(resolve=>{
    try{launch('/usr/bin/open',[url.href],{timeout:5000,windowsHide:true},error=>resolve(!error));}
    catch{resolve(false);}
  });
}

async function interactiveConsent(start,dispatch){
  const server=callbackListener(async r=>{
    const result=await dispatch(r);
    if(r.action==='driveCallback'&&result.ok&&r.payload.state===start.state){
      // Give browser time to follow the 303 and display the local return page.
      setTimeout(()=>complete?.(),500);
    }
    return result;
  });
  let complete,rejectWait,timer;
  const waiting=new Promise((resolve,reject)=>{complete=resolve;rejectWait=reject;});
  let listening=false;
  try{
    await new Promise((resolve,reject)=>{server.once('error',reject);server.listen(8796,'127.0.0.1',()=>{listening=true;resolve();});});
    console.log('\nApri questo URL nel tuo browser personale (non incollarlo in chat):\n'+start.authorizationUrl+'\n');
    console.log('Autorizza soltanto BauBook Family TEST. Il test creerà un file sintetico di 600 KB nel tuo Drive.');
    timer=setTimeout(()=>rejectWait(new FamilyError('DRIVE_CONSENT_TIMEOUT')),Math.max(1,start.expiresAt-Date.now()));
    const opened=await openConsentBrowser(start.authorizationUrl);
    console.log(opened?'Browser predefinito aperto. Attendo il consenso Google…':'Apertura automatica non disponibile: apri manualmente il link sopra.');
    await waiting;
  }finally{clearTimeout(timer);if(listening){server.closeAllConnections();await new Promise(r=>server.close(r));}}
}

async function main(){
  let stage='credentials';
  try{
    const file=process.argv[2];ensure(typeof file==='string'&&file.length>0,'OAUTH_JSON_PATH_REQUIRED');
    const creds=parseCredentials(JSON.parse(await readFile(file,'utf8')));
    stage='smoke';
    let count=0;
    const name=folderPrefix+' '+new Date().toISOString().replace(/[:.]/g,'-');
    // Separate local budget (max 50 calls per execution, including OAuth).
    const provider=new GoogleDriveProvider({...creds,folderName:name,budget:()=>ensure(++count<=50,'DRIVE_BUDGET')});
    console.log('Test solo locale. Nessun deploy Cloudflare; nessun dato BauBook reale.');
    console.log('Cartella sintetica prevista: '+name);
    const result=await runDriveSmoke({provider,clientId:creds.clientId,consent:interactiveConsent,report:s=>console.log('PASS: '+s)});
    console.log(JSON.stringify({...result,providerRequests:count}));
    console.log('Se creata, puoi spostare nel cestino la sola cartella di test indicata sopra. Se la revoca non è confermata, rimuovi manualmente l’accesso da https://myaccount.google.com/connections');
    if(!result.ok)process.exitCode=1;
  }catch(e){
    console.log(JSON.stringify({ok:false,stage,code:e instanceof FamilyError?e.code:'LOCAL_SETUP_FAILED',diagnostic:safeDiagnostic(e)}));
    process.exitCode=1;
  }
}
if(process.argv[1]&&pathToFileURL(process.argv[1]).href===import.meta.url)await main();
