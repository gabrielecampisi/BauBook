import { FamilyError, ensure, isId, hash } from './security.mjs';
import { FamilyService } from './family-service.mjs';
import { IdentityService } from './identity.mjs';
import { SyncService } from './sync-service.mjs';

const FAMILY_MUTATIONS = new Set(['revokeMember','shareAnimal','unshareAnimal','grant','revokeGrant']);
const TRANSFERS = new Set(['begin','putChunk','commit','readChunk','acknowledge','status','changes']);

/** All policy mutations and transfer requests must enter this one private gateway.
 * Never expose its D1 service or transfer engine via a separate RPC. */
export class FamilyGateway {
  #queue=Promise.resolve();
  constructor(db,engine,{verifier,providers=[],now=Date.now,rateLimit}={}) {
    this.identity=new IdentityService(db,{verifier,now});
    this.family=new FamilyService(db,{now});
    this.sync=new SyncService(db,{now});
    this.engine=engine;this.providers=providers;this.now=now;this.rateLimit=rateLimit;
  }
  dispatch(request) {
    const task=this.#queue.then(()=>this.#dispatch(request));
    this.#queue=task.catch(()=>{});return task;
  }
  async #reconcile(familyId) {
    const policy=await this.family.transferPolicy(familyId);
    // Compare the durable state, not a volatile cache. Reconcile on restart too.
    const config={active:policy.active,members:policy.members};
    if(JSON.stringify(this.engine.core.family(familyId))!==JSON.stringify(config))
      await this.engine.configureFamily(familyId,config);
    return policy;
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
    const actor=await this.identity.authenticate(session);
    if(action==='logout'){await this.identity.logout(session);return;}
    const f=p.familyId;
    if(action==='createFamily')return this.family.createFamily(actor,p.entitlementId);
    if(action==='acceptInvite')return this.family.acceptInvite(actor,p.token);
    ensure(isId(f),'INVALID_ID');
    if(action==='syncManifest')return this.sync.manifest(actor,p);
    if(action==='syncSnapshot')return this.sync.snapshot(actor,p);
    if(action==='syncPull')return this.sync.pull(actor,p);
    if(action==='syncPush')return this.sync.push(actor,p);
    if(action==='syncPreview')return this.sync.preview(actor,p);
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
      const policy=await this.#reconcile(f);
      ensure(policy.active&&policy.validUntil>this.now()&&policy.members.some(m=>m.id===actor),'FORBIDDEN');
      try{return await this.engine.invoke({family:f,user:actor},action,p);}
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
