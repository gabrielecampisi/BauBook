/** Dedicated local-only synthetic smoke workload. No application or real-user inputs. */
import { DurableObject } from 'cloudflare:workers';
import { TransferCoordinatorEngine } from './coordinator.mjs';
import { sha256 } from './transfer-core.mjs';
const check = (condition,label) => { if(!condition) throw new Error(label); };

// Isolated class/config deliberately separate from the application Worker.
export class LocalSmokeCoordinator extends DurableObject {
  // Separate real-alarm exercise: only the runtime callback can set alarm_fired.
  // The normal smoke uses a virtual clock and deliberately never waits for this.
  async alarm() {
    if (this.env.F0_LOCAL_SMOKE !== 'synthetic-only') throw new Error('Smoke disabled');
    if (await this.ctx.storage.get('alarm_test') === true) {
      const e=new TransferCoordinatorEngine(this.ctx.storage);
      const expired=await e.alarm();
      if(expired>0) await this.ctx.storage.put('alarm_fired',true);
      return;
    }
    await this.ctx.storage.deleteAlarm();
    await this.ctx.storage.deleteAll();
  }
  async startAlarmSmoke() {
    if(this.env.F0_LOCAL_SMOKE!=='synthetic-only') throw new Error('Smoke disabled');
    await this.ctx.storage.put('alarm_test',true);
    const e=new TransferCoordinatorEngine(this.ctx.storage,{limits:{retentionMs:2000,uploadMs:20_000,chunkBytes:4}});
    const owner={family:'alarm-family',user:'owner'};
    await e.configureFamily(owner.family,{active:true,members:[{id:'owner',animals:[{id:'pet',role:'write'}]},{id:'recipient',animals:[{id:'pet',role:'read'}]}]});
    const data=new TextEncoder().encode('test'), sha=sha256(data);
    await e.invoke(owner,'begin',{animal:'pet',id:'alarm-file',bytes:data.length,sha});
    await e.invoke(owner,'putChunk',{id:'alarm-file',index:0,data});
    const ready=await e.invoke(owner,'commit',{id:'alarm-file'});
    check(ready.state==='ready','alarm test upload ready');
    return {expiresAt:ready.expiresAt};
  }
  async inspectAlarmSmoke() {
    // Observe raw state only. Do NOT invoke status/changes/sweep, which would
    // perform lazy cleanup and could give a false positive about alarm firing.
    const fired=await this.ctx.storage.get('alarm_fired')===true;
    const record=this.ctx.storage.sql.exec('SELECT state FROM transfers WHERE family=? AND id=?','alarm-family','alarm-file').toArray()[0];
    const chunks=this.ctx.storage.sql.exec('SELECT COUNT(*) n FROM chunks WHERE family=? AND transfer=?','alarm-family','alarm-file').toArray()[0].n;
    const bytes=this.ctx.storage.sql.exec("SELECT COALESCE(SUM(bytes),0) n FROM transfers WHERE state IN ('uploading','ready')").toArray()[0].n;
    return {fired,state:record?.state??null,chunks,bytes};
  }
  async cleanupAlarmSmoke() {
    if(this.env.F0_LOCAL_SMOKE!=='synthetic-only') throw new Error('Smoke disabled');
    await this.ctx.storage.deleteAlarm(); await this.ctx.storage.deleteAll();
  }
  async runSmoke() {
    if (this.env.F0_LOCAL_SMOKE!=='synthetic-only') throw new Error('Smoke disabled');
    let stage='initialize';
    let time=Date.now()+86_400_000;
    const e=new TransferCoordinatorEngine(this.ctx.storage,{now:()=>time,limits:{familyBytes:20,globalBytes:30,fileBytes:16,chunkBytes:4,retentionMs:100,uploadMs:20}});
    // Virtual clock stays in the future so real alarms cannot race this synthetic test.
    const data=new TextEncoder().encode('abcdefghij'), sha=sha256(data);
    const owner={family:'f',user:'owner'}, a={family:'f',user:'a'}, b={family:'f',user:'b'};
    const policy = {active:true,members:[{id:'owner',animals:[{id:'pet',role:'write'}]},{id:'a',animals:[{id:'pet',role:'read'}]},{id:'b',animals:[{id:'pet',role:'read'}]}]};
    try {
      stage='provision'; await e.configureFamily('f',policy);
      stage='begin'; await e.invoke(owner,'begin',{animal:'pet',id:'x',bytes:data.length,sha});
      stage='upload'; for(let index=0;index<3;index++) await e.invoke(owner,'putChunk',{id:'x',index,data:data.slice(index*4,index*4+4)});
      stage='commit'; check((await e.invoke(owner,'commit',{id:'x'})).state==='ready','commit');
      stage='delta'; const delta=await e.invoke(a,'changes',{after:0}); check(delta.changes.length===1,'delta');
      check((await e.invoke(a,'changes',{after:delta.cursor})).changes.length===0,'empty delta');
      stage='read'; const part=await e.invoke(a,'readChunk',{id:'x',index:0}); check(new TextDecoder().decode(part)==='abcd','binary round trip');
      stage='acknowledge'; await e.invoke(a,'acknowledge',{id:'x',sha});
      check((await e.invoke(b,'acknowledge',{id:'x',sha})).state==='delivered','final acknowledgement');
      check(e.core.usage('f').globalBytes===0,'quota release');
      stage='expiry'; await e.invoke(owner,'begin',{animal:'pet',id:'late',bytes:data.length,sha});
      time+=20; await e.alarm();
      check((await e.invoke(owner,'status',{id:'late'})).state==='expired','expiry');
      check(e.core.usage('f').globalBytes===0,'expired reservation release');
      return {ok:true,checks:['commit','delta','empty delta','binary round trip','final acknowledgement','quota release','expiry','expired reservation release']};
    } catch(error) {
      // Only synthetic local smoke runs reach this code. Never expose these details from the real Worker.
      console.error('F0 smoke stage:',stage,error);
      return {ok:false,error:'SMOKE_FAILED',stage,detail:String(error?.message??error)};
    } finally { await this.ctx.storage.deleteAlarm(); await this.ctx.storage.deleteAll(); }
  }
}
export default {
  async fetch(request,env) {
    const url=new URL(request.url);
    if(env.F0_LOCAL_SMOKE!=='synthetic-only'||!['localhost','127.0.0.1'].includes(url.hostname)||request.method!=='POST'||!['/smoke','/alarm-smoke'].includes(url.pathname)) return new Response('Not found',{status:404});
    const stub=env.SMOKE_COORDINATORS.get(env.SMOKE_COORDINATORS.newUniqueId());
    try {
      if(url.pathname==='/alarm-smoke') {
        try {
          const start=await stub.startAlarmSmoke();
          // Wait outside the DO so its genuine scheduled alarm can execute.
          const deadline=Date.now()+15_000;
          let observed;
          do {
            await new Promise(resolve=>setTimeout(resolve,250));
            observed=await stub.inspectAlarmSmoke();
            if(observed.fired) break;
          } while(Date.now()<deadline);
          const ok=observed.fired&&observed.state==='expired'&&observed.chunks===0&&observed.bytes===0;
          return Response.json({ok,check:'real runtime alarm',...start,...observed},{status:ok?200:500});
        } finally { await stub.cleanupAlarmSmoke(); }
      }
      const result=await stub.runSmoke(); return Response.json(result,{status:result.ok?200:500});
    }
    catch(error) {
      console.error('F0 synthetic smoke RPC failure:',error);
      return Response.json({ok:false,error:'SMOKE_FAILED',stage:'worker/RPC/initialize/cleanup',detail:String(error?.message??error)},{status:500});
    }
  },
};
