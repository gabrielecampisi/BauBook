import {providerFetch} from './provider-fetch.mjs';

// Real Workerd runtime regression, without any internet request or credentials.
export default {async test(){
  const native={fetcher:globalThis.fetch};
  let bindingFailure=false;
  try {const response=await native.fetcher('data:text/plain,synthetic');await response.text();}
  catch(e){bindingFailure=e instanceof TypeError&&/illegal invocation/i.test(e.message);}
  if(!bindingFailure)throw new Error('Expected native receiver error under selected compatibility date');
  const provider={fetcher:providerFetch};
  const response=await provider.fetcher('data:text/plain,synthetic',{redirect:'manual',signal:AbortSignal.timeout(1000)});
  if(response.status!==200||await response.text()!=='synthetic')throw new Error('Bound provider fetch failed');
  let redirectFailure=false;
  try{new Request('https://fixture.invalid',{redirect:'error'});}catch(e){redirectFailure=e instanceof TypeError;}
  if(!redirectFailure)throw new Error('Expected old runtime to reject redirect:error');
}};
