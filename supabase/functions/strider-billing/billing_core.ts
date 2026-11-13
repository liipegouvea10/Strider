export type BillingSettings = {
  enabled: boolean; allow_android: boolean; allow_ios: boolean; allow_web: boolean; pix_enabled: boolean;
  stripe_pro1_product: string | null; stripe_pro1_price: string | null;
  stripe_pro2_product: string | null; stripe_pro2_price: string | null;
};

export function platformEnabled(settings: BillingSettings, platform: string): boolean {
  return settings.enabled && (platform === 'android' ? settings.allow_android :
    platform === 'ios' ? settings.allow_ios : platform === 'web' ? settings.allow_web : false);
}

export function planForPrice(price: string, settings: BillingSettings): 'pro1' | 'pro2' | null {
  if (price && price === settings.stripe_pro1_price) return 'pro1';
  if (price && price === settings.stripe_pro2_price) return 'pro2';
  return null;
}

export function validUser(value: unknown): value is string {
  return typeof value === 'string' && /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i.test(value);
}

export async function verifyStripeSignature(body: string, signature: string, secret: string,
  nowSeconds = Math.floor(Date.now() / 1000)): Promise<boolean> {
  if (!secret || signature.length > 4096) return false;
  const fields = signature.split(',').map(part => part.trim());
  const timestamp = fields.find(part => /^t=\d+$/.test(part))?.slice(2);
  if (!timestamp || !Number.isSafeInteger(Number(timestamp)) || Math.abs(nowSeconds - Number(timestamp)) > 300) return false;
  const key = await crypto.subtle.importKey('raw', new TextEncoder().encode(secret),
    {name: 'HMAC', hash: 'SHA-256'}, false, ['verify']);
  for (const field of fields) {
    if (!/^v1=[0-9a-f]{64}$/i.test(field)) continue;
    const bytes = Uint8Array.from(field.slice(3).match(/../g)!, value => parseInt(value, 16));
    if (await crypto.subtle.verify('HMAC', key, bytes, new TextEncoder().encode(`${timestamp}.${body}`))) return true;
  }
  return false;
}
