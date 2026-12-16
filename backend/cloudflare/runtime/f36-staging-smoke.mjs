/** A bounded, synthetic-only infrastructure exercise. No user-provided data. */
import { timingSafeEqual } from 'node:crypto';
import { id } from './family/security.mjs';
import { TransferCoordinatorEngine } from './coordinator.mjs';
import { sha256 } from './transfer-core.mjs';

export const stagingEnabled=env=>env.F36_STAGING_SMOKE==='synthetic-only'&&typeof env.F36_SMOKE_SECRET==='string'&&/^[a-f0-9]{64}$/.test(env.F36_SMOKE_SECRET);
export function authorizedSmoke(request,env){
  const u=new URL(request.url);
  if(!stagingEnabled(env)||u.protocol!=='https:'||u.pathname!=='/smoke'||u.search||request.method!=='POST')return false;
  const token=/^Bearer ([a-f0-9]{64})$/.exec(request.headers.get('Authorization')??'')?.[1];
  return !!token&&timingSafeEqual(Buffer.from(token),Buffer.from(env.F36_SMOKE_SECRET));
}
export function reserveSmoke(storage,now=Date.now()){
  const sql=storage.sql;
  sql.exec('CREATE TABLE IF NOT EXISTS f36_smoke_runs(day INTEGER PRIMARY KEY,n INTEGER NOT NULL)');
  const day=Math.floor(now/86400000);
  return storage.transactionSync(()=>{
    sql.exec('DELETE FROM f36_smoke_runs WHERE day<?',day);
    return sql.exec('INSERT INTO f36_smoke_runs VALUES(?,1) ON CONFLICT(day) DO UPDATE SET n=n+1 WHERE n<2 RETURNING n',day).toArray().length===1;
  });
}
const check=(condition,label)=>{if(!condition)throw new Error(label);};
export async function infrastructureSmoke(db,storage){
  let stage='schema';
  const checks=[], probe='f36-'+id();
  try{
    // Check latest schema without modifying migrations; do not read user rows.
    const expected=await db.prepare("SELECT name FROM pragma_table_info('bb_drive_connections') WHERE name='drive_identity'").first();
    check(expected?.name==='drive_identity','latest migration');
    checks.push('D1 latest migration');
    stage='d1-write';
    await db.prepare('INSERT INTO bb_accounts(id,created_at) VALUES(?,?)').bind(probe,Date.now()).run();
    try{
      check((await db.prepare('SELECT id FROM bb_accounts WHERE id=?').bind(probe).first())?.id===probe,'D1 round trip');
    }finally{
      await db.prepare('DELETE FROM bb_accounts WHERE id=?').bind(probe).run();
    }
    check(!await db.prepare('SELECT id FROM bb_accounts WHERE id=?').bind(probe).first(),'D1 cleanup');
    checks.push('D1 write/read/delete');
    stage='transfer';
    const e=new TransferCoordinatorEngine(storage);
    const family='f36-'+id(),owner={family,user:'owner'},first={family,user:'first'},second={family,user:'second'};
    const data=new Uint8Array(600000).fill(37),sha=sha256(data),transfer='synthetic';
    await e.configureFamily(family,{active:true,members:[{id:'owner',animals:[{id:'pet',role:'write'}]},{id:'first',animals:[{id:'pet',role:'read'}]},{id:'second',animals:[{id:'pet',role:'read'}]}]});
    const begun=await e.invoke(owner,'begin',{animal:'pet',id:transfer,bytes:data.length,sha});
    check(begun.chunkBytes===512000,'production transfer chunk size');
    check(e.core.usage(family).familyBytes===data.length,'reserved bytes');
    for(let i=0;i<Math.ceil(data.length/begun.chunkBytes);i++)await e.invoke(owner,'putChunk',{id:transfer,index:i,data:data.slice(i*begun.chunkBytes,(i+1)*begun.chunkBytes)});
    check((await e.invoke(owner,'commit',{id:transfer})).state==='ready','commit');
    check(await storage.getAlarm()!==null,'expiry alarm scheduled');
    checks.push('DO reservation and commit','DO expiry alarm scheduled');
    const read=new Uint8Array(data.length);
    for(let i=0;i<Math.ceil(data.length/begun.chunkBytes);i++)read.set(await e.invoke(first,'readChunk',{id:transfer,index:i}),i*begun.chunkBytes);
    check(sha256(read)===sha,'checksum');
    checks.push('DO binary round trip');
    const delta=await e.invoke(first,'changes',{after:0});
    check(delta.changes.length===1&&(await e.invoke(first,'changes',{after:delta.cursor})).changes.length===0,'delta');
    checks.push('DO delta and empty delta');
    check((await e.invoke(first,'acknowledge',{id:transfer,sha})).state==='ready','first ACK');
    check(e.core.usage(family).familyBytes===data.length,'retained bytes');
    check((await e.invoke(second,'acknowledge',{id:transfer,sha})).state==='delivered','final ACK');
    check(e.core.usage(family).familyBytes===0,'released bytes');
    checks.push('DO independent ACK and quota release');
    return {ok:true,checks};
  }catch{return {ok:false,stage,error:'STAGING_SMOKE_FAILED'};}
}
