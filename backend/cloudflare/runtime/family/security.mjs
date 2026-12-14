import { randomBytes, createHash } from 'node:crypto';
export class FamilyError extends Error {
  constructor(code) { super(code); this.code=code; }
}
export const ensure=(predicate,code)=>{if(!predicate) throw new FamilyError(code);};
export const isId=v=>typeof v==='string'&&/^[a-zA-Z0-9_-]{1,128}$/.test(v);
export const isProvider=v=>v==='google'||v==='apple';
export const secret=()=>randomBytes(32).toString('base64url');
export const id=()=>randomBytes(16).toString('hex');
export const isSecret=v=>typeof v==='string'&&/^[A-Za-z0-9_-]{43}$/.test(v);
export const hash=v=>createHash('sha256').update(v).digest('hex');
