import {strict as assert} from 'node:assert';
import {storeCredit} from './store_core.ts';
import {resolveAccess,type NativeConfig} from './revenuecat_core.ts';
const user='00000000-0000-4000-8000-000000000001';
const config:NativeConfig={pro1:'strider_pro1',pro2:'strider_pro2',pro3:'strider_legend',allowSandbox:false,
 products:{pro1:{app_store:[],play_store:[]},pro2:{app_store:[],play_store:[]},pro3:{app_store:[],play_store:['strider_legend:monthly']}}};
const when=Date.parse('2026-11-09T00:00:00Z');
const event={type:'NON_RENEWING_PURCHASE',app_user_id:user,product_id:'strider_coins_500',store:'PLAY_STORE',environment:'PRODUCTION',transaction_id:'GPA.1',purchased_at_ms:when};
const snap={subscriber:{non_subscriptions:{strider_coins_500:[{store:'play_store',is_sandbox:false,purchase_date:new Date(when).toISOString()}]}}};
Deno.test('coins require a corroborated store purchase and never accept arbitrary quantity',()=>{
 const credit=storeCredit({...event,amount:999999},snap,{plan:'basic'},config)!;
 assert.equal(credit.p_product,'strider_coins_500');assert.equal(credit.p_transaction,'GPA.1');assert.equal('amount' in credit,false);
 assert.throws(()=>storeCredit(event,{subscriber:{}},{plan:'basic'},config));
 assert.equal(storeCredit({...event,store:'STRIPE'},snap,{plan:'basic'},config),null);
 assert.equal(storeCredit({...event,environment:'SANDBOX'},snap,{plan:'basic'},config),null);
 assert.equal(storeCredit({...event,app_user_id:'$RCAnonymousID:x'},snap,{plan:'basic'},config),null);
});
Deno.test('refund is marked separately; canceling subscription renewal does not grant coins',()=>{
 assert.equal(storeCredit({...event,type:'CANCELLATION'},snap,{plan:'basic'},config)?.p_refund,true);
 assert.equal(storeCredit({...event,type:'CANCELLATION',product_id:'strider_legend:monthly'},snap,{plan:'basic'},config),null);
});
Deno.test('LEGEND wins over other tiers; paid initial purchase and renewal qualify for crystals',()=>{
 const snapshot={request_date_ms:when,subscriber:{entitlements:{strider_legend:{product_identifier:'strider_legend:monthly',purchase_date:'2026-11-01T00:00:00Z',expires_date:'2026-12-01T00:00:00Z'}},subscriptions:{'strider_legend:monthly':{store:'play_store',is_sandbox:false}}}};
 const access=resolveAccess(snapshot,config,when).access;assert.equal(access.plan,'pro3');
 const renewal={...event,type:'RENEWAL',product_id:'strider_legend:monthly',price:20,period_type:'NORMAL'};
 assert.equal(storeCredit(renewal,snapshot,access,config)?.p_product,'legend_renewal');
 assert.equal(storeCredit({...renewal,price:0},snapshot,access,config),null);
 assert.equal(storeCredit({...renewal,type:'INITIAL_PURCHASE'},snapshot,access,config)?.p_product,'legend_renewal');
});

Deno.test('all three plans grant crystals on paid initial purchase and renewal, not trial',()=>{
 for(const [plan,product] of [['pro1','pro1_renewal'],['pro2','pro2_renewal'],['pro3','legend_renewal']] as const){
  const id=`${plan}:monthly`;
  const cfg={...config,products:{...config.products,[plan]:{app_store:[],play_store:[id]}}};
  const access:any={plan,provider:'googleplay',environment:'PRODUCTION',starts_at:'2026-11-01',expires_at:'2026-12-01'};
  for(const type of ['INITIAL_PURCHASE','RENEWAL']){
   const e={...event,type,product_id:id,price:10,period_type:'NORMAL'};
   assert.equal(storeCredit(e,snap,access,cfg)?.p_product,product);
   assert.equal(storeCredit({...e,period_type:'TRIAL'},snap,access,cfg),null);
  }
 }
});
