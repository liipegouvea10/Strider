import {createClient} from 'npm:@supabase/supabase-js@2';
const cors={'Access-Control-Allow-Origin':'*','Access-Control-Allow-Headers':'authorization,apikey,content-type,x-client-info'};
const reply=(data:unknown,status=200)=>Response.json(data,{status,headers:cors});
export function parseWeather(data:any,now=Date.now()):{conditions:string[];observedAt:string} {
 if(!Array.isArray(data?.weather) || !Number.isFinite(data.dt) || data.dt*1000<now-5400000 || data.dt*1000>now+300000) throw new Error('Invalid provider response');
 const allowed=new Set(['Thunderstorm','Drizzle','Rain','Snow','Mist','Smoke','Haze','Dust','Fog','Sand','Ash','Squall','Tornado','Clear','Clouds']);
 const conditions=[...new Set<string>(data.weather.map((w:any)=>w.main).filter((v:unknown)=>typeof v==='string' && allowed.has(v)))];
 if(!conditions.length || conditions.length>10) throw new Error('Invalid weather condition');
 return {conditions,observedAt:new Date(data.dt*1000).toISOString()};
}
export async function handler(req:Request):Promise<Response> {
 if(req.method==='OPTIONS') return new Response(null,{headers:cors});
 if(req.method!=='POST') return reply({error:'Method not allowed'},405);
 const auth=req.headers.get('authorization')??'';
 if(!auth.startsWith('Bearer ')) return reply({error:'Authentication required'},401);
 const admin=createClient(Deno.env.get('SUPABASE_URL')!,Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!,{auth:{persistSession:false,autoRefreshToken:false}});
 const {data:user,error}=await admin.auth.getUser(auth.slice(7));
 if(error || !user.user) return reply({error:'Authentication required'},401);
 let body:any;
 try {
  const text=await req.text();if(text.length>2048) return reply({error:'Payload too large'},413);
  body=JSON.parse(text);
  if(typeof body.run_id!=='string' || !/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/.test(body.run_id)
   || !['start','end'].includes(body.phase) || !Number.isFinite(body.lat) || !Number.isFinite(body.lon)
   || Math.abs(body.lat)>90 || Math.abs(body.lon)>180) return reply({error:'Invalid observation'},400);
 }catch{return reply({error:'Invalid request'},400);}
 const key=Deno.env.get('OPENWEATHER_API_KEY');
 if(!key) return reply({available:false,reason:'weather_not_configured'},503);
 const params={p_user:user.user.id,p_run:body.run_id,p_phase:body.phase};
 try {
  const lat=Math.round(body.lat*50)/50,lon=Math.round(body.lon*50)/50;
  const claim=await admin.rpc('strider_weather_claim',{...params,p_lat:lat,p_lon:lon});
  if(claim.error) throw claim.error;
  if(['done','pending','limited'].includes(claim.data?.state)) return reply({available:claim.data.state==='done'});
  let conditions:string[],observedAt:string;
  if(claim.data?.state==='cached') {conditions=claim.data.conditions;observedAt=claim.data.observed_at;}
  else if(claim.data?.state==='fetch') {
   const url=new URL('https://api.openweathermap.org/data/2.5/weather');
   url.search=new URLSearchParams({lat:String(lat),lon:String(lon),appid:key,units:'metric'}).toString();
   const response=await fetch(url,{signal:AbortSignal.timeout(3500)});
   if(!response.ok) throw new Error('Weather provider unavailable');
   ({conditions,observedAt}=parseWeather(await response.json()));
  } else throw new Error('Unexpected claim');
  const saved=await admin.rpc('strider_weather_commit',{...params,p_conditions:conditions,p_observed_at:observedAt});
  if(saved.error) throw saved.error;
  return reply({available:true,source:'OpenWeather'});
 } catch {return reply({available:false,reason:'weather_unavailable'},503);}
}
