import { test } from 'node:test';
import assert from 'node:assert/strict';
import { mkdtempSync, rmSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { TransferStore, sha256, LIMITS } from '../prototype/transfer-store.mjs';

const member=(id,role='read',animal='pet')=>({id,animals:[{id:animal,role}]});
const members=[member('owner','write'),member('a'),member('b'),member('other','read','unshared')];
function fixture(t,opts={}) {
  let time=1000;
  const limits={familyBytes:15,globalBytes:20,fileBytes:12,chunkBytes:4,retentionMs:100,uploadMs:20,...opts.limits};
  const store=new TransferStore(opts.path,{now:()=>time,limits});
  t.after(()=>store.close());
  store.configureFamily('f',{active:true,members});
  return {s:store,advance:delta=>time+=delta,limits};
}
const file=Buffer.from('abcdefghij');
const bad=(fn,code)=>assert.throws(fn,e=>e.code===code);
const begin=(s,id='x',f='f',data=file)=>s.begin({family:f,id,animal:'pet',sender:'owner',bytes:data.length,sha:sha256(data)});
const input=(s,id='x',data=file,f='f')=>{for(let i=0;i<Math.ceil(data.length/4);i++)s.putChunk({family:f,id,user:'owner',index:i,data:data.subarray(i*4,i*4+4)});};
const commit=(s,id='x',f='f')=>s.commit({family:f,id,user:'owner'});
const ack=(s,user,id='x',data=file)=>s.acknowledge({family:'f',id,user,sha:sha256(data)});
const status=(s,user='owner',id='x')=>s.status({family:'f',id,user});

test('approved production limits (decimal MB, seven days)',()=>{
  assert.equal(LIMITS.familyBytes,100_000_000); assert.equal(LIMITS.fileBytes,20_000_000); assert.equal(LIMITS.retentionMs,604800000);
});
test('full upload, read, checksum acknowledgement, release on last authorized recipient',t=>{
  const {s}=fixture(t); assert.equal(begin(s).recipients,2); input(s); assert.equal(commit(s).state,'ready');
  assert.deepEqual(Buffer.concat([0,1,2].map(index=>s.readChunk({family:'f',id:'x',user:'a',index}))),file);
  bad(()=>ack(s,'a','x',Buffer.from('different')),'CHECKSUM_MISMATCH');
  assert.equal(ack(s,'a').state,'ready'); assert.equal(ack(s,'a').received,1); assert.equal(s.usage('f').familyBytes,10);
  assert.equal(ack(s,'b').state,'delivered'); assert.equal(s.usage('f').familyBytes,0);
  assert.equal(s.get('SELECT COUNT(*) n FROM chunks').n,0); bad(()=>s.readChunk({family:'f',id:'x',user:'b',index:0}),'NOT_AVAILABLE');
  assert.equal(ack(s,'b').state,'delivered'); assert.equal(begin(s).state,'delivered');
});
test('capacity reservations are atomic, quotas and cross-family isolation',t=>{
  const {s}=fixture(t); begin(s); bad(()=>begin(s,'y'),'FAMILY_QUOTA');
  s.configureFamily('g',{active:true,members}); begin(s,'x','g');
  s.configureFamily('h',{active:true,members}); bad(()=>begin(s,'x','h'),'GLOBAL_QUOTA');
  assert.equal(s.usage('f').globalBytes,20); bad(()=>status(s,'other'),'FORBIDDEN');
  bad(()=>s.readChunk({family:'f',id:'x',user:'intruder',index:0}),'FORBIDDEN');
});
test('incomplete or tampered uploads and retries',t=>{
  const {s}=fixture(t); begin(s); bad(()=>commit(s),'INCOMPLETE_UPLOAD');
  s.putChunk({family:'f',id:'x',user:'owner',index:0,data:file.subarray(0,4)});
  s.putChunk({family:'f',id:'x',user:'owner',index:0,data:file.subarray(0,4)});
  bad(()=>s.putChunk({family:'f',id:'x',user:'owner',index:0,data:Buffer.from('xxxx')}),'CHUNK_CONFLICT');
  bad(()=>s.putChunk({family:'f',id:'x',user:'owner',index:3,data:Buffer.from('x')}),'INVALID_CHUNK');
  input(s); assert.equal(commit(s).state,'ready'); assert.equal(commit(s).state,'ready');
  const corrupted=Buffer.from('1234567890'); begin(s,'y','f',Buffer.from('xyz')); input(s,'y',corrupted.subarray(0,3));
  bad(()=>commit(s,'y'),'CHECKSUM_MISMATCH');
});
test('expiry, abandoned uploads, retry with a new ID',t=>{
  const {s,advance}=fixture(t); begin(s); advance(20); assert.equal(s.sweep(),1); assert.equal(status(s).state,'expired');
  begin(s,'new'); input(s,'new'); commit(s,'new'); ack(s,'a','new'); advance(99); assert.equal(status(s,'a','new').state,'ready');
  advance(1); assert.equal(s.sweep(),1); assert.equal(status(s,'b','new').state,'expired');
  assert.equal(s.usage('f').familyBytes,0); bad(()=>ack(s,'b','new'),'NOT_AVAILABLE');
});
test('revocation, new family members, suspended access, selective sharing',t=>{
  const {s}=fixture(t); begin(s); input(s); commit(s); ack(s,'a');
  s.configureFamily('f',{active:true,members:[member('owner','write'),member('a'),member('b','read','else'),member('new')]});
  assert.equal(status(s).state,'delivered'); bad(()=>status(s,'b'),'FORBIDDEN'); bad(()=>status(s,'new'),'FORBIDDEN');
  assert.equal(s.changes({family:'f',user:'new'}).changes.length,0);
  s.configureFamily('f',{active:false,members}); bad(()=>status(s),'FORBIDDEN'); bad(()=>begin(s,'z'),'FORBIDDEN');
});
test('delta by revision, empty repeat, independent devices, pagination and delivery state',t=>{
  const {s}=fixture(t); begin(s); input(s); commit(s);
  const first=s.changes({family:'f',user:'a',after:0}); assert.equal(first.changes.length,1); assert.equal(first.changes[0].state,'ready');
  assert.equal(s.changes({family:'f',user:'a',after:first.cursor}).changes.length,0);
  assert.equal(s.changes({family:'f',user:'a',after:0}).changes.length,1); // second device independent
  assert.equal(s.changes({family:'f',user:'other',after:0}).changes.length,0);
  ack(s,'a'); ack(s,'b'); const p=s.changes({family:'f',user:'a',after:first.cursor,limit:1}); assert.equal(p.hasMore,true);
  const last=s.changes({family:'f',user:'a',after:p.cursor,limit:1}); assert.equal(last.changes[0].state,'delivered'); assert.equal(last.hasMore,false);
  assert.equal(s.changes({family:'f',user:'a',after:last.cursor}).changes.length,0);
});
test('persistent SQLite restart retains chunks, reservations and cursor',t=>{
  const dir=mkdtempSync(join(tmpdir(),'bau-family-')); t.after(()=>rmSync(dir,{recursive:true,force:true}));
  const path=join(dir,'test.sqlite'); let s=new TransferStore(path,{limits:{chunkBytes:4}});
  try {s.configureFamily('f',{active:true,members}); begin(s); input(s); commit(s); const cursor=s.changes({family:'f',user:'a'}).cursor; s.close();
    s=new TransferStore(path,{limits:{chunkBytes:4}}); assert.equal(s.usage('f').familyBytes,10); assert.equal(s.changes({family:'f',user:'a',after:cursor}).changes.length,0);
    assert.deepEqual(s.readChunk({family:'f',id:'x',user:'a',index:0}),file.subarray(0,4)); ack(s,'a'); ack(s,'b'); assert.equal(s.usage('f').familyBytes,0);
  } finally {s.close();}
});
