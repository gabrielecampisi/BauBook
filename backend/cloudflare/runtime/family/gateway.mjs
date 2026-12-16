import { FamilyError, ensure, isId, hash } from './security.mjs';
import { FamilyService } from './family-service.mjs';
import { IdentityService } from './identity.mjs';
import { SyncService } from './sync-service.mjs';
import { DeviceService } from './devices.mjs';
import { AttachmentBindingService } from './attachment-binding.mjs';
import { FamilyDriveService } from './drive-service.mjs';
import { DriveOAuthFlow } from './drive-oauth.mjs';

const FAMILY_MUTATIONS = new Set(['revokeMember','shareAnimal','unshareAnimal','grant','revokeGrant']);
const TRANSFERS = new Set(['begin','putChunk','commit','readChunk','acknowledge','status','changes','quota']);

/** All policy mutations and transfer requests must enter this one private gateway.
 * Never expose its D1 service or transfer engine via a separate RPC. */
export class FamilyGateway {
  #queue=Promise.resolve();
  constructor(db,engine,{verifier,providers=[],now=Date.now,rateLimit,requireDeviceRegistration=false,deviceTransfers=false,boundAttachments=false,driveOptions}={}) {
    this.identity=new IdentityService(db,{verifier,now});
    this.family=new FamilyService(db,{now});
    this.sync=new SyncService(db,{now});
    this.devices=new DeviceService(db,{now});
    this.requireDeviceRegistration=requireDeviceRegistration;
    this.deviceTransfers=deviceTransfers;
    this.boundAttachments=boundAttachments;
    this.attachments=new AttachmentBindingService(db,this.sync);
    if(boundAttachments&&!deviceTransfers)throw new Error('Bound attachments require device sessions');
    this.db=db;
    if(driveOptions){
      ensure(requireDeviceRegistration&&deviceTransfers&&boundAttachments,'DRIVE_NOT_CONFIGURED');
      this.drive=new FamilyDriveService(db,this.sync,{...driveOptions,now});
      this.driveOAuth=new DriveOAuthFlow(db,this.drive,{...driveOptions,now});
    }
    this.engine=engine;this.providers=providers;this.now=now;this.rateLimit=rateLimit;
  }
  dispatch(request) {
    const task=this.#queue.then(()=>this.#dispatch(request));
    this.#queue=task.catch(()=>{});return task;
  }
  async #reconcile(familyId) {
    const policy=await this.family.transferPolicy(familyId,{deviceMode:this.deviceTransfers});
    // Compare the durable state, not a volatile cache. Reconcile on restart too.
    const config={active:policy.active,members:policy.members,...(this.deviceTransfers?{deviceMode:true}:{})};
    if(JSON.stringify(this.engine.core.family(familyId))!==JSON.stringify(config))
      await this.engine.configureFamily(familyId,config);
    return policy;
  }
  #hasTemporary(family,binding){
    return this.engine.core.activeBindings(family).some(t=>t.binding.scopeId===binding.scopeId&&t.binding.recordKey===binding.recordKey&&t.binding.revision===binding.revision);
  }
  async #dispatch({action,session,source,payload:p={}}) {
    if(action==='challenge'||action==='complete') {
      ensure(this.providers.includes(p.provider),'AUTH_NOT_CONFIGURED');
      await this.rateLimit?.(source,action);
      if(action==='challenge') {
        await this.identity.pruneExpired();
        return this.identity.challenge(p.provider);
      }
      return this.identity.complete({provider:p.provider,nonce:p.nonce,idToken:p.idToken});
    }
    if(action==='driveCallback'){
      ensure(this.driveOAuth,'UNKNOWN_ACTION');
      await this.rateLimit?.(source,action);
      return this.driveOAuth.callback(p);
    }
    if(action==='sessionInfo')return this.identity.sessionInfo(session);
    const actor=await this.identity.authenticate(session);
    if(action==='logout'){await this.identity.logout(session);return;}
    if(action==='registerDevice')return this.devices.register(actor,session,p);
    if(action==='heartbeatDevice')return this.devices.heartbeat(actor,session,p);
    if(action==='listDevices')return this.devices.list(actor,p);
    if(action==='unlinkDevice'){
      const result=await this.devices.unlink(actor,p);
      if(this.deviceTransfers){
        const rows=(await this.db.prepare('SELECT family_id FROM bb_members WHERE account_id=? ORDER BY family_id').bind(actor).run()).results;
        for(const row of rows)await this.#reconcile(row.family_id);
      }
      return result;
    }
    const f=p.familyId;
    if(action==='createFamily')return this.family.createFamily(actor,p.entitlementId);
    if(action==='acceptInvite')return this.family.acceptInvite(actor,p.token);
    ensure(isId(f),'INVALID_ID');
    if(this.requireDeviceRegistration&&action.startsWith('sync')){const linked=await this.devices.linked(actor,session);ensure(linked&&!linked.revoked,'FORBIDDEN');}
    if(action.startsWith('drive')){
      ensure(this.drive,'UNKNOWN_ACTION');
      const linked=await this.devices.linked(actor,session);
      ensure(linked&&!linked.revoked,'FORBIDDEN');
      if(['driveStart','driveFinish','driveUpload','driveDownload','driveDisconnect'].includes(action))await this.rateLimit?.(source,action);
      switch(action){
        case 'driveStatus':return this.drive.status(actor,f);
        case 'driveStart':return this.driveOAuth.start(actor,session,linked.device_id,f);
        case 'driveFinish':return this.driveOAuth.finish(actor,session,linked.device_id,f,p.state);
        case 'driveDisconnect':return this.drive.disconnect(actor,f,{revoke:true});
        case 'driveLocate':return this.drive.locate(actor,p);
        case 'driveUpload':{
          const binding=await this.attachments.begin(actor,{...p,id:'drive-binding'});
          ensure(!this.#hasTemporary(f,binding),'DRIVE_TRANSPORT_CONFLICT');
          return this.drive.upload(actor,p,p.data);
        }
        case 'driveDownload':return this.drive.download(actor,p);
        default:throw new FamilyError('UNKNOWN_ACTION');
      }
    }
    if(action==='syncManifest')return this.sync.manifest(actor,p);
    if(action==='syncSnapshot')return this.sync.snapshot(actor,p);
    if(action==='syncPull')return this.sync.pull(actor,p);
    if(action==='syncPush'){const linked=await this.devices.linked(actor,session);ensure(!linked||!linked.revoked&&linked.device_id===p.deviceId,'FORBIDDEN');return this.sync.push(actor,p);}
    if(action==='syncPreview'){const linked=await this.devices.linked(actor,session);ensure(!linked||!linked.revoked&&linked.device_id===p.deviceId,'FORBIDDEN');return this.sync.preview(actor,p);}
    if(action==='syncPublish')return this.sync.publish(actor,p);
    if(action==='syncAudit')return this.sync.audit(actor,p);
    if(action==='familyView')return this.family.familyView(actor,f);
    if(action==='createInvite')return this.family.createInvite(actor,f,p.role);
    if(action==='revokeInvite')return this.family.revokeInvite(actor,f,p.token);
    if(FAMILY_MUTATIONS.has(action)) {
      await this.family.owner(f,actor);
      // Reconcile before mutation, too: a prior failed revocation must be applied
      // before a new grant can make a former recipient eligible again.
      await this.#reconcile(f);
      switch(action){
        case 'revokeMember':await this.family.revokeMember(actor,f,p.target);break;
        case 'shareAnimal':await this.family.shareAnimal(actor,f,p.animal);break;
        case 'unshareAnimal':await this.family.unshareAnimal(actor,f,p.animal);break;
        case 'grant':await this.family.grant(actor,f,p.animal,p.target,p.permission);break;
        case 'revokeGrant':await this.family.revokeGrant(actor,f,p.animal,p.target);break;
      }
      await this.#reconcile(f);return;
    }
    if(TRANSFERS.has(action)) {
      // Fresh entitlement and membership check AND fresh grants for every chunk.
      // The serialized gateway prevents a policy mutation during the operation.
      await this.family.member(f,actor);
      if(action==='quota')await this.family.owner(f,actor);
      let device;
      if(this.deviceTransfers){const linked=await this.devices.linked(actor,session);ensure(linked&&!linked.revoked,'FORBIDDEN');device=linked.device_id;}
      const policy=await this.#reconcile(f);
      ensure(policy.active&&policy.validUntil>this.now()&&policy.members.some(m=>m.id===actor),'FORBIDDEN');
      let binding;
      if(this.boundAttachments){
        const active=this.engine.core.activeBindings(f);
        const valid=await this.attachments.current(f,active);
        const stale=active.filter(r=>!valid.has(r.id)).map(r=>r.id);
        if(stale.length)await this.engine.pruneBindings(f,stale);
        if(action==='begin'){
          binding=await this.attachments.begin(actor,p);
          if(this.drive){
            const route=await this.drive.locate(actor,p);
            ensure(route.mode!=='drive'||route.state==='missing','DRIVE_TRANSPORT_CONFLICT');
          }
        }
        else if(!['changes','quota'].includes(action)){
          const t=this.engine.core.get('SELECT * FROM transfers WHERE family=? AND id=?',f,p.id);
          const b=t&&this.engine.core.bindingFor(f,p.id);
          ensure(b&&(await this.attachments.current(f,[{id:p.id,animal:t.animal,bytes:t.bytes,sha:t.sha,binding:b}])).has(p.id),'FORBIDDEN');
        }
      } else if(action==='begin'){
        ensure(p.attachmentId===undefined&&p.attachmentRevision===undefined&&p.scopeId===undefined&&p.accessId===undefined,'INVALID_REQUEST');
      }
      try{
        const result=await this.engine.invoke({family:f,user:actor,device,binding},action,p);
        if(this.boundAttachments&&action==='changes'){
          const valid=await this.attachments.current(f,result.changes.filter(r=>r.binding));
          return {...result,changes:result.changes.filter(r=>valid.has(r.id))};
        }
        return result;
      }
      catch(error){if(error?.code==='NOT_FOUND')throw new FamilyError('FORBIDDEN');throw error;}
    }
    throw new FamilyError('UNKNOWN_ACTION');
  }
}

/** Small durable fixed-window throttle; raw network addresses are never stored.
 * This limits D1/JWKS work, not incoming Worker/DO requests or aggregate free-tier use. */
export function createAuthThrottle(storage,{now=Date.now}={}) {
  const sql=storage.sql;
  sql.exec('CREATE TABLE IF NOT EXISTS auth_windows(bucket INTEGER NOT NULL, scope TEXT NOT NULL, n INTEGER NOT NULL, PRIMARY KEY(bucket,scope))');
  return (source,action)=>storage.transactionSync(()=>{
    ensure(typeof source==='string'&&source.length>0&&source.length<=128,'UNAUTHENTICATED');
    const bucket=Math.floor(now()/60_000), scopes=[['global:'+action,120],['source:'+hash(source)+':'+action,12]];
    sql.exec('DELETE FROM auth_windows WHERE bucket<?',bucket);
    for(const [scope,limit] of scopes) {
      const n=sql.exec('SELECT n FROM auth_windows WHERE bucket=? AND scope=?',bucket,scope).toArray()[0]?.n??0;
      ensure(n<limit,'RATE_LIMITED');
    }
    for(const [scope] of scopes)sql.exec('INSERT INTO auth_windows VALUES(?,?,1) ON CONFLICT(bucket,scope) DO UPDATE SET n=n+1',bucket,scope);
  });
}

export function createDriveBudget(storage,{now=Date.now,maxPerDay=1000,reserveForRevocation=0}={}){
  ensure(Number.isSafeInteger(maxPerDay)&&maxPerDay>0&&maxPerDay<=10000&&Number.isSafeInteger(reserveForRevocation)&&reserveForRevocation>=0&&reserveForRevocation<maxPerDay,'DRIVE_NOT_CONFIGURED');
  const sql=storage.sql;
  sql.exec('CREATE TABLE IF NOT EXISTS drive_budget(day INTEGER PRIMARY KEY,n INTEGER NOT NULL)');
  let lastDay;
  const dayNow=()=>Math.floor(now()/86400000);
  const ceiling=kind=>kind==='revoke'?maxPerDay:maxPerDay-reserveForRevocation;
  const budget=(kind='normal')=>storage.transactionSync(()=>{
    const day=dayNow();
    if(day!==lastDay)sql.exec('DELETE FROM drive_budget WHERE day<?',day);
    // Atomic conditional increment, no read then write for every remote request.
    const result=sql.exec('INSERT INTO drive_budget VALUES(?,1) ON CONFLICT(day) DO UPDATE SET n=n+1 WHERE n<? RETURNING n',day,ceiling(kind)).toArray();
    ensure(result.length===1,'DRIVE_BUDGET');
    lastDay=day;
  });
  budget.checkCapacity=count=>{
    ensure(Number.isSafeInteger(count)&&count>0,'DRIVE_NOT_CONFIGURED');
    const used=sql.exec('SELECT n FROM drive_budget WHERE day=?',dayNow()).toArray()[0]?.n??0;
    ensure(count<=ceiling('normal')-used,'DRIVE_BUDGET');
  };
  return budget;
}
