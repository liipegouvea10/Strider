import {createClient} from 'npm:@supabase/supabase-js@2';
import {authorized,eventUsers,resolveAccess,verifyHmac,type NativeConfig} from './revenuecat_core.ts';

type Json = Record<string,any>;
const cors={'Access-Control-Allow-Origin':'*','Access-Control-Allow-Headers':'authorization,apikey,content-type,x-client-info,x-revenuecat-webhook-signature'};
const reply=(body:Json,status=200)=>Response.json(body,{status,headers:cors});
function permanentPurchase(snapshot:Json, entitlement:string, product:string, allowSandbox:boolean):boolean {
  const pack=snapshot.subscriber.entitlements[entitlement];
  return pack?.product_identifier===product && pack.expires_date===null &&
    (snapshot.subscriber.non_subscriptions?.[product]??[]).some((p:Json)=>
      ['app_store','play_store'].includes(p.store) &&
      (p.is_sandbox===false || (p.is_sandbox===true && allowSandbox)) && !p.refunded_at &&
      Date.parse(p.purchase_date)===Date.parse(pack.purchase_date));
}
const handled=new Set(['INITIAL_PURCHASE','RENEWAL','CANCELLATION','UNCANCELLATION','EXPIRATION','BILLING_ISSUE','PRODUCT_CHANGE','SUBSCRIPTION_PAUSED','SUBSCRIPTION_EXTENDED','REFUND_REVERSED','TRANSFER','NON_RENEWING_PURCHASE','TEMPORARY_ENTITLEMENT_GRANT']);

export async function handler(req:Request):Promise<Response> {
  if(req.method==='OPTIONS') return new Response(null,{headers:cors});
  if(req.method!=='POST') return reply({error:'Method not allowed'},405);
  const path = new URL(req.url).pathname;
  const webhook = path.endsWith('/webhook');
  const iosSandboxWebhook = path.endsWith('/ios-sandbox/webhook');
  let event:Json|undefined;
  if(webhook) {
    const expected = Deno.env.get(iosSandboxWebhook
      ? 'REVENUECAT_IOS_SANDBOX_WEBHOOK_AUTH'
      : 'REVENUECAT_WEBHOOK_AUTH') ?? '';
    if(expected.length<32) return reply({error:'Webhook is not configured'},503);
    if(!await authorized(req.headers.get('authorization')??'',expected)) return reply({error:'Invalid authorization'},401);
    const raw=await req.text();
    if(raw.length>65536) return reply({error:'Payload too large'},413);
    const signing = Deno.env.get(iosSandboxWebhook
      ? 'REVENUECAT_IOS_SANDBOX_WEBHOOK_SIGNING_SECRET'
      : 'REVENUECAT_WEBHOOK_SIGNING_SECRET');
    if(signing && !await verifyHmac(raw,req.headers.get('x-revenuecat-webhook-signature')??'',signing)) return reply({error:'Invalid signature'},401);
    try {
      const parsed=JSON.parse(raw);
      event=parsed.event;
      if(parsed.api_version!=='1.0' || !event || typeof event.id!=='string' || !event.id.length || event.id.length>200 || typeof event.type!=='string') return reply({error:'Invalid event'},400);
      if(event.type==='TEST') return reply({received:true,test:true});
      if(!handled.has(event.type)) return reply({received:true,ignored:true});
      if(event.type!=='TRANSFER' && !['PRODUCTION','SANDBOX'].includes(event.environment)) return reply({error:'Invalid environment'},400);
      if (iosSandboxWebhook) {
        const appId = Deno.env.get('REVENUECAT_IOS_SANDBOX_APP_ID');
        if (!appId) return reply({error:'iOS sandbox app configuration missing'},503);
        if (event.app_id !== appId) return reply({error:'Unexpected app'},400);
        // RevenueCat may omit the environment for transfers. The account
        // allowlist is still enforced before reconciling either identity.
        const sandboxTransfer = event.type === 'TRANSFER' && event.environment == null;
        if (event.environment !== 'SANDBOX' && !sandboxTransfer) {
          return reply({error:'Invalid iOS sandbox environment'},400);
        }
      } else {
        const apps = JSON.parse(Deno.env.get('REVENUECAT_ALLOWED_APP_IDS') ?? '[]');
        if (!Array.isArray(apps) || !apps.length) return reply({error:'App configuration missing'},503);
        if (!apps.includes(event.app_id)) return reply({error:'Unexpected app'},400);
      }
    } catch { return reply({error:'Invalid event'},400); }
  }
  const admin=createClient(Deno.env.get('SUPABASE_URL')!,Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!,{auth:{persistSession:false,autoRefreshToken:false}});
  let user:string|undefined;
  if(!webhook) {
    const token=req.headers.get('authorization')??'';
    if(!token.startsWith('Bearer ')) return reply({error:'Authentication required'},401);
    const result=await admin.auth.getUser(token.slice(7));
    if(result.error || !result.data.user) return reply({error:'Authentication required'},401);
    user=result.data.user.id;
    try {
      const body=await req.json();
      if(body.action!=='refresh') return reply({error:'External checkout disabled; use native purchases'},410);
    } catch { return reply({error:'Invalid request'},400); }
  }
  const {data:settings,error}=await admin.from('strider_rc_settings').select('enabled,allow_sandbox,testers_only').eq('id',true).single();
  if(error || !settings?.enabled) return reply({error:'Native billing is not configured'},503);
  const sandboxEvent = iosSandboxWebhook || event?.environment === 'SANDBOX';
  if (sandboxEvent && !settings.allow_sandbox) return reply({received:true,ignored:true});
  const apiKey=Deno.env.get('REVENUECAT_API_KEY');
  if(!apiKey) return reply({error:'RevenueCat is not configured'},503);
  let config:NativeConfig;
  try {
    config={pro1:Deno.env.get('REVENUECAT_PRO1_ENTITLEMENT')??'strider_pro1',pro2:Deno.env.get('REVENUECAT_PRO2_ENTITLEMENT')??'strider_pro2',
      pro3:Deno.env.get('REVENUECAT_LEGEND_ENTITLEMENT')??'strider_legend',
      products:JSON.parse(Deno.env.get('REVENUECAT_PRODUCTS_JSON')??''),allowSandbox:false,
      sandboxAppleProducts: {
        pro1: Deno.env.get('REVENUECAT_IOS_SANDBOX_PRO1_PRODUCT_ID'),
        pro2: Deno.env.get('REVENUECAT_IOS_SANDBOX_PRO2_PRODUCT_ID'),
      },
    };
    if(config.pro1===config.pro2 || !config.products?.pro1 || !config.products?.pro2) throw new Error('Missing products');
  } catch { return reply({error:'Product configuration missing'},503); }
  const users=event ? eventUsers(event) : [user!];
  if(users.length>20) return reply({error:'Too many identities'},400);
  for(const id of users) {
    let allowSandbox = false;
    if (settings.testers_only || settings.allow_sandbox) {
      const tester = await admin.from('strider_billing_testers').select('user_id').eq('user_id',id).maybeSingle();
      if (tester.error) return reply({error:'Tester lookup unavailable'},503);
      if (!tester.data && (settings.testers_only || sandboxEvent)) {
        if (!webhook) return reply({error:'Closed billing test'},403);
        continue;
      }
      allowSandbox = settings.allow_sandbox === true && !!tester.data;
    }
    const lease=crypto.randomUUID(),eventId=event?.id??`refresh:${crypto.randomUUID()}`;
    let claimed=false;
    try {
      const claim=await admin.rpc('strider_rc_claim',{p_user:id,p_token:lease,p_event:eventId,p_refresh:!webhook});
      if(claim.error) throw claim.error;
      if(['missing','done','cooldown'].includes(claim.data)) continue;
      if(claim.data!=='claimed') return reply({error:'Reconciliation busy; retry required'},503);
      claimed=true;
      const response=await fetch(`https://api.revenuecat.com/v1/subscribers/${encodeURIComponent(id)}`,{
        headers:{Authorization:`Bearer ${apiKey}`,Accept:'application/json'},signal:AbortSignal.timeout(10000)});
      if(!response.ok) throw new Error('Provider unavailable');
      const snapshot=await response.json();
      const {access,snapshotMs}=resolveAccess(snapshot,{...config,allowSandbox});
      const framePack=permanentPurchase(snapshot,'strider_frame_pack','strider_frames_pack',allowSandbox);
      const trainingPack=permanentPurchase(snapshot,'strider_training_pack','strider_training_pack',allowSandbox);
      const entitlement = access.plan==='basic' ? null : snapshot.subscriber.entitlements[config[access.plan]!];
      const subscription = entitlement ? snapshot.subscriber.subscriptions[entitlement.product_identifier] : null;
      const paidSubscription = !!subscription && !['trial','intro'].includes(String(subscription.period_type).toLowerCase());
      const saved=await admin.rpc('strider_rc_apply',{p_user:id,p_token:lease,p_event:eventId,p_snapshot_ms:snapshotMs,p_access:{...access,frame_pack:framePack,training_pack:trainingPack,grant_subscription_unlocks:paidSubscription}});
      if(saved.error) throw saved.error;
    } catch {
      if(claimed) await admin.rpc('strider_rc_release',{p_user:id,p_token:lease});
      // Nenhum payload, token, recibo, e-mail ou segredo é registrado.
      return reply({error:'Reconciliation failed; retry required'},503);
    }
  }
  return reply({received:true,reconciled:true});
}
