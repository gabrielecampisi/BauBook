// Explicit administrative staging operation; never called by the app or a Worker route.
import {readFileSync} from 'node:fs';
import {spawnSync} from 'node:child_process';
import {fileURLToPath} from 'node:url';
import {groupTestEntitlementId} from '../runtime/family/group-test.mjs';
const cwd=fileURLToPath(new URL('../',import.meta.url)),config='wrangler.f42.google.staging.toml';
const actor=process.argv[2];
if(!/^[a-f0-9]{32}$/.test(actor??'')||process.argv.length!==3){console.error('Usage: npm run f43:grant-test -- ACCOUNT_ID');process.exit(1);}
const text=readFileSync(new URL('../'+config,import.meta.url),'utf8');
if(!/^name\s*=\s*"baubook-family-f42-auth-test"\s*$/m.test(text)||!/^database_name\s*=\s*"baubook-family-f36-staging"\s*$/m.test(text)||!/^database_id\s*=\s*"6ed781d1-1266-4607-810a-728c33d65d1b"\s*$/m.test(text)||!/^F43_GROUP_TEST\s*=\s*"staging-groups-only"\s*$/m.test(text))throw new Error('Unexpected staging config');
const entitlement=groupTestEntitlementId(actor),expiry=Date.now()+7*86400_000;
const sql=`INSERT INTO bb_entitlements(id,owner_id,valid_until,state) SELECT '${entitlement}',id,${expiry},'active' FROM bb_accounts WHERE id='${actor}' ON CONFLICT(id) DO UPDATE SET valid_until=excluded.valid_until,state='active' WHERE bb_entitlements.owner_id=excluded.owner_id; SELECT COUNT(*) AS active FROM bb_entitlements WHERE id='${entitlement}' AND owner_id='${actor}' AND state='active' AND valid_until=${expiry};`;
const result=spawnSync(cwd+'node_modules/.bin/wrangler',['d1','execute','FAMILY_DB','--remote','--config',config,'--json','--command',sql],{cwd,encoding:'utf8',timeout:120000,env:{...process.env,WRANGLER_SEND_METRICS:'false'}});
let rows;try{rows=JSON.parse(result.stdout);}catch{}
if(result.status!==0||!Array.isArray(rows)||!rows.every(r=>r.success===true)||rows.at(-1)?.results?.[0]?.active!==1){console.error('F43_TEST_ENTITLEMENT_FAILED (check the account ID and Wrangler connection)');process.exit(1);}
console.log(JSON.stringify({ok:true,expiresAt:new Date(expiry).toISOString(),testOnly:true}));
