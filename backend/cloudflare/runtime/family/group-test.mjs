// F4.3: staging-only group operations. No purchase/provisioning API.
import {FamilyService} from './family-service.mjs';
import {DeviceService} from './devices.mjs';
import {ensure,hash,isSecret} from './security.mjs';
import {SharingTestService,SHARING_TEST_ROUTES} from './sharing-test.mjs';
const opaque=v=>typeof v==='string'&&/^[a-f0-9]{32}$/.test(v);
export const groupTestEntitlementId=account=>hash('baubook-family-f43-test:'+account).slice(0,32);
export const GROUP_TEST_ROUTES=Object.freeze({
  'groups/list':[], 'groups/create':[], 'groups/invite':['familyId','role'],
  'groups/join':['token'], 'groups/revoke-invite':['familyId','token'], 'groups/revoke-invite-id':['familyId','inviteId'],
  'groups/remove':['familyId','target'], 'groups/device-register':['deviceId'],
  'groups/devices':['after'], 'groups/device-unlink':['deviceId'],
  ...SHARING_TEST_ROUTES,
});
export class GroupTestService {
  #queue=Promise.resolve();
  constructor(db,identity,{now=Date.now,enableSharing=false}={}){this.db=db;this.identity=identity;this.now=now;this.family=new FamilyService(db,{now});this.devices=new DeviceService(db,{now});this.sharing=enableSharing?new SharingTestService(db,this.family,this.devices,{now}):null;}
  stmt(sql,...args){return this.db.prepare(sql).bind(...args);}
  isTestFamily(row){return row&&row.entitlement_id===groupTestEntitlementId(row.owner_id);}
  async scope(family){ensure(opaque(family),'INVALID_ID');const row=await this.stmt('SELECT owner_id,entitlement_id FROM bb_families WHERE id=?',family).first();ensure(this.isTestFamily(row),'FORBIDDEN');}
  async memberships(actor){
    const rows=(await this.stmt(`SELECT f.id,f.owner_id,f.entitlement_id,m.role FROM bb_members m JOIN bb_families f ON f.id=m.family_id JOIN bb_entitlements e ON e.id=f.entitlement_id AND e.owner_id=f.owner_id WHERE m.account_id=? AND e.state='active' AND e.valid_until>? ORDER BY f.id`,actor,this.now()).run()).results;
    return rows.filter(r=>this.isTestFamily(r));
  }
  async list(actor){
    const entitlement=await this.stmt("SELECT valid_until FROM bb_entitlements WHERE id=? AND owner_id=? AND state='active' AND valid_until>?",groupTestEntitlementId(actor),actor,this.now()).first();
    const memberships=await this.memberships(actor),families=[];
    for(const f of memberships){
      const view=await this.family.familyView(actor,f.id);
      const pending=view.role==='owner'?(await this.stmt(`SELECT i.token_hash inviteId,i.role,i.expires_at expiresAt FROM bb_invites i JOIN bb_families f ON f.id=i.family_id JOIN bb_entitlements e ON e.id=f.entitlement_id AND e.owner_id=f.owner_id WHERE i.family_id=? AND f.owner_id=? AND i.revoked=0 AND i.consumed_by IS NULL AND i.expires_at>? AND e.state='active' AND e.valid_until>? ORDER BY i.created_at,i.token_hash LIMIT 100`,f.id,actor,this.now(),this.now()).run()).results:[];
      families.push({familyId:f.id,role:view.role,members:view.members.map(m=>({accountId:m.account_id,role:m.role})),pendingInvites:pending});
    }
    return {families,canCreate:!!entitlement&&!families.some(f=>f.role==='owner'),testEntitled:!!entitlement};
  }
  dispatch(action,p,session){const task=this.#queue.then(()=>this.#dispatch(action,p,session));this.#queue=task.catch(()=>{});return task;}
  async #dispatch(action,p,session){
    ensure(Object.hasOwn(GROUP_TEST_ROUTES,action),'INVALID_REQUEST');
    const keys=GROUP_TEST_ROUTES[action];ensure(p&&Object.keys(p).length===keys.length&&keys.every(k=>Object.hasOwn(p,k)),'INVALID_REQUEST');
    const actor=await this.identity.authenticate(session);ensure(opaque(actor),'UNAUTHENTICATED');
    if(action==='groups/list')return this.list(actor);
    if(action==='groups/create')return this.family.createFamily(actor,groupTestEntitlementId(actor));
    if(action==='groups/join'){
      ensure(isSecret(p.token),'INVALID_INVITE');
      const invite=await this.stmt('SELECT f.owner_id,f.entitlement_id FROM bb_invites i JOIN bb_families f ON f.id=i.family_id WHERE i.token_hash=?',hash(p.token)).first();
      ensure(this.isTestFamily(invite),'INVALID_INVITE');return this.family.acceptInvite(actor,p.token);
    }
    if(action.startsWith('groups/device')){
      ensure((await this.memberships(actor)).length>0,'ENTITLEMENT_REQUIRED');
      if(action==='groups/device-register')return this.devices.register(actor,session,p);
      if(action==='groups/devices')return this.devices.list(actor,p);
      if(action==='groups/device-unlink'){
        const linked=await this.devices.linked(actor,session);ensure(linked&&!linked.revoked&&linked.device_id!==p.deviceId,'FORBIDDEN');
        return this.devices.unlink(actor,p);
      }
    }
    await this.scope(p.familyId);
    if(Object.hasOwn(SHARING_TEST_ROUTES,action)){ensure(this.sharing,'AUTH_NOT_CONFIGURED');return this.sharing.dispatch(actor,action,p,session);}
    if(action==='groups/invite'){
      await this.family.owner(p.familyId,actor);
      const view=await this.family.familyView(actor,p.familyId);ensure(view.members.length<6,'FAMILY_FULL');
      const pending=await this.stmt('SELECT count(*) n FROM bb_invites WHERE family_id=? AND revoked=0 AND consumed_by IS NULL AND expires_at>?',p.familyId,this.now()).first();
      ensure(pending.n<12,'RATE_LIMITED');return this.family.createInvite(actor,p.familyId,p.role);
    }
    if(action==='groups/revoke-invite-id'){
      ensure(typeof p.inviteId==='string'&&/^[a-f0-9]{64}$/.test(p.inviteId),'INVALID_INVITE');
      await this.family.owner(p.familyId,actor);
      await this.stmt(`UPDATE bb_invites SET revoked=1 WHERE family_id=? AND token_hash=? AND consumed_by IS NULL AND EXISTS(SELECT 1 FROM bb_families f JOIN bb_entitlements e ON e.id=f.entitlement_id AND e.owner_id=f.owner_id WHERE f.id=? AND f.owner_id=? AND e.state='active' AND e.valid_until>?)`,p.familyId,p.inviteId,p.familyId,actor,this.now()).run();return {};
    }
    if(action==='groups/revoke-invite'){await this.family.revokeInvite(actor,p.familyId,p.token);return {};}
    if(action==='groups/remove'){ensure(opaque(p.target),'INVALID_ID');await this.family.revokeMember(actor,p.familyId,p.target);return {};}
    throw new Error('Unreachable group operation');
  }
}
