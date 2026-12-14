import {test} from 'node:test';
import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {openD1} from './d1-shim.mjs';
const migration=readFileSync(new URL('../migrations/0002_family_records.sql',import.meta.url),'utf8');
function fixture(t,{migrate=true}={}){
  const db=openD1();t.after(()=>db.close());const raw=db.raw;
  raw.exec(`INSERT INTO bb_accounts VALUES('o',1),('m',1); INSERT INTO bb_entitlements VALUES('e','o',999999,'active'); INSERT INTO bb_families(id,owner_id,entitlement_id,created_at) VALUES('f','o','e',1); INSERT INTO bb_members(family_id,account_id,role,joined_at) VALUES('f','o','owner',1); INSERT INTO bb_invites(token_hash,family_id,role,expires_at,created_at) VALUES('invite','f','member',999999,1); INSERT INTO bb_members VALUES('f','m','member',2,'invite'); INSERT INTO bb_shared_animals VALUES('f','a'); INSERT INTO bb_animal_grants VALUES('f','a','m','read');`);
  if(migrate)raw.exec(migration);
  return raw;
}
const scope=db=>db.prepare('SELECT scope_id FROM bb_sync_scopes').get().scope_id;
const access=db=>db.prepare('SELECT access_id FROM bb_sync_access').get().access_id;
const key='a'.repeat(64),key2='b'.repeat(64),digest='f'.repeat(64);
function commit(db,s,revision,mutation,rows){
  db.exec('BEGIN');try{
    db.prepare('UPDATE bb_sync_scopes SET head_revision=? WHERE scope_id=?').run(revision,s);
    db.prepare('INSERT INTO bb_sync_commits VALUES(?,?,?,?,?,?,?)').run(s,revision,'o','d',mutation,digest,revision);
    for(const [kind,k,deleted,payload] of rows){
      db.prepare('INSERT INTO bb_sync_versions VALUES(?,?,?,?,?,?,?)').run(s,revision,kind,k,1,deleted,payload);
      db.prepare('INSERT INTO bb_sync_heads VALUES(?,?,?,?) ON CONFLICT(scope_id,kind,record_key) DO UPDATE SET revision=excluded.revision').run(s,kind,k,revision);
    }
    db.exec('COMMIT');
  }catch(e){db.exec('ROLLBACK');throw e;}
}
test('F2 migration backfills existing grants and does not mutate F1 policy; epochs never reused',t=>{
  const db=fixture(t,{migrate:false});const policy=db.prepare('SELECT revision FROM bb_policy_revisions').get().revision;
  db.exec(migration);assert.equal(db.prepare('SELECT revision FROM bb_policy_revisions').get().revision,policy);const s=scope(db),a=access(db);
  db.exec(migration);assert.equal(scope(db),s);assert.equal(access(db),a);
  db.exec("UPDATE bb_animal_grants SET permission='write' WHERE account_id='m'");const changed=access(db);assert.ok(changed>a);
  db.exec("DELETE FROM bb_animal_grants WHERE account_id='m'; INSERT INTO bb_animal_grants VALUES('f','a','m','read')");assert.ok(access(db)>changed);
  commit(db,s,1,'one',[['profile',key,0,'{"name":"synthetic"}']]);
  db.exec("DELETE FROM bb_shared_animals WHERE animal_id='a'");for(const table of ['bb_sync_scopes','bb_sync_access','bb_sync_commits','bb_sync_versions','bb_sync_heads'])assert.equal(db.prepare(`SELECT count(*) n FROM ${table}`).get().n,0);
  db.exec("INSERT INTO bb_shared_animals VALUES('f','a')");assert.ok(scope(db)>s);
});
test('atomic revisions retain current state and exact delta without duplicate payload in heads',t=>{
  const db=fixture(t),s=scope(db);
  commit(db,s,1,'one',[['entry',key,0,'{"title":"old"}']]);
  commit(db,s,2,'two',[['entry',key,0,'{"renewed":true}'],['entry',key2,0,'{"title":"new"}']]);
  commit(db,s,3,'three',[['entry',key2,1,null]]);
  const delta=db.prepare('SELECT revision,record_key,deleted FROM bb_sync_versions WHERE scope_id=? AND revision>? ORDER BY revision,record_key').all(s,1);assert.deepEqual(delta.map(x=>x.revision),[2,2,3]);
  const current=db.prepare('SELECT v.revision,v.deleted,v.payload FROM bb_sync_heads h JOIN bb_sync_versions v USING(scope_id,revision,kind,record_key) ORDER BY v.revision').all();assert.equal(current.length,2);assert.equal(current[0].revision,2);assert.equal(current[1].deleted,1);assert.equal(current[1].payload,null);
  assert.throws(()=>commit(db,s,4,'three',[['entry',key,0,'{}']]),/UNIQUE/);assert.equal(db.prepare('SELECT head_revision FROM bb_sync_scopes').get().head_revision,3);
  assert.throws(()=>commit(db,s,4,'invalid',[['entry',key,0,'{}'],['entry',key2,0,'[]']]),/CHECK/);assert.equal(db.prepare('SELECT head_revision FROM bb_sync_scopes').get().head_revision,3);
});
test('constraints reject dangling versions, mutable history, invalid tombstones and oversized JSON',t=>{
  const db=fixture(t),s=scope(db);commit(db,s,1,'one',[['profile',key,0,'{}']]);
  assert.throws(()=>db.prepare('UPDATE bb_sync_versions SET payload=?').run('{"changed":true}'),/IMMUTABLE/);
  assert.throws(()=>db.prepare('UPDATE bb_sync_scopes SET head_revision=0').run(),/REVISION_REGRESSION/);
  assert.throws(()=>db.prepare('DELETE FROM bb_sync_versions WHERE scope_id=?').run(s),/FOREIGN KEY/);
  assert.throws(()=>commit(db,s,2,'bad',[['entry',key,1,'{}']]),/CHECK/);
  assert.throws(()=>commit(db,s,2,'large',[['entry',key,0,JSON.stringify({note:'x'.repeat(65536)})]]),/CHECK/);
  assert.throws(()=>db.prepare('INSERT INTO bb_sync_heads VALUES(?,?,?,?)').run(s,'entry',key2,99),/FOREIGN KEY/);
  assert.equal(db.prepare('SELECT count(*) n FROM bb_sync_versions').get().n,1);
});
test('administrative audit is append-only, scoped per family and independent of grant/data retention',t=>{
  const db=fixture(t),s=scope(db);
  commit(db,s,1,'one',[['profile',key,0,'{"name":"synthetic"}']]);
  const summary=JSON.stringify([{kind:'profile',recordKey:key,action:'update',fields:['name']}]);
  const insert=db.prepare('INSERT INTO bb_sync_audit(family_id,scope_id,animal_id,revision,actor_id,committed_at,changes) VALUES(?,?,?,?,?,?,?)');
  insert.run('f',s,'a',1,'o',1,summary);
  assert.throws(()=>insert.run('f',s,'a',1,'o',1,summary),/UNIQUE/);
  assert.throws(()=>db.prepare('UPDATE bb_sync_audit SET changes=?').run('[]'),/IMMUTABLE_AUDIT/);
  assert.throws(()=>insert.run('missing',s, 'a',2,'o',2,summary),/FOREIGN KEY/);
  assert.throws(()=>insert.run('f',s,'a',2,'o',2,'{}'),/CHECK/);
  db.exec("DELETE FROM bb_shared_animals WHERE animal_id='a'");
  assert.equal(db.prepare('SELECT count(*) n FROM bb_sync_versions').get().n,0);
  const row=db.prepare('SELECT actor_id,committed_at,changes FROM bb_sync_audit WHERE family_id=? ORDER BY audit_id DESC').get('f');
  assert.equal(row.actor_id,'o');assert.equal(row.committed_at,1);assert.equal(row.changes,summary);
});
