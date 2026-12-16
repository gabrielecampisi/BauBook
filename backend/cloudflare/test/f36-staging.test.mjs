import {test} from 'node:test';
import assert from 'node:assert/strict';
import {authorizedSmoke,reserveSmoke,infrastructureSmoke} from '../runtime/f36-staging-smoke.mjs';
import {openD1} from './d1-shim.mjs';
import {storageFixture} from './storage-shim.mjs';
const env={F36_STAGING_SMOKE:'synthetic-only',F36_SMOKE_SECRET:'a'.repeat(64)};
const req=(token=env.F36_SMOKE_SECRET,path='/smoke',method='POST',origin='https://test.invalid')=>new Request(origin+path,{method,headers:{Authorization:'Bearer '+token}});
test('F36 staging requires explicit gate, HTTPS, dedicated secret and exact POST route',()=>{
  assert.equal(authorizedSmoke(req(),env),true);
  for(const r of [req('b'.repeat(64)),req(''),req(undefined,'/v1/auth/complete'),req(undefined,'/smoke?q=1'),req(undefined,'/smoke','GET'),req(undefined,'/smoke','POST','http://test.invalid')])assert.equal(authorizedSmoke(r,env),false);
  assert.equal(authorizedSmoke(req(),{}),false);
});
test('F36 staging daily ceiling persists, resets UTC, and smoke cleans up synthetic payload',async t=>{
  const {storage}=storageFixture(t),db=openD1({sync:true});t.after(()=>db.close());
  assert.equal(reserveSmoke(storage,0),true);assert.equal(reserveSmoke(storage,0),true);assert.equal(reserveSmoke(storage,0),false);
  assert.equal(reserveSmoke(storage,86400000),true);
  const result=await infrastructureSmoke(db,storage);
  assert.equal(result.ok,true,JSON.stringify(result));assert.equal(result.checks.length,7);
  assert.equal(db.raw.prepare('SELECT COUNT(*) n FROM bb_accounts').get().n,0);
  assert.equal(storage.sql.exec('SELECT COUNT(*) n FROM chunks').toArray()[0].n,0);
});
