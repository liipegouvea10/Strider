import {validUser, type NativeAccess, type NativeConfig} from './revenuecat_core.ts';
type Json=Record<string,any>;
export const coinProducts:Record<string,number>={strider_coins_150:150,strider_coins_500:500,strider_coins_2000:2000,strider_coins_5000:5000};
/** Called only after webhook authentication and app/environment allowlisting.
 * The client never supplies quantity, tier or a transaction to this function.
 */
export function storeCredit(event:Json|undefined,snapshot:Json,access:NativeAccess,config:NativeConfig):Json|null {
 if(!event || !validUser(event.app_user_id) || !['APP_STORE','PLAY_STORE'].includes(event.store)
  || !['PRODUCTION','SANDBOX'].includes(event.environment)
  || (event.environment==='SANDBOX' && !config.allowSandbox)) return null;
 const coins=Object.hasOwn(coinProducts,event.product_id);
 const store=event.store==='PLAY_STORE'?'play_store':'app_store';
 const paidPlan = (['pro3','pro2','pro1'] as const).find(plan => config.products[plan]?.[store]?.includes(event.product_id)===true);
 const renewalProduct = paidPlan==='pro3'?'legend_renewal':paidPlan==='pro2'?'pro2_renewal':'pro1_renewal';
 let product:string,refund=false;
 if(coins && event.type==='NON_RENEWING_PURCHASE') {
  const purchases=snapshot.subscriber?.non_subscriptions?.[event.product_id];
  if(!Number.isSafeInteger(event.purchased_at_ms) || !Array.isArray(purchases) || !purchases.some(p=>
   p.store===store && p.is_sandbox===(event.environment==='SANDBOX') && !p.refunded_at
   && Date.parse(p.purchase_date)===event.purchased_at_ms)) throw new Error('Purchase not yet verified');
  product=event.product_id;
 } else if(coins && event.type==='CANCELLATION') {
  product=event.product_id;refund=true;
 } else if(paidPlan && ['INITIAL_PURCHASE','RENEWAL'].includes(event.type) && access.plan===paidPlan && event.price>0 && event.period_type!=='TRIAL') {
  // A current, verified native subscription corroborates the paid renewal.
  product=renewalProduct;
 } else if(paidPlan && event.type==='CANCELLATION' && snapshot.subscriber?.subscriptions?.[event.product_id]?.refunded_at) {
  product=renewalProduct;refund=true;
 } else return null;
 if(typeof event.transaction_id!=='string' || !event.transaction_id.length || event.transaction_id.length>255) throw new Error('Missing transaction');
 return {p_user:event.app_user_id,p_store:event.store,p_environment:event.environment,
  p_transaction:event.transaction_id,p_product:product,p_refund:refund};
}
