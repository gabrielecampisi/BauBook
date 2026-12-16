import {providerFetch} from './provider-fetch.mjs';
import {Buffer} from 'node:buffer';
import {ensure,FamilyError,hash} from './security.mjs';
import {LIMITS} from '../transfer-core.mjs';
const ROOT='https://www.googleapis.com';
const FIELDS='id,parents,trashed,size,sha256Checksum,appProperties,mimeType';
const CHUNK=512*1024;
export const FREE_DRIVE_CHUNK=2*1024*1024; // Drive resumable protocol: multiple of 256 KiB except final.
export const driveId=v=>typeof v==='string'&&/^[A-Za-z0-9_-]{1,256}$/.test(v);
const path=id=>{ensure(driveId(id),'DRIVE_INVALID_ID');return '/drive/v3/files/'+id;};

export class GoogleDriveProvider {
  constructor({clientId,clientSecret,fetcher=providerFetch,budget,folderName='BauBook Family',chunkBytes=CHUNK}={}){
    this.clientId=clientId;this.clientSecret=clientSecret;this.fetcher=fetcher;this.budget=budget;this.folderName=folderName;
    ensure(Number.isSafeInteger(chunkBytes)&&chunkBytes>=256*1024&&chunkBytes<=4*1024*1024&&chunkBytes%(256*1024)===0,'DRIVE_NOT_CONFIGURED');
    this.chunkBytes=chunkBytes;
  }
  async request(url,options={},kind='normal'){
    await this.budget?.(kind);
    try{return await this.fetcher(url,{...options,redirect:'manual',signal:AbortSignal.timeout(30000)});}
    catch{throw new FamilyError('DRIVE_RETRY');}
  }
  async json(r){
    try{return await r.json();}catch{throw new FamilyError('DRIVE_RETRY');}
  }
  check(r){
    if(r.ok)return;
    if(r.status===401)throw new FamilyError('DRIVE_CONSENT_REQUIRED');
    if(r.status===403)throw new FamilyError('DRIVE_ACCESS_OR_QUOTA');
    if(r.status===404)throw new FamilyError('DRIVE_NOT_FOUND');
    if(r.status===429)throw new FamilyError('DRIVE_RATE_LIMITED');
    throw new FamilyError('DRIVE_RETRY');
  }
  async exchange({code,verifier,redirectUri}){
    ensure(this.clientId&&this.clientSecret,'DRIVE_NOT_CONFIGURED');
    const form=new URLSearchParams({client_id:this.clientId,client_secret:this.clientSecret,code,code_verifier:verifier,redirect_uri:redirectUri,grant_type:'authorization_code'});
    const r=await this.request('https://oauth2.googleapis.com/token',{method:'POST',body:form});
    this.check(r);const j=await this.json(r);
    ensure(typeof j.refresh_token==='string'&&j.refresh_token.length>0&&j.refresh_token.length<=8192&&
      typeof j.scope==='string'&&j.scope.trim()==='https://www.googleapis.com/auth/drive.file','DRIVE_CONSENT_REQUIRED');
    return j.refresh_token;
  }
  async revoke(refreshToken){
    const r=await this.request('https://oauth2.googleapis.com/revoke',{method:'POST',body:new URLSearchParams({token:refreshToken})},'revoke');
    if(r.status===200)return;
    if(r.status===400){const j=await this.json(r);if(j.error==='invalid_token')return;}
    this.check(r);
  }
  async refresh(refreshToken){
    ensure(this.clientId&&this.clientSecret,'DRIVE_NOT_CONFIGURED');
    const form=new URLSearchParams({client_id:this.clientId,client_secret:this.clientSecret,refresh_token:refreshToken,grant_type:'refresh_token'});
    const r=await this.request('https://oauth2.googleapis.com/token',{method:'POST',body:form});
    if(r.status===400){const j=await this.json(r);if(j.error==='invalid_grant')throw new FamilyError('DRIVE_CONSENT_REQUIRED');}
    this.check(r);const j=await this.json(r);
    ensure(typeof j.access_token==='string'&&j.access_token.length>0,'DRIVE_RETRY');
    if(j.scope!==undefined){
      const scopes=typeof j.scope==='string'?j.scope.split(/\s+/).filter(Boolean):[];
      ensure(scopes.includes('https://www.googleapis.com/auth/drive.file')&&scopes.every(s=>['https://www.googleapis.com/auth/drive.file','openid','email','profile','https://www.googleapis.com/auth/userinfo.email','https://www.googleapis.com/auth/userinfo.profile'].includes(s)),'DRIVE_CONSENT_REQUIRED');
    }
    return j.access_token;
  }
  api(token,p,options={}){
    return this.request(ROOT+p,{...options,headers:{...options.headers,Authorization:'Bearer '+token}});
  }
  async accountIdentity(token){
    const r=await this.api(token,'/drive/v3/about?fields=user(permissionId,me)');
    this.check(r);const j=await this.json(r);
    ensure(j.user?.me===true&&typeof j.user.permissionId==='string'&&j.user.permissionId.length>0&&j.user.permissionId.length<=256,'DRIVE_CONSENT_REQUIRED');
    return j.user.permissionId;
  }
  async verifyFolder(token,folder){
    const r=await this.api(token,path(folder)+'?fields=id,mimeType,trashed,ownedByMe');
    this.check(r);const j=await this.json(r);
    ensure(j.id===folder&&j.mimeType==='application/vnd.google-apps.folder'&&j.trashed===false&&j.ownedByMe===true,'DRIVE_FOLDER_UNAVAILABLE');
  }
  async generateId(token){
    const r=await this.api(token,'/drive/v3/files/generateIds?count=1&space=drive');
    this.check(r);const j=await this.json(r);ensure(driveId(j.ids?.[0]),'DRIVE_RETRY');return j.ids[0];
  }
  async createFolder(token){
    const fileId=await this.generateId(token);
    const r=await this.api(token,'/drive/v3/files?fields=id,mimeType',{method:'POST',
      headers:{'Content-Type':'application/json'},body:JSON.stringify({id:fileId,name:this.folderName,mimeType:'application/vnd.google-apps.folder'})});
    this.check(r);const j=await this.json(r);ensure(j.id===fileId&&j.mimeType==='application/vnd.google-apps.folder','DRIVE_RETRY');return fileId;
  }
  async metadata(token,fileId){
    const r=await this.api(token,path(fileId)+'?fields='+FIELDS);
    if(r.status===404)return null;
    this.check(r);return this.json(r);
  }
  verify(meta,file){
    ensure(meta&&meta.id===file.drive_id&&meta.trashed===false&&meta.parents?.length===1&&meta.parents[0]===file.folder_id&&
      meta.appProperties?.bbBinding===file.binding&&String(meta.size)===String(file.bytes)&&(meta.sha256Checksum===undefined||meta.sha256Checksum===file.sha),
      'DRIVE_INTEGRITY');
  }
  async verifyUploaded(token,meta,file){
    this.verify(meta,file);
    // Drive can omit the optional SHA-256 field. Never mark ready based on
    // metadata alone in that case: read back and hash the actual binary.
    if(meta.sha256Checksum===undefined)await this.readVerifiedBytes(token,file);
  }
  // Conservative bound includes refresh, generated ID, metadata, session
  // initiation, chunks, optional readback and extra conflict verification.
  uploadRequestBound(bytes,{newFile=true}={}){
    ensure(Number.isSafeInteger(bytes)&&bytes>0&&bytes<=LIMITS.fileBytes,'DRIVE_INTEGRITY');
    return Math.ceil(bytes/this.chunkBytes)+(newFile?6:5);
  }
  async preflightUpload(bytes,options){
    const count=this.uploadRequestBound(bytes,options);
    await this.budget?.checkCapacity?.(count);
  }
  async upload(token,file,data){
    ensure(data instanceof Uint8Array&&data.length===file.bytes&&data.length>0&&data.length<=LIMITS.fileBytes&&hash(data)===file.sha,'DRIVE_INTEGRITY');
    let meta=await this.metadata(token,file.drive_id);
    if(meta){await this.verifyUploaded(token,meta,file);return;}
    const r=await this.api(token,'/upload/drive/v3/files?uploadType=resumable&fields='+FIELDS,{method:'POST',
      headers:{'Content-Type':'application/json','X-Upload-Content-Type':'application/octet-stream','X-Upload-Content-Length':String(data.length)},
      body:JSON.stringify({id:file.drive_id,name:file.binding+'.bin',parents:[file.folder_id],
        mimeType:'application/octet-stream',appProperties:{bbBinding:file.binding}})});
    if(r.status===409){meta=await this.metadata(token,file.drive_id);if(meta){await this.verifyUploaded(token,meta,file);return;}throw new FamilyError('DRIVE_RETRY');}
    this.check(r);
    // Session URI is a credential: never persist it, return it or follow redirects.
    let u;try{u=new URL(r.headers.get('Location'));}catch{throw new FamilyError('DRIVE_RETRY');}
    ensure(u.origin===ROOT&&u.pathname==='/upload/drive/v3/files'&&u.searchParams.get('uploadType')==='resumable'&&
      !!u.searchParams.get('upload_id')&&!u.username&&!u.password&&!u.hash,'DRIVE_RETRY');
    for(let start=0;start<data.length;start+=this.chunkBytes){
      const end=Math.min(start+this.chunkBytes,data.length),final=end===data.length;
      const response=await this.request(u.href,{method:'PUT',headers:{'Content-Type':'application/octet-stream',
        'Content-Range':'bytes '+start+'-'+(end-1)+'/'+data.length},body:data.subarray(start,end)});
      if(!final){ensure(response.status===308&&response.headers.get('Range')==='bytes=0-'+(end-1),'DRIVE_RETRY');}
      else{this.check(response);await this.verifyUploaded(token,await this.json(response),file);}
    }
  }
  async download(token,file){
    const meta=await this.metadata(token,file.drive_id);
    if(!meta)throw new FamilyError('DRIVE_NOT_FOUND');
    this.verify(meta,file);
    return this.readVerifiedBytes(token,file);
  }
  async readVerifiedBytes(token,file){
    const r=await this.api(token,path(file.drive_id)+'?alt=media');this.check(r);
    ensure(r.body,'DRIVE_RETRY');const reader=r.body.getReader(),chunks=[];let total=0;
    try{while(true){const {done,value}=await reader.read();if(done)break;total+=value.length;ensure(total<=file.bytes,'DRIVE_INTEGRITY');chunks.push(value);}}
    catch(e){await reader.cancel().catch(()=>{});throw e?.code?e:new FamilyError('DRIVE_RETRY');}
    const data=Buffer.concat(chunks,total);ensure(total===file.bytes&&hash(data)===file.sha,'DRIVE_INTEGRITY');return data;
  }
}
