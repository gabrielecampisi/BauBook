// Run on the user's Mac, not in the assistant environment. Never print secrets.
import { readFileSync } from 'node:fs';
import { randomBytes } from 'node:crypto';
import { spawnSync } from 'node:child_process';
import { fileURLToPath } from 'node:url';
import { resolve } from 'node:path';

const cwd=fileURLToPath(new URL('../',import.meta.url));
const config='wrangler.f42.google.staging.toml';
const redirect='https://baubook-family-f42-auth-test.gabriele-campisi.workers.dev/v1/auth/google/callback';
const fail=code=>{console.error(JSON.stringify({ok:false,error:code}));process.exit(1);};
let stage='credentials';
try{
  const path=process.argv[2], tester=process.env.F42_TEST_KEY;
  if(!path||!/^([a-f0-9]{64})$/.test(tester??''))fail('MISSING_FILE_OR_TEST_KEY');
  // Explicit file argument only; do not scan credentials or accept desktop OAuth.
  const credentials=JSON.parse(readFileSync(path,'utf8')).web;
  if(!credentials||typeof credentials.client_id!=='string'||!credentials.client_id.endsWith('.apps.googleusercontent.com')||
    typeof credentials.client_secret!=='string'||!credentials.client_secret||
    !Array.isArray(credentials.redirect_uris)||!credentials.redirect_uris.includes(redirect))fail('WRONG_GOOGLE_WEB_CLIENT_OR_REDIRECT');
  const wrangler=resolve(cwd,'node_modules/.bin/wrangler');
  const run=(args,input)=>spawnSync(wrangler,[...args,'--config',config],{
    cwd,input,encoding:'utf8',timeout:120000,env:{...process.env,WRANGLER_SEND_METRICS:'false'},
    stdio:['pipe','pipe','pipe']
  });
  // Do not rotate existing vault or tester keys inadvertently.
  stage='secret-list';
  const list=run(['secret','list']);
  if(list.status!==0)fail('SECRET_LIST_FAILED');
  let existing;
  try{existing=JSON.parse(list.stdout);}catch{fail('SECRET_LIST_INVALID');}
  if(!Array.isArray(existing)||existing.some(s=>typeof s.name!=='string'))fail('SECRET_LIST_INVALID');
  const keys=['F42_GOOGLE_CLIENT_ID','F42_GOOGLE_CLIENT_SECRET','F42_VAULT_KEY','F42_TEST_KEY'];
  if(existing.some(s=>keys.includes(s.name)))fail('SECRETS_ALREADY_CONFIGURED');
  stage='secret-bulk';
  const result=run(['secret','bulk'],JSON.stringify({
    F42_GOOGLE_CLIENT_ID:credentials.client_id,F42_GOOGLE_CLIENT_SECRET:credentials.client_secret,
    F42_VAULT_KEY:randomBytes(32).toString('hex'),F42_TEST_KEY:tester
  }));
  // Never emit CLI stdout/stderr where a provider error might include payloads.
  if(result.status!==0)fail('SECRET_UPLOAD_FAILED');
  console.log(JSON.stringify({ok:true,configured:keys,redirect}));
}catch{fail('CONFIG_FAILED_'+stage.toUpperCase().replaceAll('-','_'));}
