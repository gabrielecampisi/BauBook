import {ensure} from './security.mjs';

// The original daily counter is retained across deployments. Higher capacity
// is enabled only during the explicit synthetic sharing test, not production.
export function createTestLoginBudget(storage,{now=Date.now,expanded=false}={}){
  const sql=storage.sql,limit=expanded?40:20;
  sql.exec('CREATE TABLE IF NOT EXISTS f42_daily(day INTEGER PRIMARY KEY,n INTEGER NOT NULL)');
  return ()=>{
    const day=Math.floor(now()/86400000);
    const ok=storage.transactionSync(()=>{
      sql.exec('DELETE FROM f42_daily WHERE day<?',day);
      return sql.exec('INSERT INTO f42_daily VALUES(?,1) ON CONFLICT(day) DO UPDATE SET n=n+1 WHERE n<? RETURNING n',day,limit).toArray().length===1;
    });
    ensure(ok,'LOGIN_DAILY_LIMIT');
  };
}
