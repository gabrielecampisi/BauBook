// Runs only against the dedicated Google tester Worker. No secrets printed.
import {randomBytes,createHash} from 'node:crypto';
import {execFile} from 'node:child_process';
const base='https://baubook-family-f42-auth-test.gabriele-campisi.workers.dev';
const key=process.env.F42_TEST_KEY;
const wait=ms=>new Promise(resolve=>setTimeout(resolve,ms));
let stage='configuration',active=[],pending;
async function api(action,payload={},token){
  const r=await fetch(base+'/v1/auth/'+action,{method:'POST',redirect:'error',headers:{'Content-Type':'application/json','X-BauBook-Tester':key,...(token?{Authorization:'Bearer '+token}:{})},body:JSON.stringify(payload),signal:AbortSignal.timeout(25000)});
  let body;try{body=await r.json();}catch{throw new Error('HTTP_'+r.status);}
  if(!r.ok||!body.ok)throw new Error(/^[A-Z_]{1,64}$/.test(body.error??'')?body.error:'HTTP_'+r.status);
  return body.data;
}
async function login(){
  const verifier=randomBytes(32).toString('base64url'),proof=createHash('sha256').update(verifier).digest('base64url');
  const start=await api('google/start',{proof}),u=new URL(start.authorizationUrl);
  if(u.origin!=='https://accounts.google.com'||u.pathname!=='/o/oauth2/v2/auth'||u.searchParams.get('scope')!=='openid'||u.searchParams.get('state')!==start.state||u.searchParams.get('code_challenge')!==proof||u.searchParams.get('redirect_uri')!==base+'/v1/auth/google/callback')throw new Error('INVALID_URL');
  pending={state:start.state,verifier};
  console.log('Autorizza il login TEST nel browser, scegliendo lo stesso account nelle due prove.');
  const opened=await new Promise(resolve=>execFile('/usr/bin/open',[u.href],{timeout:5000},e=>resolve(!e)));
  if(!opened){console.log('Apri manualmente questo URL Google (non condividerlo): '+u.href);}
  for(let i=0;i<42;i++){
    const r=await api('google/finish',pending);
    if(r.state==='denied')throw new Error('CONSENT_DENIED');
    if(r.state==='connected'){pending=null;active.push(r);return r;}
    if(r.state!=='pending')throw new Error('INVALID_STATUS');
    await wait(7000);
  }
  throw new Error('LOGIN_TIMEOUT');
}
const checks=[];
try{
  if(!/^[a-f0-9]{64}$/.test(key??''))throw new Error('MISSING_TEST_KEY');
  stage='gate';const denied=await fetch(base+'/v1/auth/google/start',{method:'POST',headers:{'Content-Type':'application/json'},body:'{}'});if(denied.status!==404)throw new Error('GATE_FAILED');checks.push('tester gate');
  stage='first login';const a=await login();checks.push('real Google OAuth login');
  stage='restore';const info=await api('session',{},a.session);if(info.accountId!==a.accountId)throw new Error('ACCOUNT_MISMATCH');checks.push('verified session');
  stage='second login';const b=await login();if(a.accountId!==b.accountId||a.session===b.session)throw new Error('ACCOUNT_MISMATCH');checks.push('same Google account, independent sessions');
  stage='logout';await api('logout',{},a.session);const revoked=await fetch(base+'/v1/auth/session',{method:'POST',headers:{'Content-Type':'application/json','X-BauBook-Tester':key,Authorization:'Bearer '+a.session},body:'{}'});if(revoked.status!==401)throw new Error('LOGOUT_FAILED');if((await api('session',{},b.session)).accountId!==b.accountId)throw new Error('OTHER_SESSION_FAILED');checks.push('logout revokes only current session');
  await api('logout',{},b.session);active=[];console.log(JSON.stringify({ok:true,checks}));
}catch(e){console.log(JSON.stringify({ok:false,stage,error:/^[A-Z_0-9]{1,64}$/.test(e?.message??'')?e.message:'TEST_FAILED'}));process.exitCode=1;}
finally{if(pending)try{await api('google/cancel',pending);}catch{};for(const s of active)try{await api('logout',{},s.session);}catch{};}
