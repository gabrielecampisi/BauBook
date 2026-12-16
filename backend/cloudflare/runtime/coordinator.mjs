import { TransferCore, TransferError, LIMITS } from './transfer-core.mjs';
import { durableSqlDriver } from './sql-driver.mjs';

/**
 * Single private F0 coordinator: global and per-family quota reservations and bytes
 * share one SQLite transaction. A later sharded design needs distributed reservation
 * fencing and reconciliation; do not assume one independent object per family can
 * enforce the global quota. Caller must provide a server-verified identity in F1.
 */
export class TransferCoordinatorEngine {
  #queue = Promise.resolve();
  constructor(storage, options = {}) {
    this.storage = storage;
    this.now = options.now ?? Date.now;
    this.core = new TransferCore(durableSqlDriver(storage), options);
  }
  #serialize(fn) {
    const task = this.#queue.then(fn);
    this.#queue = task.catch(()=>{});
    return task;
  }
  async #ensureAlarmBefore(deadline) {
    const current = await this.storage.getAlarm();
    if (current === null || current > deadline) await this.storage.setAlarm(deadline);
  }
  async #scheduleNext() {
    const next = this.core.nextExpiry();
    const current = await this.storage.getAlarm();
    if (next === null) {
      if (current !== null) await this.storage.deleteAlarm();
    } else {
      // Old alarms after a clock jump are safe; ensure the next wake is not in the distant past.
      const target = Math.max(this.now(), next);
      if (current !== target) await this.storage.setAlarm(target);
    }
  }
  /** Only a trusted provisioning service may call this method; no client route. */
  configureFamily(family, config) {
    return this.#serialize(async()=>{
      try { this.core.sweep(); this.core.configureFamily(family,config); }
      finally { await this.#scheduleNext(); }
    });
  }
  invoke(actor, action, payload = {}) {
    return this.#serialize(async()=>{
      if (!actor || typeof actor.user !== 'string' || typeof actor.family !== 'string') throw new TransferError('FORBIDDEN');
      // Identity must never be taken from a client-controlled payload.
      const params = {...payload, family:actor.family, user:actor.user, sender:actor.user, device:actor.device,binding:actor.binding};
      try {
        switch (action) {
          case 'begin':
            // Persist a safety alarm before reserving any bytes; if the process is
            // interrupted after SQL commit, the reservation cannot expire unnoticed.
            await this.#ensureAlarmBefore(this.now()+(this.core.limits.uploadMs ?? LIMITS.uploadMs));
            return this.core.begin(params);
          case 'putChunk': return this.core.putChunk(params);
          case 'commit': return this.core.commit(params);
          case 'readChunk': { const data=this.core.readChunk(params); return Uint8Array.from(data); }
          case 'acknowledge': return this.core.acknowledge(params);
          case 'status': return this.core.status(params);
          case 'changes': return this.core.changes(params);
          case 'quota': return this.core.quota(params);
          default: throw new TransferError('UNKNOWN_ACTION');
        }
      } finally { await this.#scheduleNext(); }
    });
  }
  pruneBindings(family,ids) {
    return this.#serialize(async()=>{try{this.core.sweep();this.core.supersede(family,ids);}finally{await this.#scheduleNext();}});
  }
  alarm() {
    return this.#serialize(async()=>{
      // Arm a safety wake before cleanup in case the isolate dies before rescheduling.
      // A subsequent retry or the next operation reconciles the schedule.
      await this.#ensureAlarmBefore(this.now()+60_000);
      try { return this.core.sweep(); }
      finally { await this.#scheduleNext(); }
    });
  }
}
