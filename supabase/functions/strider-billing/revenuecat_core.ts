export type NativeAccess = {plan:'basic'} | {
  plan:'pro1'|'pro2'|'pro3';provider:'apple'|'googleplay';environment:'PRODUCTION'|'SANDBOX';starts_at:string;expires_at:string;
};
export type ProductMap = Record<'pro1'|'pro2', Record<'app_store'|'play_store',string[]>> & Partial<Record<'pro3',Record<'app_store'|'play_store',string[]>>>;
export type NativeConfig = {
  pro1:string;pro2:string;pro3?:string;products:ProductMap;allowSandbox:boolean;
  sandboxAppleProducts?: Partial<Record<'pro1'|'pro2'|'pro3',string>>;
};
type Json = Record<string, any>;
const object = (value:unknown):value is Json => !!value && typeof value==='object' && !Array.isArray(value);
export const validUser = (value:unknown):value is string => typeof value==='string' && /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/.test(value);
const date = (value:unknown):number => typeof value==='string' ? Date.parse(value) : NaN;
export function resolveAccess(data:unknown, config:NativeConfig, now=Date.now()): {access:NativeAccess;snapshotMs:number} {
  if (!object(data) || !object(data.subscriber) || !object(data.subscriber.entitlements) || !object(data.subscriber.subscriptions)
    || !Number.isSafeInteger(data.request_date_ms) || data.request_date_ms<=0 || data.request_date_ms>now+300000) throw new Error('Invalid subscriber snapshot');
  for (const plan of ['pro3','pro2','pro1'] as const) {
    if (!config[plan]) continue;
    const entitlement = data.subscriber.entitlements[config[plan]!];
    if (!object(entitlement) || typeof entitlement.product_identifier!=='string') continue;
    const sub = data.subscriber.subscriptions[entitlement.product_identifier];
    if (!object(sub) || !['app_store','play_store'].includes(sub.store) || typeof sub.is_sandbox!=='boolean' || sub.refunded_at) continue;
    if (sub.is_sandbox && !config.allowSandbox) continue;
    const allowed = config.products[plan]?.[sub.store as 'app_store'|'play_store'];
    const sandboxAppleProduct = sub.store === 'app_store' && sub.is_sandbox
      && config.sandboxAppleProducts?.[plan] === entitlement.product_identifier;
    if (!sandboxAppleProduct && (!Array.isArray(allowed) || !allowed.includes(entitlement.product_identifier))) continue;
    const start = date(entitlement.purchase_date), end = date(entitlement.expires_date);
    if (!Number.isFinite(start) || !Number.isFinite(end) || end<=start || start>now+300000) continue;
    const grace = [end,date(entitlement.grace_period_expires_date),date(sub.grace_period_expires_date)].filter(Number.isFinite);
    const expires = Math.max(...grace);
    if (expires<=now) continue;
    return {snapshotMs:data.request_date_ms,access:{plan,provider:sub.store==='app_store'?'apple':'googleplay',
      environment:sub.is_sandbox?'SANDBOX':'PRODUCTION',starts_at:new Date(start).toISOString(),expires_at:new Date(expires).toISOString()}};
  }
  return {snapshotMs:data.request_date_ms,access:{plan:'basic'}};
}
export function eventUsers(event:Json):string[] {
  const values = event.type==='TRANSFER' ? [...(Array.isArray(event.transferred_from)?event.transferred_from:[]),...(Array.isArray(event.transferred_to)?event.transferred_to:[])] : [event.app_user_id];
  // Nunca distribui benefícios para todos os aliases de uma conta.
  return [...new Set(values.filter(validUser))].sort();
}
export async function authorized(actual:string, expected:string):Promise<boolean> {
  if (!expected || expected.length<32 || !actual || actual.length>4096) return false;
  const hash = async (s:string) => new Uint8Array(await crypto.subtle.digest('SHA-256',new TextEncoder().encode(s)));
  const a=await hash(actual),b=await hash(expected);let diff=0;
  for(let i=0;i<a.length;i++) diff|=a[i]^b[i];
  return diff===0;
}
export async function verifyHmac(body:string, header:string, secret:string, now=Math.floor(Date.now()/1000)):Promise<boolean> {
  if(!secret || header.length>4096) return false;
  const parts=header.split(',').map(v=>v.trim());
  const stamp=parts.find(v=>/^t=\d+$/.test(v))?.slice(2);
  if(!stamp || !Number.isSafeInteger(Number(stamp)) || Math.abs(now-Number(stamp))>300) return false;
  const key=await crypto.subtle.importKey('raw',new TextEncoder().encode(secret),{name:'HMAC',hash:'SHA-256'},false,['verify']);
  for(const part of parts) {
    if(!/^v1=[0-9a-f]{64}$/i.test(part)) continue;
    const bytes=Uint8Array.from(part.slice(3).match(/../g)!,v=>parseInt(v,16));
    if(await crypto.subtle.verify('HMAC',key,bytes,new TextEncoder().encode(`${stamp}.${body}`))) return true;
  }
  return false;
}
