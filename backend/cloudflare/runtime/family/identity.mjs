import { ensure, isProvider, secret, isSecret, hash, id } from './security.mjs';
export const AUTH_LIMITS=Object.freeze({challengeMs:5*60_000,sessionMs:30*86400_000});

/** No login routes yet. verifier must verify the provider signature + claims
 * (issuer, audience, expiry, nonce) and return a verified stable subject. */
export class IdentityService {
  constructor(db,{verifier,now=Date.now}={}) {this.db=db;this.verifier=verifier;this.now=now;}
  stmt(sql,...args){return this.db.prepare(sql).bind(...args);}
  async challenge(provider){
    ensure(isProvider(provider),'INVALID_PROVIDER');
    const nonce=secret(), expiresAt=this.now()+AUTH_LIMITS.challengeMs;
    await this.stmt('INSERT INTO bb_login_challenges(nonce_hash,provider,expires_at) VALUES(?,?,?)',hash(nonce),provider,expiresAt).run();
    return {nonce,expiresAt};
  }
  async complete({provider,nonce,idToken}){
    ensure(isProvider(provider)&&isSecret(nonce)&&typeof idToken==='string'&&idToken.length>0&&idToken.length<=16000,'INVALID_LOGIN');
    ensure(typeof this.verifier==='function','AUTH_NOT_CONFIGURED');
    const nonceHash=hash(nonce), initial=await this.stmt('SELECT provider,expires_at,consumed_account FROM bb_login_challenges WHERE nonce_hash=?',nonceHash).first();
    ensure(initial?.provider===provider&&initial.expires_at>this.now()&&!initial.consumed_account,'INVALID_CHALLENGE');
    const verified=await this.verifier({provider,idToken,nonce});
    ensure(verified?.provider===provider&&typeof verified.subject==='string'&&verified.subject.length>=1&&verified.subject.length<=255,'INVALID_IDENTITY');
    const now=this.now(), newAccount=id(), session=secret(), sessionHash=hash(session), expiresAt=now+AUTH_LIMITS.sessionMs;
    // All mutations are conditional and transactional. Concurrent retries cannot
    // mint a session from a challenge already consumed by another request.
    const gate='SELECT 1 FROM bb_login_challenges WHERE nonce_hash=? AND provider=? AND expires_at>? AND consumed_account IS NULL';
    const statements=[
      this.stmt(`INSERT INTO bb_accounts SELECT ?,? WHERE EXISTS(${gate}) AND NOT EXISTS(SELECT 1 FROM bb_identities WHERE provider=? AND subject=?)`,newAccount,now,nonceHash,provider,now,provider,verified.subject),
      this.stmt(`INSERT INTO bb_identities SELECT ?,?,? WHERE EXISTS(SELECT 1 FROM bb_accounts WHERE id=?) AND EXISTS(${gate})`,provider,verified.subject,newAccount,newAccount,nonceHash,provider,now),
      this.stmt(`INSERT INTO bb_sessions(token_hash,account_id,expires_at,created_at) SELECT ?,account_id,?,? FROM bb_identities WHERE provider=? AND subject=? AND EXISTS(${gate})`,sessionHash,expiresAt,now,provider,verified.subject,nonceHash,provider,now),
      this.stmt(`UPDATE bb_login_challenges SET consumed_account=(SELECT account_id FROM bb_sessions WHERE token_hash=?) WHERE nonce_hash=? AND provider=? AND consumed_account IS NULL AND EXISTS(SELECT 1 FROM bb_sessions WHERE token_hash=?)`,sessionHash,nonceHash,provider,sessionHash),
    ];
    const results=await this.db.batch(statements);
    ensure(results[2]?.meta?.changes===1&&results[3]?.meta?.changes===1,'INVALID_CHALLENGE');
    const created=await this.stmt('SELECT account_id FROM bb_sessions WHERE token_hash=?',sessionHash).first();
    return {accountId:created.account_id,session,expiresAt};
  }
  async sessionInfo(session){
    ensure(isSecret(session),'UNAUTHENTICATED');
    const row=await this.stmt('SELECT account_id,expires_at FROM bb_sessions WHERE token_hash=? AND expires_at>?',hash(session),this.now()).first();
    ensure(row,'UNAUTHENTICATED');return {accountId:row.account_id,expiresAt:row.expires_at};
  }
  async authenticate(session){return (await this.sessionInfo(session)).accountId;}
  async logout(session){if(isSecret(session))await this.stmt('DELETE FROM bb_sessions WHERE token_hash=?',hash(session)).run();}
  async pruneExpired(){const now=this.now();await this.db.batch([this.stmt('DELETE FROM bb_login_challenges WHERE expires_at<=?',now),this.stmt('DELETE FROM bb_sessions WHERE expires_at<=?',now)]);}
}
