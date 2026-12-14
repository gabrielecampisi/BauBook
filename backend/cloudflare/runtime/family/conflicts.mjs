import { canonical,validateChange,recordKey } from './record-validation.mjs';
import { ensure } from './security.mjs';
export const equal=(a,b)=>canonical(a)===canonical(b);
export const changedFields=(before,after)=>[...new Set([...Object.keys(before??{}),...Object.keys(after??{})])].filter(k=>!equal(before?.[k],after?.[k])).sort();
// Narrow whitelist: no clinical data, dates, chip, sterilisation, therapies,
// journal notes, instructions or attachment metadata are ever auto-merged.
const cosmetic=new Set(['name','breed','coat']);
export function classify(change,current,base){
  const before=base&&!base.deleted?JSON.parse(base.payload).data:null;
  const now=current&&!current.deleted?JSON.parse(current.payload).data:null;
  const result={kind:change.kind,recordKey:change.key,baseRevision:change.baseRevision,currentRevision:current?.revision??0};
  if(current?.deleted)return {...result,status:change.deleted?'already_applied':'deleted_on_server'};
  if(!current)return {...result,status:change.baseRevision===0?'ready':'missing_base'};
  if(!change.deleted&&equal(change.payload,current.payload))return {...result,status:'already_applied'};
  if(current.revision===change.baseRevision)return {...result,status:'ready'};
  if(change.deleted)return {...result,status:'delete_conflict'};
  if(change.baseRevision===0)return {...result,status:'identity_conflict'};
  if(!before)return {...result,status:'manual_review'};
  const localFields=changedFields(before,change.data),serverFields=changedFields(before,now);
  const overlaps=localFields.filter(k=>serverFields.includes(k)&&!equal(change.data[k],now[k]));
  if(change.kind==='profile'&&localFields.every(k=>cosmetic.has(k))&&serverFields.every(k=>cosmetic.has(k))&&!overlaps.length){
    const merged={...now};for(const k of localFields){if(Object.hasOwn(change.data,k))merged[k]=change.data[k];else delete merged[k];}
    const suggestion={kind:change.kind,recordId:change.recordId,baseRevision:current.revision,deleted:false,data:merged};validateChange(suggestion);
    return {...result,status:'safe_merge',localFields,serverFields,suggestion};
  }
  return {...result,status:'manual_review',localFields,serverFields,overlaps};
}
export function sameState(change,row){return !!row&&(change.deleted?!!row.deleted:!row.deleted&&change.payload===row.payload);}
// A closed vaccination/parasite/deworming record may be reopened only with an
// explicit paired deletion of its successor and no unrelated edits.
export function requireReopen(c,prior,pending){
  ensure(prior?.renewedById&&c.intent==='reopen_renewal'&&!c.deleted,'DEPENDENCY_CONFLICT');
  const target=pending.get(`entry:${recordKey('entry',prior.renewedById)}`);
  ensure(target?.deleted,'DEPENDENCY_CONFLICT');
  const allowed=new Set(['renewedById','previousNextDate','nextDate','nextDateExplicit']);
  ensure(changedFields(prior,c.data).every(k=>allowed.has(k)),'DEPENDENCY_CONFLICT');
}
