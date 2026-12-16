import {providerFetch} from './provider-fetch.mjs';
import { Buffer } from 'node:buffer';
import { webcrypto } from 'node:crypto';
import { ensure, FamilyError, isProvider } from './security.mjs';
const PROVIDERS=Object.freeze({
  google:{issuers:['accounts.google.com','https://accounts.google.com'],jwks:'https://www.googleapis.com/oauth2/v3/certs'},
  apple:{issuers:['https://appleid.apple.com'],jwks:'https://appleid.apple.com/auth/keys'},
});
const segment=value=>{
  ensure(typeof value==='string'&&value.length>0&&/^[A-Za-z0-9_-]+$/.test(value),'INVALID_TOKEN');
  const bytes=Buffer.from(value,'base64url');ensure(bytes.toString('base64url')===value,'INVALID_TOKEN');return bytes;
};
function json(value){try{return JSON.parse(new TextDecoder('utf-8',{fatal:true}).decode(segment(value)));}catch{throw new FamilyError('INVALID_TOKEN');}}

/** Narrow verifier for Google/Apple RS256 ID tokens. No client-provided issuer,
 * key URL, audience or algorithm. Configure allowlisted client IDs before use.
 * Transport/authorization code exchange and production rate limits are F1.2. */
export function createOidcVerifier({audiences={},fetcher=providerFetch,now=Date.now,subtle=globalThis.crypto?.subtle??webcrypto.subtle}={}){
  const cached=new Map(),pending=new Map();
  async function keys(provider,force=false){
    const old=cached.get(provider);if(!force&&old&&old.expires>now())return old.keys;
    // Avoid network floods if callers present an unknown key ID during a cache interval.
    if(force&&old&&now()-old.fetchedAt<30_000)return old.keys;
    if(pending.has(provider))return pending.get(provider);
    const task=(async()=>{
      const response=await fetcher(PROVIDERS[provider].jwks,{redirect:'manual',headers:{accept:'application/json'},signal:AbortSignal.timeout(8000)});
      // Manual redirect mode supports older Workers compatibility dates; no 3xx is accepted.
      ensure(response.ok,'PROVIDER_KEYS_UNAVAILABLE');
      const body=await response.text();ensure(body.length<=100_000,'PROVIDER_KEYS_UNAVAILABLE');
      const result=JSON.parse(body);ensure(Array.isArray(result.keys)&&result.keys.length>0&&result.keys.length<=100,'PROVIDER_KEYS_UNAVAILABLE');
      const maxAge=Number(response.headers.get('Cache-Control')?.match(/(?:^|,)\s*max-age=(\d+)/i)?.[1]??300);
      cached.set(provider,{keys:result.keys,fetchedAt:now(),expires:now()+Math.max(0,Math.min(3600,maxAge))*1000});return result.keys;
    })();pending.set(provider,task);try{return await task;}finally{pending.delete(provider);}
  }
  return async ({provider,idToken,nonce})=>{
    ensure(isProvider(provider),'INVALID_PROVIDER');
    const allowed=audiences[provider];ensure(Array.isArray(allowed)&&allowed.length>0&&allowed.every(v=>typeof v==='string'&&v.length>0),'AUTH_NOT_CONFIGURED');
    ensure(typeof idToken==='string'&&idToken.length<=16000&&typeof nonce==='string'&&nonce.length>0,'INVALID_TOKEN');
    const parts=idToken.split('.');ensure(parts.length===3,'INVALID_TOKEN');
    const header=json(parts[0]),claims=json(parts[1]),signature=segment(parts[2]);
    ensure(header&&header.alg==='RS256'&&typeof header.kid==='string'&&header.kid.length>0&&header.kid.length<=200&&!header.crit,'INVALID_TOKEN');
    let jwks=await keys(provider),jwk=jwks.find(k=>k.kid===header.kid);if(!jwk){jwks=await keys(provider,true);jwk=jwks.find(k=>k.kid===header.kid);}
    ensure(jwk&&jwk.kty==='RSA'&&(!jwk.alg||jwk.alg==='RS256')&&(!jwk.use||jwk.use==='sig')&&typeof jwk.n==='string'&&segment(jwk.n).length>=256,'INVALID_SIGNING_KEY');
    const key=await subtle.importKey('jwk',jwk,{name:'RSASSA-PKCS1-v1_5',hash:'SHA-256'},false,['verify']);
    ensure(await subtle.verify('RSASSA-PKCS1-v1_5',key,signature,new TextEncoder().encode(`${parts[0]}.${parts[1]}`)),'INVALID_SIGNATURE');
    const seconds=Math.floor(now()/1000);
    ensure(claims&&PROVIDERS[provider].issuers.includes(claims.iss)&&typeof claims.sub==='string'&&claims.sub.length>=1&&claims.sub.length<=255,'INVALID_CLAIMS');
    // A dedicated client ID per application; reject ambiguous multi-audience tokens.
    const audience=Array.isArray(claims.aud)&&claims.aud.length===1?claims.aud[0]:claims.aud;
    ensure(typeof audience==='string'&&allowed.includes(audience)&&(!claims.azp||allowed.includes(claims.azp)),'INVALID_AUDIENCE');
    ensure(Number.isInteger(claims.exp)&&claims.exp>seconds&&Number.isInteger(claims.iat)&&claims.iat<=seconds+60&&claims.iat>=seconds-600&&claims.exp>claims.iat&&(!('nbf' in claims)||(Number.isInteger(claims.nbf)&&claims.nbf<=seconds)),'INVALID_TOKEN_TIME');
    ensure(claims.nonce===nonce,'INVALID_NONCE');
    return {provider,subject:claims.sub};
  };
}
