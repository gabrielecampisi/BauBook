// F4.4 isolated, fixed synthetic profiles. No user archive, photos or free text.
import {SyncService} from './sync-service.mjs';
import {ensure,hash} from './security.mjs';
const PETS={dog:{name:'Muffin TEST',type:'dog',birthDate:'2020-01-01'},cat:{name:'Micio TEST',type:'cat',birthDate:'2020-01-01'}};
const COATS=['gold','white','black'];
const petId=(family,pet)=>hash('baubook-f44-demo:'+family+':'+pet).slice(0,32);
const knownPet=pet=>typeof pet==='string'&&Object.hasOwn(PETS,pet);
const keyFor=(family,animal)=>Object.keys(PETS).find(key=>petId(family,key)===animal);
export const SHARING_TEST_ROUTES=Object.freeze({
  'groups/share-list':['familyId'], 'groups/share-audit':['familyId','before'], 'groups/share-create':['familyId','pet'],
  'groups/share-remove':['familyId','pet'], 'groups/share-defaults':['familyId','pet'], 'groups/share-grant':['familyId','pet','target','permission'],
  'groups/share-read':['familyId','pet','scopeId','accessId','after'],
  'groups/share-edit':['familyId','pet','scopeId','accessId','cursor','baseRevision','mutationId','coat'],
});
export class SharingTestService {
  constructor(db,family,devices,{now=Date.now}={}){this.db=db;this.family=family;this.devices=devices;this.now=now;this.sync=new SyncService(db,{now});}
  stmt(sql,...args){return this.db.prepare(sql).bind(...args);}
  async manifest(actor,familyId){const m=await this.sync.manifest(actor,{familyId});return m.animals.filter(a=>keyFor(familyId,a.animal)).map(a=>({...a,pet:keyFor(familyId,a.animal)}));}
  async scope(actor,p){ensure(knownPet(p.pet),'INVALID_REQUEST');const scope=await this.sync.access(actor,p);ensure(scope.animal===petId(p.familyId,p.pet)&&scope.published,'FORBIDDEN');return scope;}
  // One guarded statement assigns current members only. Initial publication
  // never overwrites a grant; a published scope can be reset only explicitly.
  async defaultGrants(actor,familyId,animal,scopeId,{explicit=false}={}){
    const conflict=explicit?"DO UPDATE SET permission=excluded.permission WHERE bb_animal_grants.permission<>excluded.permission":"DO NOTHING";
    await this.stmt(`INSERT INTO bb_animal_grants(family_id,animal_id,account_id,permission)
      SELECT m.family_id,?,m.account_id,CASE WHEN m.role='guest' THEN 'read' ELSE 'write' END
      FROM bb_members m WHERE m.family_id=? AND m.role IN ('member','guest') AND EXISTS(
        SELECT 1 FROM bb_families f JOIN bb_entitlements e ON e.id=f.entitlement_id AND e.owner_id=f.owner_id
        JOIN bb_sync_scopes s ON s.family_id=f.id WHERE f.id=m.family_id AND f.owner_id=? AND e.state='active' AND e.valid_until>? AND s.scope_id=? AND s.animal_id=? AND s.published=?)
      ON CONFLICT(family_id,animal_id,account_id) ${conflict}`,animal,familyId,actor,this.now(),scopeId,animal,explicit?1:0).run();
  }
  async dispatch(actor,action,p,session){
    const linked=await this.devices.linked(actor,session);ensure(linked&&!linked.revoked,'FORBIDDEN');
    const role=await this.family.member(p.familyId,actor);
    if(action==='groups/share-list'){
      const animals=await this.manifest(actor,p.familyId);
      const grants=role==='owner'?(await this.stmt('SELECT animal_id,account_id,permission FROM bb_animal_grants WHERE family_id=?',p.familyId).run()).results:[];
      const members=role==='owner'?(await this.family.familyView(actor,p.familyId)).members.map(m=>({accountId:m.account_id,role:m.role})):[];
      return {members,animals:animals.map(a=>({pet:a.pet,scopeId:a.scopeId,accessId:a.accessId,permission:a.permission,head:a.head,published:a.published,grants:grants.filter(g=>g.animal_id===a.animal).map(g=>({target:g.account_id,permission:g.permission}))}))};
    }
    if(action==='groups/share-audit'){
      const page=await this.sync.audit(actor,{familyId:p.familyId,before:p.before??undefined});
      return {entries:page.entries.filter(e=>keyFor(p.familyId,e.animal)).map(e=>({pet:keyFor(p.familyId,e.animal),actorId:e.actorId,committedAt:e.committedAt,revision:e.revision,action:e.changes[0]?.action,fields:e.changes[0]?.fields??[]})),before:page.before,hasMore:page.hasMore};
    }
    ensure(knownPet(p.pet),'INVALID_REQUEST');const animal=petId(p.familyId,p.pet);
    if(action==='groups/share-create'){
      await this.family.owner(p.familyId,actor);await this.family.shareAnimal(actor,p.familyId,animal);
      let a=(await this.manifest(actor,p.familyId)).find(x=>x.pet===p.pet);ensure(a,'FORBIDDEN');
      if(!a.published){
        const binding={familyId:p.familyId,scopeId:a.scopeId,accessId:0};
        if(a.head===0)await this.sync.push(actor,{...binding,cursor:0,deviceId:linked.device_id,mutationId:hash('init:'+a.scopeId).slice(0,32),changes:[{kind:'profile',recordId:'profile',baseRevision:0,deleted:false,data:{...PETS[p.pet],coat:'gold'}}]});
        a=(await this.manifest(actor,p.familyId)).find(x=>x.pet===p.pet);ensure(a&&a.head===1,'PUBLICATION_CONFLICT');
        await this.defaultGrants(actor,p.familyId,animal,a.scopeId);
        await this.sync.publish(actor,{...binding,expectedHead:1,expectedCount:1});
      }
      return {};
    }
    if(action==='groups/share-remove'){await this.family.unshareAnimal(actor,p.familyId,animal);return {};}
    if(action==='groups/share-defaults'){
      await this.family.owner(p.familyId,actor);
      const a=(await this.manifest(actor,p.familyId)).find(x=>x.pet===p.pet);ensure(a?.published,'FORBIDDEN');
      await this.defaultGrants(actor,p.familyId,animal,a.scopeId,{explicit:true});return {};
    }
    if(action==='groups/share-grant'){
      await this.family.owner(p.familyId,actor);
      const scope=(await this.manifest(actor,p.familyId)).find(x=>x.pet===p.pet);ensure(scope?.published,'FORBIDDEN');
      if(p.permission==='none')await this.family.revokeGrant(actor,p.familyId,animal,p.target);else await this.family.grant(actor,p.familyId,animal,p.target,p.permission);
      return {};
    }
    const scope=await this.scope(actor,p),binding={familyId:p.familyId,scopeId:p.scopeId,accessId:p.accessId};
    if(action==='groups/share-read'){
      let cursor,records,hasMore=false;
      if(p.after===null){const result=await this.sync.snapshot(actor,binding);ensure(!result.hasMore,'RESET_REQUIRED');cursor=result.watermark;records=result.records;}
      else{const result=await this.sync.pull(actor,{...binding,after:p.after});cursor=result.cursor;hasMore=result.hasMore;records=result.groups.flatMap(g=>g.records);}
      const last=records.at(-1);ensure(records.every(r=>r.kind==='profile'&&!r.deleted&&COATS.includes(r.value?.data?.coat)),'INVALID_RESPONSE');
      return {cursor,hasMore,changes:records.length,...(last?{coat:last.value.data.coat,recordRevision:last.revision}:{})};
    }
    if(action==='groups/share-edit'){
      ensure(scope.permission==='write'&&role!=='guest','FORBIDDEN');ensure(COATS.includes(p.coat)&&typeof p.mutationId==='string'&&/^[a-f0-9]{32}$/.test(p.mutationId),'INVALID_REQUEST');
      return this.sync.push(actor,{...binding,cursor:p.cursor,deviceId:linked.device_id,mutationId:p.mutationId,changes:[{kind:'profile',recordId:'profile',baseRevision:p.baseRevision,deleted:false,data:{...PETS[p.pet],coat:p.coat}}]});
    }
    throw new Error('Unreachable sharing test operation');
  }
}
