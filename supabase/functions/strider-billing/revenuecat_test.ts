import {strict as assert} from 'node:assert';
import {authorized,eventUsers,resolveAccess,verifyHmac,type NativeConfig} from './revenuecat_core.ts';
import {handler} from './revenuecat_handler.ts';
const now=Date.parse('2026-11-08T18:00:00Z');
const config:NativeConfig={pro1:'strider_pro1',pro2:'strider_pro2',allowSandbox:false,products:{pro1:{app_store:['ios.pro1'],play_store:['android.pro1:monthly']},pro2:{app_store:['ios.pro2'],play_store:['android.pro2:monthly']}}};
function snapshot(plan='pro1',override:Record<string,unknown>={}):any {
  const product=`ios.${plan}`;
  return {request_date_ms:now,subscriber:{entitlements:{[`strider_${plan}`]:{product_identifier:product,purchase_date:'2026-11-01T00:00:00Z',expires_date:'2026-12-01T00:00:00Z'}},subscriptions:{[product]:{store:'app_store',is_sandbox:false,refunded_at:null,...override}}}};
}
Deno.test('assinatura ativa, renovação cancelada e cobrança com carência preservam acesso',()=>{
  for(const override of [{},{unsubscribe_detected_at:'2026-11-07'},{billing_issues_detected_at:'2026-11-07'}]) {
    assert.equal(resolveAccess(snapshot('pro1',override),config,now).access.plan,'pro1');
  }
  const grace=snapshot();grace.subscriber.entitlements.strider_pro1.expires_date='2026-11-07T00:00:00Z';
  grace.subscriber.subscriptions['ios.pro1'].grace_period_expires_date='2026-11-10T00:00:00Z';
  assert.equal(resolveAccess(grace,config,now).access.plan,'pro1');
  grace.subscriber.subscriptions['ios.pro1'].grace_period_expires_date='2026-11-07T00:00:00Z';
  assert.equal(resolveAccess(grace,config,now).access.plan,'basic');
});
Deno.test('reembolso, expiração, sandbox, produtos desconhecidos e provedores web não concedem PRO',()=>{
  assert.equal(resolveAccess(snapshot('pro2',{refunded_at:'2026-11-07'}),config,now).access.plan,'basic');
  assert.equal(resolveAccess(snapshot('pro2',{is_sandbox:true}),config,now).access.plan,'basic');
  assert.equal(resolveAccess(snapshot('pro2',{store:'stripe'}),config,now).access.plan,'basic');
  assert.equal(resolveAccess(snapshot('pro2',{store:'test_store'}),config,now).access.plan,'basic');
  assert.equal(resolveAccess(snapshot('pro2'),{...config,products:{...config.products,pro2:{app_store:[],play_store:[]}}},now).access.plan,'basic');
  const expired=snapshot();expired.subscriber.entitlements.strider_pro1.expires_date='2026-11-02T00:00:00Z';
  assert.equal(resolveAccess(expired,config,now).access.plan,'basic');
  assert.throws(()=>resolveAccess({subscriber:{}},config,now));
});
Deno.test('PRO2 prevalece; downgrade só ocorre quando o estado atual muda',()=>{
  const first=snapshot('pro1'),second=snapshot('pro2');
  Object.assign(first.subscriber.entitlements,second.subscriber.entitlements);
  Object.assign(first.subscriber.subscriptions,second.subscriber.subscriptions);
  assert.equal(resolveAccess(first,config,now).access.plan,'pro2');
  first.subscriber.entitlements.strider_pro2.expires_date='2026-11-02T00:00:00Z';
  assert.equal(resolveAccess(first,config,now).access.plan,'pro1');
});

Deno.test('SKU iOS de teste não autoriza compra de produção nem conta fora da lista', () => {
  const sandboxConfig: NativeConfig = {
    ...config,
    products: {...config.products, pro1: {app_store: [], play_store: ['android.pro1:monthly']}},
    sandboxAppleProducts: {pro1: 'ios.pro1'},
    allowSandbox: true,
  };
  const sandboxPurchase = snapshot('pro1', {is_sandbox: true});
  assert.equal(resolveAccess(sandboxPurchase, sandboxConfig, now).access.plan, 'pro1');
  assert.equal(resolveAccess(sandboxPurchase, {...sandboxConfig, allowSandbox: false}, now).access.plan, 'basic');
  assert.equal(resolveAccess(snapshot(), sandboxConfig, now).access.plan, 'basic');
});
Deno.test('transferência reconcilia origem e destino; aliases não recebem benefícios em massa',()=>{
  const a='00000000-0000-4000-8000-000000000001',b='00000000-0000-4000-8000-000000000002';
  assert.deepEqual(eventUsers({type:'TRANSFER',transferred_from:[a,'$RCAnonymousID:x'],transferred_to:[b,b]}),[a,b]);
  assert.deepEqual(eventUsers({type:'RENEWAL',app_user_id:a,aliases:[b]}),[a]);
  assert.deepEqual(eventUsers({type:'RENEWAL',app_user_id:'$RCAnonymousID:x',aliases:[a]}),[]);
});
Deno.test('Authorization e HMAC rejeitam adulteração e replay',async()=>{
  const secret='development-test-secret-with-at-least-32-chars';
  assert.equal(await authorized(`Bearer ${secret}`,`Bearer ${secret}`),true);
  assert.equal(await authorized('Bearer wrong',`Bearer ${secret}`),false);
  const body='{"event":{"type":"TEST"}}',stamp=Math.floor(now/1000);
  const key=await crypto.subtle.importKey('raw',new TextEncoder().encode(secret),{name:'HMAC',hash:'SHA-256'},false,['sign']);
  const sig=Array.from(new Uint8Array(await crypto.subtle.sign('HMAC',key,new TextEncoder().encode(`${stamp}.${body}`)))).map(v=>v.toString(16).padStart(2,'0')).join('');
  const header=`t=${stamp},v1=${sig}`;
  assert.equal(await verifyHmac(body,header,secret,stamp),true);
  assert.equal(await verifyHmac(body+' ',header,secret,stamp),false);
  assert.equal(await verifyHmac(body,header,secret,stamp+301),false);
});
Deno.test('evento TEST autenticado não ativa assinatura nem precisa acessar o banco',async()=>{
  const previous=Deno.env.get('REVENUECAT_WEBHOOK_AUTH');
  Deno.env.set('REVENUECAT_WEBHOOK_AUTH','Bearer only-a-local-fixture-secret-at-least-32');
  try {
    const url='https://example.invalid/strider-billing/webhook';
    assert.equal((await handler(new Request(url,{method:'POST',body:'{}'}))).status,401);
    const response=await handler(new Request(url,{method:'POST',headers:{Authorization:'Bearer only-a-local-fixture-secret-at-least-32'},body:JSON.stringify({api_version:'1.0',event:{id:'fixture-test',type:'TEST'}})}));
    assert.deepEqual(await response.json(),{received:true,test:true});
  } finally { if(previous===undefined) Deno.env.delete('REVENUECAT_WEBHOOK_AUTH');else Deno.env.set('REVENUECAT_WEBHOOK_AUTH',previous); }
});

Deno.test('webhook de teste iOS usa autorização separada e rejeita outros apps e produção', async () => {
  const iosAuth = 'Bearer local-fixture-ios-sandbox-secret';
  const standardAuth = 'Bearer local-fixture-standard-webhook-secret';
  const appId = 'fixture-ios-app';
  const variables = {
    REVENUECAT_IOS_SANDBOX_WEBHOOK_AUTH: iosAuth,
    REVENUECAT_IOS_SANDBOX_APP_ID: appId,
    REVENUECAT_WEBHOOK_AUTH: standardAuth,
  };
  const previous = new Map(Object.keys(variables).map((key) => [key, Deno.env.get(key)]));
  for (const [key, value] of Object.entries(variables)) Deno.env.set(key, value);

  const send = (path: string, auth: string, fields: Record<string, string>) =>
    handler(new Request(`https://example.invalid/strider-billing/${path}`, {
      method: 'POST',
      headers: {Authorization: auth},
      body: JSON.stringify({
        api_version: '1.0',
        event: {id: 'fixture-event', type: 'INITIAL_PURCHASE', app_id: appId, environment: 'SANDBOX', ...fields},
      }),
    }));
  try {
    assert.equal((await send('ios-sandbox/webhook', standardAuth, {})).status, 401);
    assert.equal((await send('webhook', iosAuth, {})).status, 401);
    assert.equal((await send('ios-sandbox/webhook', iosAuth, {app_id: 'fixture-android'})).status, 400);
    assert.equal((await send('ios-sandbox/webhook', iosAuth, {environment: 'PRODUCTION'})).status, 400);
    const test = await send('ios-sandbox/webhook', iosAuth, {type: 'TEST'});
    assert.deepEqual(await test.json(), {received: true, test: true});
  } finally {
    for (const [key, value] of previous) {
      if (value === undefined) Deno.env.delete(key);
      else Deno.env.set(key, value);
    }
  }
});
