import { DatabaseSync } from 'node:sqlite';
import { readFileSync } from 'node:fs';
/** SQLite-backed D1 binding model. batch is one atomic transaction, no fake authorization. */
export function openD1({sync=false}={}){
  const db=new DatabaseSync(':memory:');db.exec('PRAGMA foreign_keys=ON');
  db.exec(readFileSync(new URL('../migrations/0001_family_identity.sql',import.meta.url),'utf8'));
  if(sync)for(const name of ['0002_family_records.sql','0003_family_sync_publication.sql','0004_family_conflicts.sql','0005_family_devices.sql','0006_family_drive.sql','0007_family_drive_oauth.sql','0008_family_drive_identity.sql','0009_family_google_login.sql'])db.exec(readFileSync(new URL(`../migrations/${name}`,import.meta.url),'utf8'));
  const metrics={statements:0,batches:0,rowsReturned:0,changes:0};
  class Prepared{
    constructor(sql,args=[]){this.sql=sql;this.args=args;}
    bind(...args){return new Prepared(this.sql,args);}
    execute(){metrics.statements++;const stmt=db.prepare(this.sql);if(stmt.columns().length){const results=stmt.all(...this.args);metrics.rowsReturned+=results.length;return {results,meta:{changes:0}};}const result=stmt.run(...this.args);metrics.changes+=Number(result.changes);return {results:[],meta:{changes:Number(result.changes)}};}
    async run(){return this.execute();}async first(){return this.execute().results[0]??null;}
  }
  return {close:()=>db.close(),raw:db,metrics,prepare:sql=>new Prepared(sql),async batch(statements){metrics.batches++;db.exec('BEGIN IMMEDIATE');try{const rows=statements.map(s=>s.execute());db.exec('COMMIT');return rows;}catch(e){db.exec('ROLLBACK');throw e;}}};
}
