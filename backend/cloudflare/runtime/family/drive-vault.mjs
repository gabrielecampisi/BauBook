import {createCipheriv,createDecipheriv,randomBytes} from 'node:crypto';
import {Buffer} from 'node:buffer';
import {ensure,FamilyError} from './security.mjs';

// Key supplied by a future secret binding, never by D1 or clients.
export class DriveVault {
  constructor(key){
    ensure(typeof key==='string'&&/^[a-f0-9]{64}$/i.test(key),'DRIVE_NOT_CONFIGURED');
    this.key=Buffer.from(key,'hex');
  }
  aad(family,owner,generation){return Buffer.from(JSON.stringify(['baubook-drive-v1',family,owner,generation]));}
  seal(value,family,owner,generation){
    ensure(typeof value==='string'&&value.length>0&&value.length<=8192,'DRIVE_INVALID_CREDENTIAL');
    const nonce=randomBytes(12),c=createCipheriv('aes-256-gcm',this.key,nonce);
    c.setAAD(this.aad(family,owner,generation));
    return Buffer.concat([nonce,c.update(value,'utf8'),c.final(),c.getAuthTag()]).toString('base64url');
  }
  open(value,family,owner,generation){
    try{
      const data=Buffer.from(value,'base64url');
      ensure(data.length>28,'DRIVE_CREDENTIAL_INVALID');
      const d=createDecipheriv('aes-256-gcm',this.key,data.subarray(0,12));
      d.setAAD(this.aad(family,owner,generation));d.setAuthTag(data.subarray(-16));
      return Buffer.concat([d.update(data.subarray(12,-16)),d.final()]).toString('utf8');
    }catch{throw new FamilyError('DRIVE_CREDENTIAL_INVALID');}
  }
}
