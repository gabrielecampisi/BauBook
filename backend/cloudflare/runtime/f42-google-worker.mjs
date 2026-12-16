// Isolated auth and optional F4.3 group TEST worker. No sync, Drive or provisioning endpoints.
import {DurableObject} from 'cloudflare:workers';
import {timingSafeEqual} from 'node:crypto';
import {GoogleLogin,GOOGLE_CALLBACK} from './family/google-login.mjs';
import {createAuthThrottle} from './family/gateway.mjs';
import {createTestLoginBudget} from './family/test-login-budget.mjs';
import {ensure,FamilyError,isSecret} from './family/security.mjs';
import {GroupTestService,GROUP_TEST_ROUTES} from './family/group-test.mjs';
const groupGate=env=>env.F43_GROUP_TEST==='staging-groups-only';

const headers={'Cache-Control':'no-store','X-Content-Type-Options':'nosniff','Referrer-Policy':'no-referrer','Content-Security-Policy':"default-src 'none'; frame-ancestors 'none'"};
const gate=env=>env.F42_AUTH_TEST==='google-testers-only'&&/^[a-f0-9]{64}$/.test(env.F42_TEST_KEY??'')&&/^[a-f0-9]{64}$/.test(env.F42_VAULT_KEY??'')&&!!env.F42_GOOGLE_CLIENT_ID&&!!env.F42_GOOGLE_CLIENT_SECRET&&!!env.F42_REDIRECT_URI;
const keyAllowed=(request,env)=>{const raw=request.headers.get('X-BauBook-Tester');return /^[a-f0-9]{64}$/.test(raw??'')&&timingSafeEqual(Buffer.from(raw),Buffer.from(env.F42_TEST_KEY));};
const json=(value,status=200)=>Response.json(value,{status,headers});
const notFound=()=>new Response('Not found',{status:404,headers});
const ui=()=>new Response('BauBook Family TEST. Puoi tornare all’app o al terminale. / Return to the app or terminal.',{headers:{...headers,'Content-Type':'text/plain; charset=utf-8'}});
const allowed={
  '/v1/auth/google/start':['start',['proof']],
  '/v1/auth/google/finish':['finish',['state','verifier']],
  '/v1/auth/google/cancel':['cancel',['state','verifier']],
  '/v1/auth/session':['session',[]],
  '/v1/auth/logout':['logout',[]],
};
async function readJson(request){
  ensure(request.headers.get('Content-Type')?.split(';')[0]==='application/json','INVALID_REQUEST');
  const r=request.body?.getReader();ensure(r,'INVALID_REQUEST');
  let n=0,parts=[];
  try{for(;;){const {done,value}=await r.read();if(done)break;n+=value.length;ensure(n<=2048,'INVALID_REQUEST');parts.push(Buffer.from(value));}}finally{await r.cancel().catch(()=>{});r.releaseLock();}
  let data;try{data=JSON.parse(Buffer.concat(parts).toString('utf8'));}catch{throw new FamilyError('INVALID_REQUEST');}
  ensure(data&&typeof data==='object'&&!Array.isArray(data),'INVALID_REQUEST');return data;
}
export class F42GoogleCoordinator extends DurableObject {
  constructor(ctx,env){
    super(ctx,env);
    if(gate(env)){
      this.login=new GoogleLogin(env.FAMILY_DB,{clientId:env.F42_GOOGLE_CLIENT_ID,clientSecret:env.F42_GOOGLE_CLIENT_SECRET,redirectUri:env.F42_REDIRECT_URI,vaultKey:env.F42_VAULT_KEY});
      this.throttle=createAuthThrottle(ctx.storage);
      if(groupGate(env))this.groups=new GroupTestService(env.FAMILY_DB,this.login.identity,{enableSharing:env.F44_SHARING_TEST==='synthetic-only'});
      this.loginBudget=createTestLoginBudget(ctx.storage,{expanded:groupGate(env)&&env.F44_SHARING_TEST==='synthetic-only'});
    }
  }
  async run(action,p,source,session){
    try{
      ensure(gate(this.env)&&this.login,'AUTH_NOT_CONFIGURED');
      this.throttle(source,action);
      if(Object.hasOwn(GROUP_TEST_ROUTES,action)){ensure(groupGate(this.env)&&this.groups,'AUTH_NOT_CONFIGURED');return {ok:true,data:await this.groups.dispatch(action,p,session)};}
      if(action==='start'){
        this.loginBudget();
        return {ok:true,data:await this.login.start(p.proof)};
      }
      if(action==='callback'){await this.login.callback(p);return {ok:true};}
      if(action==='finish')return {ok:true,data:await this.login.finish(p.state,p.verifier)};
      if(action==='cancel')return {ok:true,data:await this.login.cancel(p.state,p.verifier)};
      if(action==='session')return {ok:true,data:await this.login.identity.sessionInfo(session)};
      if(action==='logout'){await this.login.identity.authenticate(session);await this.login.identity.logout(session);return {ok:true,data:null};}
      throw new FamilyError('INVALID_REQUEST');
    }catch(e){return {ok:false,error:e instanceof FamilyError?e.code:'INTERNAL_ERROR'};}
  }
}
export default {async fetch(request,env){
  const u=new URL(request.url);
  if(!gate(env)||u.origin!==new URL(env.F42_REDIRECT_URI).origin)return notFound();
  if(u.pathname==='/v1/auth/google/return'&&request.method==='GET'&&!u.search)return ui();
  try{
    const stub=env.F42_COORDINATOR.get(env.F42_COORDINATOR.idFromName('google-auth-test-v1'));
    const source=request.headers.get('CF-Connecting-IP')??'unknown';
    if(u.pathname===GOOGLE_CALLBACK&&request.method==='GET'){
      // Google may include additional OIDC fields; do not reflect or log.
      ensure(u.search.length<=8192&&['state','code','error'].every(k=>u.searchParams.getAll(k).length<=1),'INVALID_STATE');
      await stub.run('callback',{state:u.searchParams.get('state'),code:u.searchParams.get('code')??undefined,error:u.searchParams.get('error')??undefined},source);
      // Clear code/state from address bar. No personalized content or token.
      return new Response(null,{status:303,headers:{...headers,Location:'/v1/auth/google/return'}});
    }
    const groupAction=u.pathname.startsWith('/v1/auth/')?u.pathname.slice('/v1/auth/'.length):'';
    const groupRoute=groupGate(env)&&Object.hasOwn(GROUP_TEST_ROUTES,groupAction);
    const route=Object.hasOwn(allowed,u.pathname)?allowed[u.pathname]:groupRoute?[groupAction,GROUP_TEST_ROUTES[groupAction]]:null;
    if(!route||request.method!=='POST'||u.search||!keyAllowed(request,env))return notFound();
    const [action,keys]=route,p=await readJson(request);
    ensure(Object.keys(p).length===keys.length&&Object.keys(p).every(k=>keys.includes(k)),'INVALID_REQUEST');
    const session=/^Bearer ([A-Za-z0-9_-]{43})$/.exec(request.headers.get('Authorization')??'')?.[1];
    if(groupRoute||['session','logout'].includes(action))ensure(isSecret(session),'UNAUTHENTICATED');
    const result=await stub.run(action,p,source,session);
    return json(result,result.ok?200:result.error==='UNAUTHENTICATED'?401:['RATE_LIMITED','LOGIN_DAILY_LIMIT'].includes(result.error)?429:result.error==='INTERNAL_ERROR'?500:400);
  }catch(e){return json({ok:false,error:e instanceof FamilyError?e.code:'INTERNAL_ERROR'},e instanceof FamilyError?400:500);}
}};
