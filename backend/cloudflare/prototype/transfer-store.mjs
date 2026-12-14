/** F0.1 local SQLite implementation of the shared F0 contract. */
import { DatabaseSync } from 'node:sqlite';
import { TransferCore } from '../runtime/transfer-core.mjs';
export { LIMITS, TransferError, sha256 } from '../runtime/transfer-core.mjs';

export class TransferStore extends TransferCore {
  constructor(path = ':memory:', options = {}) {
    const db = new DatabaseSync(path);
    db.exec('PRAGMA foreign_keys=ON');
    const driver = {
      exec: sql => db.exec(sql),
      get: (sql, ...args) => db.prepare(sql).get(...args),
      all: (sql, ...args) => db.prepare(sql).all(...args),
      run: (sql, ...args) => db.prepare(sql).run(...args),
      tx: fn => {
        db.exec('BEGIN IMMEDIATE');
        try { const value = fn(); db.exec('COMMIT'); return value; }
        catch (error) { db.exec('ROLLBACK'); throw error; }
      },
    };
    try { super(driver, options); }
    catch (error) { db.close(); throw error; }
    this.db = db;
  }
  close() { this.db.close(); }
}
