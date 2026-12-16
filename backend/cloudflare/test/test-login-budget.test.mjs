import {test} from 'node:test';
import assert from 'node:assert/strict';
import {storageFixture} from './storage-shim.mjs';
import {createTestLoginBudget} from '../runtime/family/test-login-budget.mjs';
import {createAuthThrottle} from '../runtime/family/gateway.mjs';
test('expanded staging cap retains old count, stops at 40 and resets the following UTC day',t=>{
 const {storage}=storageFixture(t);let now=10000;
 const base=createTestLoginBudget(storage,{now:()=>now});
 for(let i=0;i<20;i++)base();assert.throws(base,{code:'LOGIN_DAILY_LIMIT'});
 const expanded=createTestLoginBudget(storage,{now:()=>now,expanded:true});
 for(let i=0;i<20;i++)expanded();assert.throws(expanded,{code:'LOGIN_DAILY_LIMIT'});
 now+=86400000;expanded();
 const throttle=createAuthThrottle(storage,{now:()=>now});for(let i=0;i<12;i++)throttle('synthetic','start');assert.throws(()=>throttle('synthetic','start'),{code:'RATE_LIMITED'});
});
