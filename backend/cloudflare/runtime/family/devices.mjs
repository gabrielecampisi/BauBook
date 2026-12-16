import {ensure,hash} from './security.mjs';
export const DEVICE_INACTIVE_MS=30*86400_000;
const HEARTBEAT_MS=15*60_000;
const valid=v=>typeof v==='string'&&/^[a-f0-9]{32}$/.test(v);
export class DeviceService {
  constructor(db,{now=Date.now}={}){this.db=db;this.now=now;}
  stmt(sql,...args){return this.db.prepare(sql).bind(...args);}
  async linked(actor,session){
    return this.stmt('SELECT d.* FROM bb_device_sessions s JOIN bb_devices d USING(account_id,device_id) WHERE s.token_hash=? AND s.account_id=?',hash(session),actor).first();
  }
  async register(actor,session,p){
    ensure(valid(p.deviceId),'INVALID_ID');
    const now=this.now(), key=hash(session), device=p.deviceId;
    const entitled=await this.stmt(`SELECT 1 ok FROM bb_members m JOIN bb_families f ON f.id=m.family_id JOIN bb_entitlements e ON e.id=f.entitlement_id AND e.owner_id=f.owner_id
      WHERE m.account_id=? AND e.state='active' AND e.valid_until>? LIMIT 1`,actor,now).first();
    ensure(entitled,'ENTITLEMENT_REQUIRED');
    const linked=await this.linked(actor,session);
    ensure(!linked||linked.device_id===device&&!linked.revoked,'FORBIDDEN');
    const prior=await this.stmt('SELECT revoked FROM bb_devices WHERE account_id=? AND device_id=?',actor,device).first();
    ensure(!prior?.revoked,'FORBIDDEN');
    await this.db.batch([
      this.stmt(`INSERT INTO bb_devices(account_id,device_id,created_at,last_seen) VALUES(?,?,?,?)
        ON CONFLICT(account_id,device_id) DO UPDATE SET last_seen=excluded.last_seen WHERE revoked=0 AND last_seen<=?`,actor,device,now,now,now-HEARTBEAT_MS),
      this.stmt(`INSERT INTO bb_device_sessions(token_hash,account_id,device_id)
        SELECT token_hash,account_id,? FROM bb_sessions WHERE token_hash=? AND account_id=? AND expires_at>?
        ON CONFLICT(token_hash) DO NOTHING`,device,key,actor,now)
    ]);
    const result=await this.linked(actor,session);
    ensure(result?.device_id===device&&!result.revoked,'FORBIDDEN');
    return {deviceId:device,lastSeen:result.last_seen};
  }
  async heartbeat(actor,session,p){
    ensure(valid(p.deviceId),'INVALID_ID');
    const linked=await this.linked(actor,session);
    ensure(linked?.device_id===p.deviceId&&!linked.revoked,'FORBIDDEN');
    const now=this.now();
    if(linked.last_seen<=now-HEARTBEAT_MS)await this.stmt('UPDATE bb_devices SET last_seen=? WHERE account_id=? AND device_id=? AND revoked=0',now,actor,p.deviceId).run();
    return {deviceId:p.deviceId,lastSeen:Math.max(linked.last_seen,linked.last_seen<=now-HEARTBEAT_MS?now:0)};
  }
  async list(actor,p){
    const after=p.after??'';ensure(after===''||valid(after),'INVALID_CURSOR');
    const rows=(await this.stmt('SELECT device_id,created_at,last_seen,revoked FROM bb_devices WHERE account_id=? AND device_id>? ORDER BY device_id LIMIT 101',actor,after).run()).results;
    const now=this.now(),page=rows.slice(0,100);
    return {devices:page.map(d=>({deviceId:d.device_id,createdAt:d.created_at,lastSeen:d.last_seen,revoked:!!d.revoked,active:!d.revoked&&d.last_seen>now-DEVICE_INACTIVE_MS})),after:page.at(-1)?.device_id??after,hasMore:rows.length>100};
  }
  async unlink(actor,p){
    ensure(valid(p.deviceId),'INVALID_ID');
    const found=await this.stmt('SELECT 1 ok FROM bb_devices WHERE account_id=? AND device_id=?',actor,p.deviceId).first();
    ensure(found,'FORBIDDEN');
    await this.db.batch([
      this.stmt('UPDATE bb_devices SET revoked=1 WHERE account_id=? AND device_id=?',actor,p.deviceId),
      this.stmt('DELETE FROM bb_sessions WHERE token_hash IN (SELECT token_hash FROM bb_device_sessions WHERE account_id=? AND device_id=?)',actor,p.deviceId)
    ]);
    return {deviceId:p.deviceId,revoked:true};
  }
}
