/** Shared F0 transfer contract. No HTTP interface, identity is supplied by trusted caller. */
import { Buffer } from 'node:buffer';
import { createHash } from 'node:crypto';

export const LIMITS = Object.freeze({
  familyBytes: 100_000_000, globalBytes: 4_000_000_000,
  fileBytes: 20_000_000, chunkBytes: 512_000,
  retentionMs: 7 * 24 * 60 * 60 * 1000, uploadMs: 30 * 60 * 1000,
});
export class TransferError extends Error {
  constructor(code) { super(code); this.code = code; }
}
const requireThat = (condition, code) => { if (!condition) throw new TransferError(code); };
const digest = bytes => createHash('sha256').update(bytes).digest('hex');
const isId = v => typeof v === 'string' && /^[a-zA-Z0-9_-]{1,128}$/.test(v);
const isDevice = v => typeof v === 'string' && /^[a-f0-9]{32}$/.test(v);
const principal = (user, device) => {
  requireThat(isId(user) && (device === undefined || isDevice(device)), 'FORBIDDEN');
  return device === undefined ? user : user+':'+device;
};
const isHash = v => typeof v === 'string' && /^[a-f0-9]{64}$/.test(v);

export class TransferCore {
  constructor(driver, { now = Date.now, limits = {} } = {}) {
    this.now = now;
    this.limits = { ...LIMITS, ...limits };
    for (const value of Object.values(this.limits)) requireThat(Number.isSafeInteger(value) && value > 0, 'INVALID_LIMIT');
    this.driver = driver;
    this.driver.exec(`      CREATE TABLE IF NOT EXISTS families(id TEXT PRIMARY KEY, config TEXT NOT NULL);
      CREATE TABLE IF NOT EXISTS transfers(
        family TEXT NOT NULL REFERENCES families(id), id TEXT NOT NULL,
        animal TEXT NOT NULL, sender TEXT NOT NULL, bytes INTEGER NOT NULL,
        sha TEXT NOT NULL, chunk_size INTEGER NOT NULL, state TEXT NOT NULL,
        expires INTEGER NOT NULL, recipients TEXT NOT NULL, received TEXT NOT NULL,
        PRIMARY KEY(family,id));
      CREATE TABLE IF NOT EXISTS chunks(
        family TEXT NOT NULL, transfer TEXT NOT NULL, idx INTEGER NOT NULL, data BLOB NOT NULL,
        PRIMARY KEY(family,transfer,idx),
        FOREIGN KEY(family,transfer) REFERENCES transfers(family,id));
      CREATE TABLE IF NOT EXISTS transfer_bindings(
        family TEXT NOT NULL, transfer TEXT NOT NULL, scope_id INTEGER NOT NULL,
        record_key TEXT NOT NULL, revision INTEGER NOT NULL, binding TEXT NOT NULL,
        PRIMARY KEY(family,transfer),
        FOREIGN KEY(family,transfer) REFERENCES transfers(family,id));
      CREATE INDEX IF NOT EXISTS transfer_binding_version ON transfer_bindings(family,scope_id,record_key,revision);
      CREATE INDEX IF NOT EXISTS transfer_state ON transfers(state,expires);
      CREATE INDEX IF NOT EXISTS transfer_family_state ON transfers(family,state);
      CREATE TABLE IF NOT EXISTS transfer_events(
        seq INTEGER PRIMARY KEY AUTOINCREMENT, family TEXT NOT NULL, transfer TEXT NOT NULL,
        animal TEXT NOT NULL, audience TEXT NOT NULL, payload TEXT NOT NULL);
      CREATE INDEX IF NOT EXISTS transfer_events_family_seq ON transfer_events(family,seq);`);
  }
  tx(fn) { return this.driver.tx(fn); }
  get(sql, ...args) { return this.driver.get(sql, ...args); }
  all(sql, ...args) { return this.driver.all(sql, ...args); }
  run(sql, ...args) { return this.driver.run(sql, ...args); }
  nextExpiry() {
    return this.get("SELECT MIN(expires) next FROM transfers WHERE state IN ('uploading','ready')").next;
  }
  family(id) { return JSON.parse(this.get('SELECT config FROM families WHERE id=?', id)?.config ?? 'null'); }
  member(config, identity) {
    if (!config || typeof identity !== 'string') return null;
    const [user, device, ...extra] = identity.split(':');
    if (extra.length || !isId(user)) return null;
    const m=config.members.find(m=>m.id===user);
    if (!m || (config.deviceMode ? !isDevice(device)||!m.devices.some(d=>d.id===device) : device!==undefined)) return null;
    return m;
  }
  permission(config, identity, animal) {
    return this.member(config,identity)?.animals.find(a => a.id === animal)?.role ?? null;
  }
  authorize(family, user, animal, write = false) {
    requireThat(isId(family) && isId(animal), 'INVALID_ID');
    const config = this.family(family);
    const role = this.permission(config, user, animal);
    requireThat(config?.active && role && (!write || role === 'write'), 'FORBIDDEN');
    return config;
  }
  /** Trusted provisioning fixture; never expose as a client endpoint. */
  configureFamily(id, { active, members, deviceMode=false }) {
    requireThat(isId(id) && typeof active === 'boolean' && typeof deviceMode === 'boolean' && Array.isArray(members) && members.length <= 6, 'INVALID_FAMILY');
    const ids = new Set();
    const safe = members.map(m => {
      requireThat(isId(m.id) && !ids.has(m.id) && Array.isArray(m.animals), 'INVALID_MEMBER'); ids.add(m.id);
      const animals = new Set();
      const devices = new Set();
      requireThat(!deviceMode||Array.isArray(m.devices),'INVALID_MEMBER');
      return { id: m.id, animals: m.animals.map(a => {
        requireThat(isId(a.id) && !animals.has(a.id) && ['read','write'].includes(a.role), 'INVALID_PERMISSION'); animals.add(a.id);
        return { id: a.id, role: a.role };
      }), ...(deviceMode ? {devices:m.devices.map(d=>{
        requireThat(isDevice(d.id)&&!devices.has(d.id)&&typeof d.active==='boolean','INVALID_DEVICE');devices.add(d.id);return {id:d.id,active:d.active};
      })}: {}) };
    });
    this.tx(() => {
      const oldConfig=this.family(id);
      const config = { active, members: safe, ...(deviceMode?{deviceMode:true}:{}) };
      // A family cannot silently switch principal formats while reservations exist.
      requireThat(!oldConfig||!!oldConfig.deviceMode===deviceMode||!this.get("SELECT 1 n FROM transfers WHERE family=? AND state IN ('uploading','ready') LIMIT 1",id),'TRANSFER_MODE_CONFLICT');
      this.run('INSERT INTO families VALUES (?,?) ON CONFLICT(id) DO UPDATE SET config=excluded.config', id, JSON.stringify(config));
      for (const t of this.all("SELECT * FROM transfers WHERE family=? AND state IN ('uploading','ready')", id)) {
        const prior = JSON.parse(t.recipients);
        const recipients = prior.filter(u => this.permission(config, u, t.animal));
        // Revocation removes the recipient from this transfer permanently. No new recipient is silently added.
        this.run('UPDATE transfers SET recipients=? WHERE family=? AND id=?', JSON.stringify(recipients), id, t.id);
        if (t.state === 'uploading' && this.permission(config,t.sender,t.animal) !== 'write') this.finish(t, 'cancelled');
        else if (t.state === 'ready' && recipients.every(u => JSON.parse(t.received).includes(u))) this.finish(t, 'delivered');
        else if (deviceMode && t.state === 'ready' && recipients.length!==prior.length) this.recordEvent(this.entry(id,t.id));
      }
    });
  }
  entry(family, id) {
    requireThat(isId(family) && isId(id), 'INVALID_ID');
    const t = this.get('SELECT * FROM transfers WHERE family=? AND id=?', family, id);
    requireThat(t, 'NOT_FOUND'); return t;
  }
  bindingFor(family,id) {
    return JSON.parse(this.get('SELECT binding FROM transfer_bindings WHERE family=? AND transfer=?',family,id)?.binding??'null');
  }
  activeBindings(family) {
    return this.all(`SELECT t.id,t.animal,t.sha,t.bytes,b.binding FROM transfers t JOIN transfer_bindings b ON b.family=t.family AND b.transfer=t.id
      WHERE t.family=? AND t.state IN ('uploading','ready') ORDER BY t.id`,family).map(r=>({...r,binding:JSON.parse(r.binding)}));
  }
  supersede(family,ids) {
    this.tx(()=>{for(const id of ids){const t=this.entry(family,id);if(t.state==='ready'||t.state==='uploading')this.finish(t,'superseded');}});
  }
  finish(t, state) {
    this.run('DELETE FROM chunks WHERE family=? AND transfer=?', t.family, t.id);
    this.run('UPDATE transfers SET state=? WHERE family=? AND id=?', state, t.family, t.id);
    this.recordEvent(this.entry(t.family,t.id));
  }
  recordEvent(t) {
    this.run('INSERT INTO transfer_events(family,transfer,animal,audience,payload) VALUES (?,?,?,?,?)',
      t.family,t.id,t.animal,JSON.stringify([t.sender,...JSON.parse(t.recipients)]),JSON.stringify(this.summary(t)));
  }
  /** Cursor is the last scanned server sequence for this family. Persist independently per device. */
  changes({family,user,device,after=0,limit=100}) {
    user=principal(user,device);
    requireThat(isId(family)&&Number.isSafeInteger(after)&&after>=0&&Number.isSafeInteger(limit)&&limit>0&&limit<=100,'INVALID_CURSOR');
    this.sweep();
    const config=this.family(family);
    requireThat(config?.active&&this.member(config,user),'FORBIDDEN');
    const rows=this.all('SELECT * FROM transfer_events WHERE family=? AND seq>? ORDER BY seq LIMIT ?',family,after,limit+1);
    const page=rows.slice(0,limit);
    const changes=page.filter(r=>{ const t=this.entry(family,r.transfer); return JSON.parse(r.audience).includes(user)&&this.permission(config,user,r.animal)&&(t.sender===user||JSON.parse(t.recipients).includes(user)); }).map(r=>({revision:r.seq,...JSON.parse(r.payload),...(config.deviceMode?this.delivery(this.entry(family,r.transfer),user):{})}));
    return {changes,cursor:page.at(-1)?.seq??after,hasMore:rows.length>limit};
  }
  sweep() {
    return this.tx(() => {
      const expired = this.all("SELECT * FROM transfers WHERE state IN ('uploading','ready') AND expires<=?", this.now());
      for (const t of expired) this.finish(t, 'expired');
      return expired.length;
    });
  }
  usage(family) {
    const active = "state IN ('uploading','ready')";
    return {
      familyBytes: this.get(`SELECT COALESCE(SUM(bytes),0) n FROM transfers WHERE ${active} AND family=?`, family).n,
      globalBytes: this.get(`SELECT COALESCE(SUM(bytes),0) n FROM transfers WHERE ${active}`).n,
    };
  }
  quota({family,user,device}) {
    user=principal(user,device);this.sweep();const config=this.family(family);
    requireThat(config?.active&&this.member(config,user),'FORBIDDEN');
    const used=this.usage(family).familyBytes,limit=this.limits.familyBytes;
    return {usedBytes:used,limitBytes:limit,availableBytes:Math.max(0,limit-used),nearLimit:used>=limit*0.8};
  }
  begin({ family, id, animal, sender, device, bytes, sha, binding }) {
    sender=principal(sender,device);
    requireThat(isId(id) && isHash(sha) && Number.isSafeInteger(bytes) && bytes > 0 && bytes <= this.limits.fileBytes, 'INVALID_FILE');
    this.sweep();
    return this.tx(() => {
      const config = this.authorize(family, sender, animal, true);
      const old = this.get('SELECT * FROM transfers WHERE family=? AND id=?', family, id);
      if (old) {
        requireThat(old.sender===sender && old.animal===animal && old.bytes===bytes && old.sha===sha && JSON.stringify(this.bindingFor(family,id))===JSON.stringify(binding??null), 'TRANSFER_CONFLICT');
        return this.response(old,sender);
      }
      const recipients = config.members.flatMap(m=>config.deviceMode?m.devices.filter(d=>d.active).map(d=>principal(m.id,d.id)):[m.id]).filter(u=>u!==sender&&this.permission(config,u,animal));
      requireThat(recipients.length > 0, 'NO_RECIPIENTS');
      if(binding){
        requireThat(Number.isSafeInteger(binding.scopeId)&&binding.scopeId>0&&isHash(binding.recordKey)&&Number.isSafeInteger(binding.revision)&&binding.revision>0,'INVALID_BINDING');
        const duplicate=this.get(`SELECT 1 n FROM transfer_bindings b JOIN transfers t ON t.family=b.family AND t.id=b.transfer
          WHERE b.family=? AND b.scope_id=? AND b.record_key=? AND b.revision=? AND t.state IN ('uploading','ready') LIMIT 1`,family,binding.scopeId,binding.recordKey,binding.revision);
        requireThat(!duplicate,'BINDING_CONFLICT');
        requireThat(this.get("SELECT count(*) n FROM transfers WHERE family=? AND state IN ('uploading','ready')",family).n<200,'FAMILY_QUOTA');
      }
      const used = this.usage(family);
      requireThat(used.familyBytes + bytes <= this.limits.familyBytes, 'FAMILY_QUOTA');
      requireThat(used.globalBytes + bytes <= this.limits.globalBytes, 'GLOBAL_QUOTA');
      this.run('INSERT INTO transfers VALUES (?,?,?,?,?,?,?,?,?,?,?)', family,id,animal,sender,bytes,sha,
        this.limits.chunkBytes,'uploading',this.now()+this.limits.uploadMs,JSON.stringify(recipients),'[]');
      if(binding)this.run('INSERT INTO transfer_bindings VALUES (?,?,?,?,?,?)',family,id,binding.scopeId,binding.recordKey,binding.revision,JSON.stringify(binding));
      return this.response(this.entry(family,id),sender);
    });
  }
  putChunk({ family,id,user,device,index,data }) {
    user=principal(user,device);
    this.sweep();
    return this.tx(() => {
      const t = this.entry(family,id); this.authorize(family,user,t.animal,true);
      requireThat(t.sender===user,'FORBIDDEN'); requireThat(t.state==='uploading','NOT_UPLOADING');
      requireThat(Number.isSafeInteger(index) && index>=0 && index<Math.ceil(t.bytes/t.chunk_size), 'INVALID_CHUNK');
      requireThat(data instanceof Uint8Array && data.byteLength===Math.min(t.chunk_size,t.bytes-index*t.chunk_size), 'INVALID_CHUNK');
      const existing=this.get('SELECT data FROM chunks WHERE family=? AND transfer=? AND idx=?',family,id,index);
      if(existing) { requireThat(Buffer.from(existing.data).equals(Buffer.from(data)),'CHUNK_CONFLICT'); return; }
      this.run('INSERT INTO chunks VALUES (?,?,?,?)',family,id,index,data);
    });
  }
  commit({family,id,user,device}) {
    user=principal(user,device);
    this.sweep();
    return this.tx(() => {
      const t=this.entry(family,id); this.authorize(family,user,t.animal,true); requireThat(t.sender===user,'FORBIDDEN');
      if(t.state==='ready'||t.state==='delivered') return this.response(t,user);
      requireThat(t.state==='uploading','NOT_UPLOADING');
      const chunks=this.all('SELECT idx,data FROM chunks WHERE family=? AND transfer=? ORDER BY idx',family,id);
      requireThat(chunks.length===Math.ceil(t.bytes/t.chunk_size),'INCOMPLETE_UPLOAD');
      const hash=createHash('sha256'); let size=0;
      for(const [i,c] of chunks.entries()) { requireThat(c.idx===i,'INCOMPLETE_UPLOAD'); const bytes=Buffer.from(c.data); size+=bytes.length; hash.update(bytes); }
      requireThat(size===t.bytes && hash.digest('hex')===t.sha,'CHECKSUM_MISMATCH');
      if(JSON.parse(t.recipients).length===0) this.finish(t,'delivered');
      else {
        this.run("UPDATE transfers SET state='ready', expires=? WHERE family=? AND id=?",this.now()+this.limits.retentionMs,family,id);
        this.recordEvent(this.entry(family,id));
      }
      return this.response(this.entry(family,id),user);
    });
  }
  readChunk({family,id,user,device,index}) {
    user=principal(user,device);
    this.sweep();
    const t=this.entry(family,id); this.authorize(family,user,t.animal);
    requireThat(JSON.parse(t.recipients).includes(user),'FORBIDDEN'); requireThat(t.state==='ready','NOT_AVAILABLE');
    requireThat(Number.isSafeInteger(index) && index>=0 && index<Math.ceil(t.bytes/t.chunk_size),'INVALID_CHUNK');
    const c=this.get('SELECT data FROM chunks WHERE family=? AND transfer=? AND idx=?',family,id,index);
    requireThat(c,'NOT_AVAILABLE'); return Buffer.from(c.data);
  }
  /** Client ACK asserts a complete, checksum-verified local save; not a proof of physical persistence. */
  acknowledge({family,id,user,device,sha}) {
    user=principal(user,device);
    this.sweep();
    return this.tx(() => {
      const t=this.entry(family,id); this.authorize(family,user,t.animal);
      requireThat(JSON.parse(t.recipients).includes(user),'FORBIDDEN'); requireThat(sha===t.sha,'CHECKSUM_MISMATCH');
      const received=JSON.parse(t.received);
      if(received.includes(user)) return this.response(t,user);
      requireThat(t.state==='ready','NOT_AVAILABLE');
      received.push(user); this.run('UPDATE transfers SET received=? WHERE family=? AND id=?',JSON.stringify(received),family,id);
      if(JSON.parse(t.recipients).every(u=>received.includes(u))) this.finish(t,'delivered');
      else this.recordEvent(this.entry(family,id));
      return this.response(this.entry(family,id),user);
    });
  }
  status({family,id,user,device}) {
    user=principal(user,device);
    this.sweep();
    const t=this.entry(family,id); this.authorize(family,user,t.animal);
    requireThat(t.sender===user||JSON.parse(t.recipients).includes(user),'FORBIDDEN'); return this.response(t,user);
  }
  delivery(t,user) {
    return {animal:t.animal, currentState:t.state, sender:t.sender===user, acknowledged:JSON.parse(t.received).includes(user)};
  }
  response(t,user) {
    return {...this.summary(t), ...(user.includes(':')?this.delivery(t,user):{})};
  }
  summary(t) {
    const recipients=JSON.parse(t.recipients), received=JSON.parse(t.received);
    const binding=this.bindingFor(t.family,t.id);
    return { id:t.id, ...(binding?{binding}:{}), state:t.state, bytes:t.bytes, chunkBytes:t.chunk_size, sha:t.sha, expiresAt:t.expires,
      recipients:recipients.length, received:recipients.filter(u=>received.includes(u)).length };
  }
}
export { digest as sha256 };
