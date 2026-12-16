import {ensure,id,hash,FamilyError} from './security.mjs';
import {driveId} from './drive-provider.mjs';
import {AttachmentBindingService} from './attachment-binding.mjs';
import {LIMITS} from '../transfer-core.mjs';

// Internal only; callers must supply authenticated actor from server session.
// A future serialized gateway must also enforce registered devices and rate budget.
export class FamilyDriveService {
  constructor(db,sync,{provider,vault,now=Date.now}){
    this.db=db;this.sync=sync;this.family=sync.family;this.provider=provider;this.vault=vault;this.now=now;
    this.bindings=new AttachmentBindingService(db,sync);
  }
  stmt(sql,...args){return this.db.prepare(sql).bind(...args);}
  row(family){return this.stmt('SELECT * FROM bb_drive_connections WHERE family_id=?',family).first();}
  async status(actor,family){
    await this.family.member(family,actor);
    const r=await this.row(family);
    return {mode:r?.credential&&r.disabled_at===null?'drive':'temporary'};
  }
  // Trusted callback ONLY, after verifying OAuth state, consent, redirect and
  // offline credential ownership. No public route, no client-supplied folder.
  async connectVerified(actor,family,refreshToken){
    await this.family.owner(family,actor);
    const previous=await this.row(family);
    const access=await this.provider.refresh(refreshToken);
    const identity=this.provider.accountIdentity?hash(JSON.stringify([family,await this.provider.accountIdentity(access)])):null;
    if(previous){
      ensure(previous.drive_identity&&identity&&previous.drive_identity===identity,'DRIVE_ACCOUNT_MISMATCH');
      await this.provider.verifyFolder(access,previous.folder_id);
      await this.family.owner(family,actor);
      const credential=this.vault.seal(refreshToken,family,actor,previous.generation);
      await this.db.batch([
        this.stmt('UPDATE bb_drive_connections SET credential=?,disabled_at=NULL WHERE family_id=? AND owner_id=? AND generation=?',credential,family,actor,previous.generation),
        this.stmt("UPDATE bb_families SET storage_mode='drive' WHERE id=? AND owner_id=?",family,actor)
      ]);
      return {mode:'drive'};
    }
    const generation=id(),credential=this.vault.seal(refreshToken,family,actor,generation);
    const folder=await this.provider.createFolder(access);
    ensure(driveId(folder),'DRIVE_RETRY');
    await this.family.owner(family,actor);
    const changes=await this.db.batch([
      this.stmt('INSERT INTO bb_drive_connections(family_id,owner_id,generation,folder_id,credential,created_at,drive_identity) VALUES(?,?,?,?,?,?,?) ON CONFLICT(family_id) DO NOTHING',family,actor,generation,folder,credential,this.now(),identity),
      this.stmt("UPDATE bb_families SET storage_mode='drive' WHERE id=? AND owner_id=? AND EXISTS(SELECT 1 FROM bb_drive_connections WHERE family_id=? AND generation=?)",family,actor,family,generation)
    ]);
    ensure(changes[0].meta.changes===1,'DRIVE_ALREADY_CONFIGURED');
    return {mode:'drive'};
  }
  async disconnect(actor,family,{revoke=false}={}){
    await this.family.owner(family,actor);
    const prior=await this.row(family);
    await this.db.batch([
      this.stmt('DELETE FROM bb_drive_oauth WHERE family_id=?',family),
      this.stmt('UPDATE bb_drive_connections SET credential=NULL,disabled_at=? WHERE family_id=? AND owner_id=? AND disabled_at IS NULL',this.now(),family,actor),
      this.stmt("UPDATE bb_families SET storage_mode='temporary' WHERE id=? AND owner_id=?",family,actor)
    ]);
    if(revoke){
      let revokedAtGoogle=false;
      if(prior?.credential)try{
        await this.provider.revoke(this.vault.open(prior.credential,family,actor,prior.generation));revokedAtGoogle=true;
      }catch{/* local disconnect is authoritative; manual Google revocation required */}
      return {mode:'temporary',revokedAtGoogle};
    }
    return {mode:'temporary'};
  }
  async locate(actor,p){
    const binding=await this.bindings.begin(actor,{...p,id:'drive-binding'},{write:false});
    const c=await this.row(p.familyId);
    if(!c?.credential||c.disabled_at!==null)return {mode:'temporary',state:'missing',binding};
    const f=await this.file(c,binding);
    return {mode:'drive',state:f?(f.ready?'ready':'pending'):'missing',binding};
  }
  async authorized(actor,p,write){
    const binding=await this.bindings.begin(actor,{...p,id:'drive-binding'},{write});
    ensure(Number.isSafeInteger(p.bytes)&&p.bytes>0&&p.bytes<=LIMITS.fileBytes&&/^[a-f0-9]{64}$/.test(p.sha),'INVALID_BINDING');
    const c=await this.row(p.familyId);
    ensure(c?.credential&&c.disabled_at===null,'DRIVE_UNAVAILABLE');
    return {binding,c};
  }
  async recheck(actor,p,write,previous){
    const {c}=await this.authorized(actor,p,write);
    ensure(c.generation===previous.generation,'DRIVE_UNAVAILABLE');
  }
  async token(c){return this.provider.refresh(this.vault.open(c.credential,c.family_id,c.owner_id,c.generation));}
  args(c,b){return [c.family_id,c.generation,b.scopeId,b.recordKey,b.revision];}
  file(c,b){return this.stmt('SELECT * FROM bb_drive_files WHERE family_id=? AND generation=? AND scope_id=? AND record_key=? AND revision=?',...this.args(c,b)).first();}
  wire(c,f){return {...f,folder_id:c.folder_id,binding:hash(JSON.stringify([f.family_id,f.generation,f.scope_id,f.record_key,f.revision,f.sha,f.bytes]))};}
  async upload(actor,p,data){
    const {binding:b,c}=await this.authorized(actor,p,true);
    ensure(data instanceof Uint8Array&&data.length===p.bytes&&hash(data)===p.sha,'DRIVE_INTEGRITY');
    let f=await this.file(c,b),token;
    // D1 records the generated ID before any remote write. Retry never uses a
    // client-supplied ID and never creates a second file for the same version.
    if(!f){
      let remoteId;
      try{await this.provider.preflightUpload?.(p.bytes,{newFile:true});token=await this.token(c);remoteId=await this.provider.generateId(token);}
      catch(error){if(['DRIVE_CONSENT_REQUIRED','DRIVE_ACCESS_OR_QUOTA','DRIVE_BUDGET'].includes(error?.code))throw new FamilyError('DRIVE_FALLBACK_ALLOWED');throw error;}
      ensure(driveId(remoteId),'DRIVE_RETRY');
      await this.recheck(actor,p,true,c);
      await this.stmt('INSERT INTO bb_drive_files(family_id,generation,scope_id,record_key,revision,sha,bytes,drive_id) VALUES(?,?,?,?,?,?,?,?) ON CONFLICT(family_id,generation,scope_id,record_key,revision) DO NOTHING',...this.args(c,b),p.sha,p.bytes,remoteId).run();
      f=await this.file(c,b);
    }
    ensure(f&&f.sha===p.sha&&f.bytes===p.bytes,'DRIVE_INTEGRITY');
    if(!f.ready){
      if(!token){await this.provider.preflightUpload?.(p.bytes,{newFile:false});token=await this.token(c);}
      await this.recheck(actor,p,true,c);
      await this.provider.upload(token,this.wire(c,f),data);
      await this.recheck(actor,p,true,c);
      await this.stmt('UPDATE bb_drive_files SET ready=1 WHERE family_id=? AND generation=? AND scope_id=? AND record_key=? AND revision=?',...this.args(c,b)).run();
    }
    await this.recheck(actor,p,true,c);
    return {state:'ready',storage:'drive'};
  }
  async download(actor,p){
    const {binding:b,c}=await this.authorized(actor,p,false);
    const f=await this.file(c,b);
    ensure(f?.ready,'DRIVE_NOT_FOUND');
    ensure(f.sha===p.sha&&f.bytes===p.bytes,'DRIVE_INTEGRITY');
    const token=await this.token(c);
    await this.recheck(actor,p,false,c);
    const data=await this.provider.download(token,this.wire(c,f));
    ensure(data instanceof Uint8Array&&data.length===p.bytes&&hash(data)===p.sha,'DRIVE_INTEGRITY');
    // Revocation or replacement while the remote request is in flight must
    // stop delivery. Bytes previously delivered cannot be recalled.
    await this.recheck(actor,p,false,c);
    return data;
  }
}
