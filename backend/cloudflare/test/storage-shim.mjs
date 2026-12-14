import { DatabaseSync } from 'node:sqlite';
export function storageFixture(t) {
  const db=new DatabaseSync(':memory:'); t.after(()=>db.close()); db.exec('PRAGMA foreign_keys=ON');
  let alarm=null;
  const metrics={statements:0,alarmWrites:0};
  const storage={
    sql:{exec(statement,...args){
      metrics.statements++;
      const stmt=db.prepare(statement);
      const bindings=args.map(v=>v instanceof ArrayBuffer?new Uint8Array(v):v);
      if(stmt.columns().length){
        const rows=stmt.all(...bindings).map(row=>Object.fromEntries(Object.entries(row).map(([k,v])=>[k,v instanceof Uint8Array?v.buffer.slice(v.byteOffset,v.byteOffset+v.byteLength):v])));
        return {toArray:()=>rows,rowsWritten:0};
      }
      const result=stmt.run(...bindings); return {toArray:()=>[],rowsWritten:Number(result.changes)};
    }},
    transactionSync(fn){db.exec('BEGIN IMMEDIATE');try{const value=fn();db.exec('COMMIT');return value;}catch(e){db.exec('ROLLBACK');throw e;}},
    async getAlarm(){return alarm;},
    async setAlarm(value){metrics.alarmWrites++;alarm=value;},
    async deleteAlarm(){metrics.alarmWrites++;alarm=null;},
    // Cloudflare alarm invocation clears the consumed alarm before the callback.
    async fire(engine){alarm=null;return engine.alarm();},
  };
  return {storage,metrics};
}
