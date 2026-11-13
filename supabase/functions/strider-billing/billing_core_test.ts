import {verifyStripeSignature,planForPrice,platformEnabled,type BillingSettings} from './billing_core.ts';
function assert(value:unknown,message:string){if(!value)throw new Error(message);}
Deno.test('assinatura HMAC válida, adulteração e replay',async()=>{
 const body='{"id":"evt_fixture"}',timestamp=10000,secret='fixture_secret';
 const key=await crypto.subtle.importKey('raw',new TextEncoder().encode(secret),{name:'HMAC',hash:'SHA-256'},false,['sign']);
 const digest=await crypto.subtle.sign('HMAC',key,new TextEncoder().encode(`${timestamp}.${body}`));
 const hex=Array.from(new Uint8Array(digest),v=>v.toString(16).padStart(2,'0')).join('');
 const signature=`t=${timestamp},v1=${hex}`;
 assert(await verifyStripeSignature(body,signature,secret,timestamp),'Assinatura legítima recusada');
 assert(!await verifyStripeSignature(body+' ',signature,secret,timestamp),'Payload alterado aceito');
 assert(!await verifyStripeSignature(body,signature,secret,timestamp+301),'Replay aceito');
 assert(!await verifyStripeSignature(body,signature,'outro',timestamp),'Segredo incorreto aceito');
});
Deno.test('planos e canais precisam de configuração explícita',()=>{
 const config:BillingSettings={enabled:true,allow_android:false,allow_ios:false,allow_web:true,pix_enabled:false,
 stripe_pro1_product:'prod_1',stripe_pro1_price:'price_1',stripe_pro2_product:'prod_2',stripe_pro2_price:'price_2'};
 assert(planForPrice('price_1',config)==='pro1','Plano 1 incorreto');
 assert(planForPrice('price_2',config)==='pro2','Plano 2 incorreto');
 assert(planForPrice('price_outro',config)===null,'Preço desconhecido aceito');
 assert(!platformEnabled(config,'android')&&!platformEnabled(config,'ios'),'Canal não autorizado aceito');
 assert(platformEnabled(config,'web'),'Canal habilitado recusado');
});
