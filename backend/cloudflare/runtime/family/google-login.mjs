import {providerFetch} from './provider-fetch.mjs';
import {createHash,createCipheriv,createDecipheriv,randomBytes,timingSafeEqual} from 'node:crypto';
import {Buffer} from 'node:buffer';
import {ensure,FamilyError,hash,secret,isSecret} from './security.mjs';
import {IdentityService} from './identity.mjs';
import {createOidcVerifier} from './oidc-verifier.mjs';

export const GOOGLE_CALLBACK='/v1/auth/google/callback';
const pkce=value=>createHash('sha256').update(value).digest('base64url');
const matches=(a,b)=>typeof a==='string'&&typeof b==='string'&&a.length===b.length&&timingSafeEqual(Buffer.from(a),Buffer.from(b));
export class GoogleLogin {
  constructor(db,{clientId,clientSecret,redirectUri,vaultKey,now=Date.now,fetcher=providerFetch,verifier}){
    const u=new URL(redirectUri);
    ensure(u.protocol==='https:'&&u.pathname===GOOGLE_CALLBACK&&!u.search&&!u.hash&&!u.username&&!u.password&&typeof clientId==='string'&&clientId.endsWith('.apps.googleusercontent.com')&&typeof clientSecret==='string'&&clientSecret.length>0&&/^[a-f0-9]{64}$/.test(vaultKey??''),'AUTH_NOT_CONFIGURED');
    this.db=db;this.clientId=clientId;this.clientSecret=clientSecret;this.redirectUri=u.href;this.key=Buffer.from(vaultKey,'hex');this.now=now;this.fetcher=fetcher;
    this.identity=new IdentityService(db,{now,verifier:verifier??createOidcVerifier({audiences:{google:[clientId]},now,fetcher})});
  }
  stmt(sql,...args){return this.db.prepare(sql).bind(...args);}
  row(state){return this.stmt('SELECT * FROM bb_google_login WHERE state_hash=?',hash(state)).first();}
  seal(code,stateHash){
    const iv=randomBytes(12),c=createCipheriv('aes-256-gcm',this.key,iv);
    c.setAAD(Buffer.from('baubook-google-login-v1:'+stateHash));
    return Buffer.concat([iv,c.update(code,'utf8'),c.final(),c.getAuthTag()]).toString('base64url');
  }
  open(sealed,stateHash){
    const b=Buffer.from(sealed,'base64url'),d=createDecipheriv('aes-256-gcm',this.key,b.subarray(0,12));
    d.setAAD(Buffer.from('baubook-google-login-v1:'+stateHash));d.setAuthTag(b.subarray(-16));
    return Buffer.concat([d.update(b.subarray(12,-16)),d.final()]).toString('utf8');
  }
  async start(proof){
    ensure(isSecret(proof),'INVALID_REQUEST');
    const state=secret(),challenge=await this.identity.challenge('google'),expiry=challenge.expiresAt;
    await this.db.batch([
      this.stmt('DELETE FROM bb_google_login WHERE expires_at<=?',this.now()),
      this.stmt('DELETE FROM bb_login_challenges WHERE expires_at<=?',this.now()),
      this.stmt("INSERT INTO bb_google_login VALUES(?,?,?,'pending',NULL,?)",hash(state),proof,challenge.nonce,expiry)
    ]);
    const url=new URL('https://accounts.google.com/o/oauth2/v2/auth');
    url.search=new URLSearchParams({client_id:this.clientId,redirect_uri:this.redirectUri,response_type:'code',scope:'openid',access_type:'online',prompt:'select_account',state,nonce:challenge.nonce,code_challenge:proof,code_challenge_method:'S256'}).toString();
    return {state,authorizationUrl:url.href,expiresAt:expiry};
  }
  async callback({state,code,error}){
    ensure(isSecret(state),'INVALID_STATE');
    ensure((typeof code==='string'&&code.length>0&&code.length<=4096&&error===undefined)||(code===undefined&&error==='access_denied'),'INVALID_STATE');
    const result=await this.stmt("UPDATE bb_google_login SET phase=?,sealed_code=? WHERE state_hash=? AND phase='pending' AND expires_at>? RETURNING state_hash",code?'returned':'denied',code?this.seal(code,hash(state)):null,hash(state),this.now()).first();
    ensure(result,'INVALID_STATE');
  }
  async authorized(state,verifier){
    ensure(isSecret(state)&&isSecret(verifier),'INVALID_STATE');
    const row=await this.row(state);
    ensure(row&&row.expires_at>this.now()&&matches(row.proof_hash,pkce(verifier)),'INVALID_STATE');
    return row;
  }
  async cancel(state,verifier){
    const row=await this.authorized(state,verifier);
    await this.stmt("UPDATE bb_google_login SET phase='consumed',sealed_code=NULL WHERE state_hash=? AND phase IN ('pending','returned','denied')",row.state_hash).run();
    return {state:'cancelled'};
  }
  async finish(state,verifier){
    const row=await this.authorized(state,verifier);
    if(row.phase==='pending')return {state:'pending'};
    if(row.phase==='denied')return {state:'denied'};
    ensure(row.phase==='returned','INVALID_STATE');
    // Consume on a compare-and-set BEFORE exchange, never retry uncertain codes.
    const taken=await this.stmt("UPDATE bb_google_login SET phase='consumed',sealed_code=NULL WHERE state_hash=? AND phase='returned' AND expires_at>? RETURNING state_hash",row.state_hash,this.now()).first();
    ensure(taken,'INVALID_STATE');
    let code;
    try{code=this.open(row.sealed_code,row.state_hash);}
    catch{throw new FamilyError('GOOGLE_CODE_DECRYPT_FAILED');}
    let response;
    try{
      response=await this.fetcher('https://oauth2.googleapis.com/token',{method:'POST',redirect:'manual',signal:AbortSignal.timeout(15000),headers:{'Content-Type':'application/x-www-form-urlencoded'},body:new URLSearchParams({client_id:this.clientId,client_secret:this.clientSecret,redirect_uri:this.redirectUri,grant_type:'authorization_code',code,code_verifier:verifier}).toString()});
    }catch(error){
      // Classify only fixed categories; never return the exception text.
      const message=typeof error?.message==='string'?error.message:'';
      const reason=/illegal invocation/i.test(message)?'GOOGLE_TOKEN_FETCH_BINDING':
        error?.name==='TimeoutError'||error?.name==='AbortError'?'GOOGLE_TOKEN_FETCH_TIMEOUT':
        error?.name==='TypeError'?'GOOGLE_TOKEN_FETCH_TYPE_ERROR':'GOOGLE_TOKEN_REQUEST_FAILED';
      throw new FamilyError(reason);
    }
    // Older Workers compatibility dates reject redirect:'error' before fetch.
    // Manual mode plus explicit 3xx rejection is equally fail-closed.
    ensure(response.status<300||response.status>=400,'GOOGLE_TOKEN_REDIRECT_DENIED');
    let body;
    try{
      const reader=response.body.getReader(),parts=[];let total=0;
      try{for(;;){const {done,value}=await reader.read();if(done)break;total+=value.length;ensure(total<=64000,'GOOGLE_TOKEN_RESPONSE_INVALID');parts.push(Buffer.from(value));}}finally{await reader.cancel().catch(()=>{});reader.releaseLock();}
      body=JSON.parse(Buffer.concat(parts).toString('utf8'));
    }catch{throw new FamilyError(response.ok?'GOOGLE_TOKEN_RESPONSE_INVALID':'GOOGLE_TOKEN_HTTP_ERROR');}
    if(!response.ok){
      // Only fixed known OAuth error names may leave the server. Never include
      // Google's error_description, response body, code, client ID or secrets.
      const errors={
        invalid_grant:'GOOGLE_INVALID_GRANT',
        invalid_client:'GOOGLE_INVALID_CLIENT',
        unauthorized_client:'GOOGLE_UNAUTHORIZED_CLIENT',
        invalid_request:'GOOGLE_INVALID_REQUEST',
        redirect_uri_mismatch:'GOOGLE_REDIRECT_MISMATCH',
        invalid_scope:'GOOGLE_INVALID_SCOPE',
        access_denied:'GOOGLE_ACCESS_DENIED',
        server_error:'GOOGLE_SERVER_ERROR',
        temporarily_unavailable:'GOOGLE_TEMPORARILY_UNAVAILABLE'
      };
      throw new FamilyError(typeof body?.error==='string'&&Object.hasOwn(errors,body.error)?errors[body.error]:'GOOGLE_TOKEN_HTTP_ERROR');
    }
    ensure(typeof body?.id_token==='string'&&body.id_token.length>0&&body.id_token.length<=16000,'GOOGLE_ID_TOKEN_MISSING');
    // Verifies issuer/signature/audience/nonce/time using existing identity service.
    // No Google access/refresh token is persisted or returned to the app.
    const session=await this.identity.complete({provider:'google',nonce:row.nonce,idToken:body.id_token});
    return {state:'connected',...session};
  }
}
export {pkce};
