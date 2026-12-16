// Offline comparison of the exact Drive HTTP adapter and Family gateway.
// SQLite metrics are local statement/row-return counts, NOT Cloudflare billed scans.
import {GoogleDriveProvider,FREE_DRIVE_CHUNK} from '../runtime/family/drive-provider.mjs';
import {runDriveSmoke} from './drive-live-smoke.mjs';
import {hash} from '../runtime/family/security.mjs';

function fakeGoogle(){
  const files=new Map(),sessions=new Map();let seq=0,requests=0;
  let maxChunk=0;
  const fetcher=async(url,o)=>{
    requests++;
    const u=new URL(url);
    if(u.hostname==='oauth2.googleapis.com'){
      if(u.pathname==='/revoke')return new Response(null,{status:200});
      const grant=o.body.get('grant_type');
      if(grant==='authorization_code')return Response.json({refresh_token:'fixture-refresh',scope:'https://www.googleapis.com/auth/drive.file'});
      return Response.json({access_token:'fixture-access',scope:'https://www.googleapis.com/auth/drive.file'});
    }
    if(u.pathname.endsWith('/about'))return Response.json({user:{permissionId:'fixture-drive',me:true}});
    if(u.pathname.endsWith('/generateIds'))return Response.json({ids:['fixture'+ ++seq]});
    if(u.pathname==='/drive/v3/files'&&o.method==='POST')return Response.json(JSON.parse(o.body));
    if(u.pathname==='/upload/drive/v3/files'&&o.method==='POST'){
      const m=JSON.parse(o.body);sessions.set(m.id,{meta:m,parts:[],bytes:0});
      return new Response(null,{headers:{Location:'https://www.googleapis.com/upload/drive/v3/files?uploadType=resumable&upload_id='+m.id}});
    }
    if(u.pathname==='/upload/drive/v3/files'&&o.method==='PUT'){
      const s=sessions.get(u.searchParams.get('upload_id')),m=/^bytes (\d+)-(\d+)\/(\d+)$/.exec(o.headers['Content-Range']);
      if(!s||!m||Number(m[1])!==s.bytes||Number(m[2])+1!==s.bytes+o.body.length)return new Response(null,{status:400});
      s.parts.push(Buffer.from(o.body));s.bytes+=o.body.length;maxChunk=Math.max(maxChunk,o.body.length);
      if(s.bytes<Number(m[3]))return new Response(null,{status:308,headers:{Range:'bytes=0-'+(s.bytes-1)}});
      const data=Buffer.concat(s.parts),meta={...s.meta,trashed:false,size:String(data.length),sha256Checksum:hash(data)};
      files.set(meta.id,{meta,data});sessions.delete(meta.id);return Response.json(meta);
    }
    const match=/^\/drive\/v3\/files\/([A-Za-z0-9_-]+)$/.exec(u.pathname);
    if(match){const file=files.get(match[1]);if(!file)return new Response(null,{status:404});return u.searchParams.get('alt')==='media'?new Response(file.data):Response.json(file.meta);}
    throw new Error('Unexpected mocked endpoint');
  };
  return {fetcher,metrics:()=>({providerRequests:requests,maxChunkBytes:maxChunk})};
}
async function run(chunkBytes){
  const google=fakeGoogle(),provider=new GoogleDriveProvider({clientId:'fixture',clientSecret:'fixture',chunkBytes,fetcher:google.fetcher});
  const result=await runDriveSmoke({provider,clientId:'fixture',fileBytes:20_000_000,measure:true,consent:async(start,dispatch)=>{
    const r=await dispatch({action:'driveCallback',payload:{state:start.state,code:'synthetic'}});
    if(!r.ok)throw new Error('Synthetic callback failed');
  }});
  return {...result,chunkBytes,...google.metrics(),maxUploadProviderBound:provider.uploadRequestBound(20_000_000)};
}
const legacy=await run(512*1024),optimized=await run(FREE_DRIVE_CHUNK);
console.log(JSON.stringify({ok:legacy.ok&&optimized.ok,syntheticOnly:true,fileBytes:20_000_000,legacy,optimized},null,2));
if(!legacy.ok||!optimized.ok)process.exitCode=1;
