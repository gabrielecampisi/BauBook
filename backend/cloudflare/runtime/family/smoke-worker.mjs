/** F1 synthetic-only smoke; separate local D1 database, no public auth routes. */
import { IdentityService } from './identity.mjs';
import { FamilyService } from './family-service.mjs';
import { id } from './security.mjs';
const check=(p,label)=>{if(!p)throw new Error(label);};
export default {async fetch(request,env){
  const url=new URL(request.url);
  if(env.F1_LOCAL_SMOKE!=='synthetic-only'||!['127.0.0.1','localhost'].includes(url.hostname)||url.pathname!=='/family-smoke'||request.method!=='POST')return new Response('Not found',{status:404});
  let stage='init';
  try {
    const seed=id();
    // This injected verifier is strictly a synthetic fixture: production JWT
    // signature validation is exercised separately by family.test.mjs.
    const auth=new IdentityService(env.FAMILY_DB,{verifier:async({provider,idToken,nonce})=>{
      check(idToken.startsWith(`${seed}:${nonce}:`),'fixture token mismatch');return {provider,subject:idToken.split(':').at(-1)+'-'+seed};
    }});
    const family=new FamilyService(env.FAMILY_DB);
    const login=async(provider,subject)=>{const c=await auth.challenge(provider);return auth.complete({provider,nonce:c.nonce,idToken:`${seed}:${c.nonce}:${subject}`});};
    stage='identities';const owner=await login('google','owner'),guest=await login('apple','guest');check(await auth.authenticate(owner.session)===owner.accountId,'session');
    stage='entitlement';await family.recordVerifiedEntitlement({entitlementId:seed,ownerId:owner.accountId,validUntil:Date.now()+600000,state:'active'});
    const {familyId}=await family.createFamily(owner.accountId,seed);
    stage='invites';const invite=await family.createInvite(owner.accountId,familyId,'guest');check((await family.acceptInvite(guest.accountId,invite.token)).role==='guest','join');
    check((await family.acceptInvite(guest.accountId,invite.token)).familyId===familyId,'idempotent invite');
    stage='grants';await family.shareAnimal(owner.accountId,familyId,'pet');await family.shareAnimal(owner.accountId,familyId,'private-pet');check(await family.permission(guest.accountId,familyId,'pet')===null,'deny default');await family.grant(owner.accountId,familyId,'pet',guest.accountId,'read');const view=await family.familyView(guest.accountId,familyId);check(view.animals.length===1&&view.animals[0].animal_id==='pet','selective sharing');
    stage='revocation';const oldRevision=view.revision;await family.revokeMember(owner.accountId,familyId,guest.accountId);check(await family.permission(guest.accountId,familyId,'pet')===null,'revoke');check((await family.familyView(owner.accountId,familyId)).revision>oldRevision,'revision');
    await auth.logout(owner.session);await auth.logout(guest.session);
    return Response.json({ok:true,checks:['identity fixture','D1 session','entitled family','one-use invite','default deny','selective sharing','revocation','policy revision']});
  }catch(error){console.error('F1 synthetic smoke',stage,error);return Response.json({ok:false,stage,detail:String(error?.message??error)},{status:500});}
}};
