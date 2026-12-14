import { ensure, hash, isId } from './security.mjs';
export const SYNC_LIMITS=Object.freeze({group:12,body:128_000,payload:65_536,pageBytes:256_000,snapshotRows:12,deltaGroups:4,manifestRows:100,auditRows:40});
export const KINDS=['profile','entry','journal','care_plan','dose_day','attachment'];
const encoder=new TextEncoder();
export const byteLength=v=>encoder.encode(v).byteLength;
export const integer=(v,min=0,max=Number.MAX_SAFE_INTEGER)=>Number.isSafeInteger(v)&&v>=min&&v<=max;
export const object=v=>v!==null&&typeof v==='object'&&!Array.isArray(v);
export const shape=(v,keys)=>object(v)&&Object.keys(v).every(k=>keys.includes(k));
const text=(v,max=4000)=>typeof v==='string'&&v.length<=max&&!/\u0000|data:[^\s;,]*[;,]base64,/i.test(v);
const recordId=v=>text(v,256)&&v.length>0&&v.trim()===v;
const boolean=v=>typeof v==='boolean';
const num=v=>typeof v==='number'&&Number.isFinite(v);
const allowed=(...values)=>v=>values.includes(v);
const nullable=fn=>v=>v===null||fn(v);
const day=v=>{if(typeof v!=='string'||!/^\d{4}-\d{2}-\d{2}$/.test(v))return false;const d=new Date(`${v}T00:00:00.000Z`);return Number.isFinite(+d)&&d.toISOString().slice(0,10)===v;};
const date=v=>typeof v==='string'&&day(v.slice(0,10))&&/^\d{4}-\d{2}-\d{2}(?:T(?:[01]\d|2[0-3]):[0-5]\d:[0-5]\d(?:\.\d{1,6})?(?:Z|[+-](?:[01]\d|2[0-3]):?[0-5]\d)?)?$/.test(v);
const entryType=allowed('vaccine','parasite','deworming','weight','analysis','therapy','visit','surgery','fivfelv');
const reminder=v=>shape(v,['everyDays','hour','minute'])&&integer(v.everyDays,1,36500)&&integer(v.hour,0,23)&&integer(v.minute,0,59);
const fields={
  profile:{name:v=>text(v,256),breed:v=>text(v,256),type:allowed('dog','cat'),microchip:v=>text(v,128),birthDate:date,sex:v=>text(v,64),neutered:boolean,coat:v=>text(v,256),tattoo:v=>text(v,128),bloodType:v=>text(v,128),allergies:text,conditions:text,chipDate:nullable(date),registryDate:nullable(date)},
  entry:{type:entryType,date,title:v=>text(v,512),titleIsPreset:nullable(boolean),value:nullable(num),nextDate:nullable(date),nextDateExplicit:boolean,repeatMonths:nullable(v=>integer(v,1,1200)),renewedById:nullable(recordId),previousNextDate:nullable(date),endDate:nullable(date),dosage:text,kind:v=>text(v,512),notes:text,cost:nullable(num),costCurrency:v=>typeof v==='string'&&/^[A-Z]{3}$/.test(v),reminders:v=>Array.isArray(v)&&v.length<=64&&v.every(reminder)},
  journal:{kind:allowed('note','meal'),date,text:v=>text(v,4000)&&v.trim().length>0,grams:nullable(v=>num(v)&&v>0&&v<=1000000),notes:text},
  care_plan:{feeding:v=>text(v,2000),routine:v=>text(v,2000),care:v=>text(v,2000),emergency:v=>text(v,2000)},
  dose_day:{done:boolean},
  attachment:{parentKind:allowed('profile','entry'),parentId:recordId,sha:v=>typeof v==='string'&&/^[a-f0-9]{64}$/.test(v),bytes:v=>integer(v,1,20_000_000),mime:v=>typeof v==='string'&&/^[a-z0-9.+-]{1,64}\/[a-z0-9.+-]{1,64}$/.test(v),order:v=>integer(v,0,999)},
};
const required={profile:['name','type','birthDate'],entry:['type','date','title'],journal:['kind','date','text'],care_plan:[],dose_day:['done'],attachment:['parentKind','parentId','sha','bytes','mime','order']};
export function canonical(v){if(Array.isArray(v))return '['+v.map(canonical).join(',')+']';if(object(v))return '{'+Object.keys(v).sort().map(k=>JSON.stringify(k)+':'+canonical(v[k])).join(',')+'}';return JSON.stringify(v);}
export function recordKey(kind,id,dayKey){return hash(canonical(kind==='dose_day'?[kind,id,dayKey]:[kind,id]));}
export function validateChange(c){
  ensure(shape(c,['kind','recordId','day','baseRevision','deleted','data','intent'])&&KINDS.includes(c.kind)&&recordId(c.recordId)&&integer(c.baseRevision)&&boolean(c.deleted),'INVALID_RECORD');
  const {kind,recordId:id}=c;
  ensure(c.intent===undefined||(c.intent==='reopen_renewal'&&kind==='entry'&&!c.deleted),'INVALID_RECORD');
  ensure(kind==='dose_day'?day(c.day):!Object.hasOwn(c,'day'),'INVALID_RECORD');
  ensure(kind!=='profile'||id==='profile','INVALID_RECORD');ensure(kind!=='care_plan'||id==='care_plan','INVALID_RECORD');
  // Singleton profiles/plans and dose state are updated or cleared, never tombstoned.
  if(c.deleted){ensure(!['profile','care_plan','dose_day'].includes(kind)&&c.data===null&&c.baseRevision>0,'INVALID_RECORD');}
  else {
    const f=fields[kind];ensure(shape(c.data,Object.keys(f))&&required[kind].every(k=>Object.hasOwn(c.data,k))&&Object.entries(c.data).every(([k,v])=>f[k](v)),'INVALID_RECORD');
    if(kind==='journal')ensure(c.data.kind==='meal'?c.data.text.length<=240:!c.data.grams,'INVALID_RECORD');
    if(kind==='entry'&&c.data.renewedById)ensure(c.data.renewedById!==id&&c.data.nextDate===null&&c.data.nextDateExplicit===true,'INVALID_RECORD');
    if(c.intent==='reopen_renewal')ensure(!c.data.renewedById&&!c.data.previousNextDate&&c.data.nextDateExplicit===true&&Object.hasOwn(c.data,'nextDate'),'INVALID_RECORD');
    if(kind==='attachment'&&c.data.parentKind==='profile')ensure(c.data.parentId==='profile','INVALID_RECORD');
  }
  const key=recordKey(kind,id,c.day),payload=c.deleted?null:canonical({recordId:id,...(kind==='dose_day'?{day:c.day}:{}),data:c.data});
  ensure(payload===null||byteLength(payload)<=SYNC_LIMITS.payload,'BODY_TOO_LARGE');
  return {...c,key,payload};
}
export function validatePush(p){
  ensure(isId(p.deviceId)&&isId(p.mutationId)&&integer(p.cursor)&&Array.isArray(p.changes)&&p.changes.length>=1&&p.changes.length<=SYNC_LIMITS.group,'INVALID_REQUEST');
  const changes=p.changes.map(validateChange);ensure(new Set(changes.map(c=>`${c.kind}:${c.key}`)).size===changes.length,'INVALID_RECORD');
  const digest=hash(canonical({cursor:p.cursor,scopeId:p.scopeId,accessId:p.accessId,changes:p.changes}));
  ensure(byteLength(canonical(p))<=SYNC_LIMITS.body,'BODY_TOO_LARGE');return {changes,digest};
}
