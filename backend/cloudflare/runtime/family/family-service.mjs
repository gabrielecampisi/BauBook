import { FamilyError, ensure, isId, isSecret, secret, hash, id } from './security.mjs';
export const FAMILY_LIMITS=Object.freeze({members:6,inviteMs:48*60*60_000});
// Every mutating SQL expression includes the server-side active entitlement and owner guard.
const OWNER=`SELECT 1 FROM bb_families f JOIN bb_entitlements e ON e.id=f.entitlement_id AND e.owner_id=f.owner_id WHERE f.id=? AND f.owner_id=? AND e.state='active' AND e.valid_until>?`;
const MEMBER=`SELECT m.role FROM bb_members m JOIN bb_families f ON f.id=m.family_id JOIN bb_entitlements e ON e.id=f.entitlement_id AND e.owner_id=f.owner_id WHERE m.family_id=? AND m.account_id=? AND e.state='active' AND e.valid_until>?`;
const ids=(...values)=>ensure(values.every(isId),'INVALID_ID');
const changed=result=>Number(result?.meta?.changes??0)>0;

/** Server-side service only. Account IDs MUST come from authenticated sessions. */
export class FamilyService {
  constructor(db,{now=Date.now}={}) {this.db=db;this.now=now;}
  stmt(sql,...args){return this.db.prepare(sql).bind(...args);}
  async owner(family,actor){ids(family,actor);ensure(await this.stmt(OWNER,family,actor,this.now()).first(),'FORBIDDEN');}
  async member(family,actor){ids(family,actor);const row=await this.stmt(MEMBER,family,actor,this.now()).first();ensure(row,'FORBIDDEN');return row.role;}
  /** Only the trusted store-verification component may use this method. No client route. */
  async recordVerifiedEntitlement({entitlementId,ownerId,validUntil,state}){
    ids(entitlementId,ownerId);ensure(Number.isSafeInteger(validUntil)&&validUntil>=0&&['active','revoked'].includes(state),'INVALID_ENTITLEMENT');
    const result=await this.stmt(`INSERT INTO bb_entitlements VALUES(?,?,?,?) ON CONFLICT(id) DO UPDATE SET valid_until=excluded.valid_until,state=excluded.state WHERE bb_entitlements.owner_id=excluded.owner_id`,entitlementId,ownerId,validUntil,state).run();
    ensure(changed(result),'ENTITLEMENT_OWNER_MISMATCH');
  }
  async createFamily(actor,entitlementId){
    ids(actor,entitlementId);const family=id(),now=this.now();
    await this.db.batch([
      this.stmt(`INSERT INTO bb_families(id,owner_id,entitlement_id,created_at) SELECT ?,?,?,? WHERE EXISTS(SELECT 1 FROM bb_entitlements WHERE id=? AND owner_id=? AND state='active' AND valid_until>?) ON CONFLICT(entitlement_id) DO NOTHING`,family,actor,entitlementId,now,entitlementId,actor,now),
      this.stmt(`INSERT INTO bb_members(family_id,account_id,role,joined_at) SELECT id,owner_id,'owner',? FROM bb_families WHERE id=? AND owner_id=?`,now,family,actor),
    ]);
    const row=await this.stmt(`SELECT f.id FROM bb_families f JOIN bb_entitlements e ON e.id=f.entitlement_id WHERE f.entitlement_id=? AND f.owner_id=? AND e.owner_id=? AND e.state='active' AND e.valid_until>?`,entitlementId,actor,actor,now).first();
    ensure(row,'ENTITLEMENT_REQUIRED');return {familyId:row.id};
  }
  async createInvite(actor,family,role){
    ids(actor,family);ensure(['member','guest'].includes(role),'INVALID_ROLE');
    const token=secret(),now=this.now(),expiresAt=now+FAMILY_LIMITS.inviteMs;
    const result=await this.stmt(`INSERT INTO bb_invites(token_hash,family_id,role,expires_at,created_at) SELECT ?,?,?,?,? WHERE EXISTS(${OWNER})`,hash(token),family,role,expiresAt,now,family,actor,now).run();
    ensure(changed(result),'FORBIDDEN');return {token,expiresAt,role};
  }
  async acceptInvite(actor,token){
    ids(actor);ensure(isSecret(token),'INVALID_INVITE');const digest=hash(token),now=this.now();
    try {
      await this.stmt(`INSERT INTO bb_members(family_id,account_id,role,joined_at,joined_via)
        SELECT i.family_id,?,i.role,?,i.token_hash FROM bb_invites i
        JOIN bb_families f ON f.id=i.family_id JOIN bb_entitlements e ON e.id=f.entitlement_id AND e.owner_id=f.owner_id
        WHERE i.token_hash=? AND i.revoked=0 AND i.consumed_by IS NULL AND i.expires_at>? AND e.state='active' AND e.valid_until>?
        AND NOT EXISTS(SELECT 1 FROM bb_members WHERE family_id=i.family_id AND account_id=?)`,actor,now,digest,now,now,actor).run();
    } catch(error){if(String(error?.message??error).includes('FAMILY_FULL'))throw new FamilyError('FAMILY_FULL');throw error;}
    // Retry with the same identity is idempotent only while that exact membership is still present.
    const joined=await this.stmt(`SELECT m.family_id,m.role FROM bb_invites i JOIN bb_members m ON m.family_id=i.family_id AND m.account_id=i.consumed_by AND m.joined_via=i.token_hash JOIN bb_families f ON f.id=m.family_id JOIN bb_entitlements e ON e.id=f.entitlement_id AND e.owner_id=f.owner_id WHERE i.token_hash=? AND i.consumed_by=? AND e.state='active' AND e.valid_until>?`,digest,actor,now).first();
    ensure(joined,'INVALID_INVITE');return {familyId:joined.family_id,role:joined.role};
  }
  async revokeInvite(actor,family,token){ids(actor,family);ensure(isSecret(token),'INVALID_INVITE');const now=this.now();await this.owner(family,actor);
    await this.stmt(`UPDATE bb_invites SET revoked=1 WHERE token_hash=? AND family_id=? AND consumed_by IS NULL AND EXISTS(${OWNER})`,hash(token),family,family,actor,now).run();}
  async revokeMember(actor,family,target){ids(actor,family,target);ensure(actor!==target,'OWNER_PROTECTED');
    const result=await this.stmt(`DELETE FROM bb_members WHERE family_id=? AND account_id=? AND role<>'owner' AND EXISTS(${OWNER})`,family,target,family,actor,this.now()).run();ensure(changed(result),'FORBIDDEN_OR_NOT_FOUND');}
  async shareAnimal(actor,family,animal){ids(actor,family,animal);const now=this.now();await this.owner(family,actor);
    await this.stmt(`INSERT INTO bb_shared_animals SELECT ?,? WHERE EXISTS(${OWNER}) ON CONFLICT(family_id,animal_id) DO NOTHING`,family,animal,family,actor,now).run();
    // The registry contains only IDs explicitly selected by the owner. F2 will link the data itself.
  }
  async unshareAnimal(actor,family,animal){ids(actor,family,animal);await this.owner(family,actor);
    await this.stmt(`DELETE FROM bb_shared_animals WHERE family_id=? AND animal_id=? AND EXISTS(${OWNER})`,family,animal,family,actor,this.now()).run();}
  async grant(actor,family,animal,target,permission){ids(actor,family,animal,target);ensure(['read','write'].includes(permission),'INVALID_PERMISSION');
    const result=await this.stmt(`INSERT INTO bb_animal_grants SELECT m.family_id,a.animal_id,m.account_id,? FROM bb_members m JOIN bb_shared_animals a ON a.family_id=m.family_id WHERE m.family_id=? AND a.animal_id=? AND m.account_id=? AND m.role IN ('member','guest') AND (m.role='member' OR ?='read') AND EXISTS(${OWNER}) ON CONFLICT(family_id,animal_id,account_id) DO UPDATE SET permission=excluded.permission`,permission,family,animal,target,permission,family,actor,this.now()).run();
    ensure(changed(result),'FORBIDDEN_OR_NOT_FOUND');}
  async revokeGrant(actor,family,animal,target){ids(actor,family,animal,target);await this.owner(family,actor);
    await this.stmt(`DELETE FROM bb_animal_grants WHERE family_id=? AND animal_id=? AND account_id=? AND EXISTS(${OWNER})`,family,animal,target,family,actor,this.now()).run();}
  async permission(actor,family,animal){ids(actor,family,animal);const now=this.now();
    const row=await this.stmt(`SELECT CASE WHEN m.role='owner' THEN 'write' ELSE g.permission END permission FROM bb_members m JOIN bb_shared_animals a ON a.family_id=m.family_id JOIN bb_families f ON f.id=m.family_id JOIN bb_entitlements e ON e.id=f.entitlement_id AND e.owner_id=f.owner_id LEFT JOIN bb_animal_grants g ON g.family_id=m.family_id AND g.animal_id=a.animal_id AND g.account_id=m.account_id WHERE m.family_id=? AND m.account_id=? AND a.animal_id=? AND e.state='active' AND e.valid_until>?`,family,actor,animal,now).first();return row?.permission??null;}
  async familyView(actor,family){ids(actor,family);const now=this.now();
    // One batch uses a consistent D1 transaction. Never send all animal IDs to a non-owner.
    const [member,revision,animals,members]=await this.db.batch([
      this.stmt(MEMBER,family,actor,now),
      this.stmt(`SELECT revision FROM bb_policy_revisions WHERE family_id=? AND EXISTS(${MEMBER})`,family,family,actor,now),
      this.stmt(`SELECT a.animal_id,CASE WHEN m.role='owner' THEN 'write' ELSE g.permission END permission FROM bb_shared_animals a JOIN bb_members m ON m.family_id=a.family_id LEFT JOIN bb_animal_grants g ON g.family_id=a.family_id AND g.animal_id=a.animal_id AND g.account_id=m.account_id WHERE a.family_id=? AND m.account_id=? AND (m.role='owner' OR g.permission IS NOT NULL) AND EXISTS(${MEMBER}) ORDER BY a.animal_id`,family,actor,family,actor,now),
      this.stmt(`SELECT account_id,role FROM bb_members WHERE family_id=? AND EXISTS(${OWNER}) ORDER BY joined_at,account_id`,family,family,actor,now),
    ]);
    ensure(member.results.length===1,'FORBIDDEN');return {familyId:family,role:member.results[0].role,revision:revision.results[0]?.revision??0,animals:animals.results,members:members.results};
  }
  /** Internal snapshot for future integration; never return other members' grants to clients.
   * Must be reconciled atomically/fail-closed with coordinator before exposing transfers. */
  async transferPolicy(family,{deviceMode=false}={}){ids(family);const now=this.now();
    const [status,revision,rows,devices]=await this.db.batch([
      this.stmt(`SELECT e.valid_until, e.state FROM bb_families f JOIN bb_entitlements e ON e.id=f.entitlement_id AND e.owner_id=f.owner_id WHERE f.id=?`,family),
      this.stmt('SELECT revision FROM bb_policy_revisions WHERE family_id=?',family),
      this.stmt(`SELECT m.account_id,m.role,a.animal_id,CASE WHEN m.role='owner' THEN 'write' ELSE g.permission END permission FROM bb_members m LEFT JOIN bb_shared_animals a ON a.family_id=m.family_id ${deviceMode?"AND EXISTS(SELECT 1 FROM bb_sync_scopes s WHERE s.family_id=a.family_id AND s.animal_id=a.animal_id AND s.published=1)":""} LEFT JOIN bb_animal_grants g ON g.family_id=m.family_id AND g.animal_id=a.animal_id AND g.account_id=m.account_id WHERE m.family_id=? ORDER BY m.account_id,a.animal_id`,family),
      ...(deviceMode?[this.stmt(`SELECT d.account_id,d.device_id,d.last_seen FROM bb_devices d JOIN bb_members m ON m.account_id=d.account_id WHERE m.family_id=? AND d.revoked=0 ORDER BY d.account_id,d.device_id`,family)]:[]),
    ]);
    const current=status.results[0];ensure(current,'NOT_FOUND');const members=new Map();
    for(const row of rows.results){if(!members.has(row.account_id))members.set(row.account_id,{id:row.account_id,animals:[]});if(row.animal_id&&row.permission)members.get(row.account_id).animals.push({id:row.animal_id,role:row.permission});}
    if(deviceMode){for(const m of members.values())m.devices=[];for(const d of devices.results)members.get(d.account_id)?.devices.push({id:d.device_id,active:d.last_seen>now-30*86400_000});}
    return {active:current.state==='active'&&current.valid_until>now,validUntil:current.valid_until,revision:revision.results[0]?.revision??0,members:[...members.values()]};
  }
}
