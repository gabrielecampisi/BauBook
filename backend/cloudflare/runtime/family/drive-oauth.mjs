import {createHash} from 'node:crypto';
import {ensure,hash,secret,isSecret} from './security.mjs';
const SCOPE='https://www.googleapis.com/auth/drive.file';
const TTL=10*60_000;
export class DriveOAuthFlow {
  constructor(db,drive,{provider,vault,clientId,redirectUri,now=Date.now,allowLoopback=false}){
    const u=new URL(redirectUri);
    ensure((u.protocol==='https:'||allowLoopback&&u.protocol==='http:'&&['127.0.0.1','localhost'].includes(u.hostname))&&
      u.pathname==='/v1/drive/callback'&&!u.search&&!u.hash&&!u.username&&!u.password&&typeof clientId==='string'&&clientId.length>0,'DRIVE_NOT_CONFIGURED');
    this.db=db;this.drive=drive;this.provider=provider;this.vault=vault;this.clientId=clientId;this.redirectUri=u.href;this.now=now;
  }
  stmt(sql,...args){return this.db.prepare(sql).bind(...args);}
  row(key){return this.stmt('SELECT * FROM bb_drive_oauth WHERE state_hash=?',key).first();}
  seal(value,row,label){return this.vault.seal(value,row.family_id,row.owner_id,row.state_hash+':'+label);}
  open(value,row,label){return this.vault.open(value,row.family_id,row.owner_id,row.state_hash+':'+label);}
  async start(actor,session,device,family){
    await this.drive.family.owner(family,actor);
    const prior=await this.drive.row(family);
    ensure(!prior||prior.drive_identity,'DRIVE_RECONNECT_UNAVAILABLE');
    const state=secret(),verifier=secret(),key=hash(state),expiry=this.now()+TTL;
    const r={family_id:family,owner_id:actor,state_hash:key};
    await this.db.batch([
      this.stmt('DELETE FROM bb_drive_oauth WHERE expires_at<=? OR (family_id=? AND owner_id=?)',this.now(),family,actor),
      this.stmt("INSERT INTO bb_drive_oauth VALUES(?,?,?,?,?,?,NULL,'pending',?)",key,family,actor,hash(session),device,this.seal(verifier,r,'pkce'),expiry)
    ]);
    const url=new URL('https://accounts.google.com/o/oauth2/v2/auth');
    url.search=new URLSearchParams({client_id:this.clientId,redirect_uri:this.redirectUri,response_type:'code',scope:SCOPE,access_type:'offline',prompt:'consent select_account',state,code_challenge:createHash('sha256').update(verifier).digest('base64url'),code_challenge_method:'S256'}).toString();
    return {authorizationUrl:url.href,state,expiresAt:expiry};
  }
  // Browser callback has no BauBook bearer. It may only stage a code, never
  // connect a Drive or invoke OAuth token exchange. Exact session must finish.
  async callback({state,code,error}){
    ensure(isSecret(state),'DRIVE_INVALID_STATE');
    const r=await this.row(hash(state));
    ensure(r?.phase==='pending'&&r.expires_at>this.now(),'DRIVE_INVALID_STATE');
    ensure((typeof code==='string'&&code.length>0&&code.length<=4096&&error===undefined)||
      (code===undefined&&error==='access_denied'),'DRIVE_INVALID_STATE');
    const updated=await this.stmt("UPDATE bb_drive_oauth SET code=?,phase=? WHERE state_hash=? AND phase='pending' AND expires_at>?",
      code?this.seal(code,r,'code'):null,code?'returned':'denied',r.state_hash,this.now()).run();
    ensure(updated.meta.changes===1,'DRIVE_INVALID_STATE');
    return {received:true};
  }
  async finish(actor,session,device,family,state){
    await this.drive.family.owner(family,actor);
    ensure(isSecret(state),'DRIVE_INVALID_STATE');
    const r=await this.row(hash(state));
    ensure(r&&r.family_id===family&&r.owner_id===actor&&r.session_hash===hash(session)&&r.device_id===device&&r.expires_at>this.now(),'DRIVE_INVALID_STATE');
    if(r.phase==='pending')return {state:'pending'};
    if(r.phase==='denied')return {state:'denied'};
    ensure(r.phase==='returned','DRIVE_INVALID_STATE');
    // Consume first. If exchange result is uncertain, start fresh, no replay.
    const taken=await this.stmt("UPDATE bb_drive_oauth SET phase='consumed',code=NULL,verifier='' WHERE state_hash=? AND phase='returned'",r.state_hash).run();
    ensure(taken.meta.changes===1,'DRIVE_INVALID_STATE');
    const token=await this.provider.exchange({code:this.open(r.code,r,'code'),verifier:this.open(r.verifier,r,'pkce'),redirectUri:this.redirectUri});
    await this.drive.connectVerified(actor,family,token);
    return {state:'connected',mode:'drive'};
  }
}
