export type Point = {lat:number;lng:number;t:number;acc:number;segment:number;alt?:number|null;mocked?:boolean};
export type WatchRun = {version:number;owner:string;device_id:string;run_id:string;platform:string;started_ms:number;ended_ms:number;offset_minutes:number;active_ms:number;distance_m:number;intervals:number[][];route:Point[];hr:{t:number;bpm:number}[];kcal:number|null;splits?:unknown};
export const uuid = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
const finite=(v:unknown):v is number=>typeof v==='number'&&Number.isFinite(v);
function requireThat(ok:unknown,message:string):asserts ok {if(!ok)throw new Error(message);}
export function distance(a:Point,b:Point){const r=Math.PI/180,x=(b.lat-a.lat)*r,y=(b.lng-a.lng)*r,v=Math.sin(x/2)**2+Math.cos(a.lat*r)*Math.cos(b.lat*r)*Math.sin(y/2)**2;return 6371000*2*Math.atan2(Math.sqrt(v),Math.sqrt(Math.max(0,1-v)));}
export function normalize(run:WatchRun,owner:string,now=Date.now()){
 requireThat(run&&run.version===1&&run.owner===owner&&uuid.test(run.owner)&&uuid.test(run.run_id)&&uuid.test(run.device_id),'Invalid identity');
 requireThat(['wearos','watchos'].includes(run.platform),'Invalid platform');
 requireThat(finite(run.started_ms)&&finite(run.ended_ms)&&run.started_ms>=1577836800000&&run.ended_ms>run.started_ms&&run.ended_ms<=now+300000&&run.ended_ms-run.started_ms<=604800000,'Invalid time');
 requireThat(Number.isInteger(run.offset_minutes)&&Math.abs(run.offset_minutes)<=840,'Invalid timezone');
 requireThat(Array.isArray(run.intervals)&&run.intervals.length>0&&run.intervals.length<=1000,'Invalid intervals');
 let active=0,lastEnd=run.started_ms;const before:number[]=[];
 for(const interval of run.intervals){requireThat(Array.isArray(interval)&&interval.length===2&&interval.every(finite)&&interval[0]>=lastEnd&&interval[1]>interval[0]&&interval[1]<=run.ended_ms,'Invalid pause timeline');before.push(active);active+=interval[1]-interval[0];lastEnd=interval[1];}
 requireThat(active>=1000&&active<=86400000&&finite(run.active_ms)&&Math.abs(active-run.active_ms)<=1000,'Invalid active duration');
 requireThat(Array.isArray(run.route)&&run.route.length>=2&&run.route.length<=20000,'Invalid GPS');
 let anchor:Point|undefined,meters=0,lastT=-Infinity,lastMs=0,splitM=0,splitMs=0,splitE=0,hasElev=true,fastM=0,fastS=0;
 const route:Point[]=[],splits:{m:number;s:number;e:number|null}[]=[],series:number[]=[];
 let windowM=0,windowMs=0;
 for(const p of run.route){
  requireThat(p&&[p.lat,p.lng,p.t,p.acc].every(finite)&&Math.abs(p.lat)<=90&&Math.abs(p.lng)<=180&&!p.mocked&&Number.isInteger(p.segment)&&p.segment>=0&&p.segment<run.intervals.length,'Invalid location');
  requireThat(p.t>lastT&&p.t>=run.intervals[p.segment][0]&&p.t<=run.intervals[p.segment][1],'Invalid GPS timestamp');lastT=p.t;
  if(p.acc<=0||p.acc>20)continue;
  if(anchor&&p.segment<anchor.segment)throw new Error('Invalid segment order');
  if(!anchor||p.segment!==anchor.segment){anchor=p;route.push(p);continue;}
  const m=distance(anchor,p),dt=(p.t-anchor.t)/1000;
  if(m<Math.min(8,Math.max(3,Math.max(anchor.acc,p.acc)*.5)))continue;
  const kmh=m/dt*3.6;if(kmh>45)continue;
  if(kmh>22){fastM+=m;fastS+=dt;}else{fastM=0;fastS=0;}
  requireThat(!(fastM>=400&&fastS>=60),'Speed incompatible with running');
  const elapsed=before[p.segment]+p.t-run.intervals[p.segment][0],deltaMs=elapsed-lastMs;
  requireThat(deltaMs>=0,'Invalid active GPS timeline');
  const altitude=finite(p.alt)&&finite(anchor.alt)?p.alt!-anchor.alt!:null;
  let rest=m;
  while(rest>1e-7){const part=Math.min(rest,1000-splitM);splitM+=part;splitMs+=deltaMs*part/m;if(altitude==null)hasElev=false;else splitE+=altitude*part/m;
   if(splitM>=999.999999){splits.push({m:splitM,s:splitMs/1000,e:hasElev?splitE:null});splitM=0;splitMs=0;splitE=0;hasElev=true;}rest-=part;}
  windowM+=m;windowMs+=deltaMs;if(windowM>=50){series.push(windowMs/windowM);windowM=0;windowMs=0;}
  meters+=m;lastMs=elapsed;anchor=p;route.push(p);
 }
 requireThat(meters>5&&meters<1000000&&active/1000>0&&meters/active*3600<=22,'Speed or distance incompatible with running');
 requireThat(finite(run.distance_m)&&Math.abs(run.distance_m-meters)<=Math.max(30,meters*.05),'Distance does not match GPS');
 const extra=Math.max(0,active-lastMs);
 if(splitM>1e-6)splits.push({m:splitM,s:(splitMs+extra)/1000,e:hasElev?splitE:null});else if(splits.length)splits.at(-1)!.s+=extra/1000;
 if(windowM>0)series.push((windowMs+extra)/windowM);
 const pace:number[]=[];const step=Math.max(1,Math.ceil(series.length/300));for(let i=0;i<series.length;i+=step){const part=series.slice(i,i+step);pace.push(part.reduce((a,b)=>a+b,0)/part.length);}
 requireThat(Array.isArray(run.hr)&&run.hr.length<=20000,'Invalid heart rate samples');
 for(const h of run.hr)requireThat(h&&finite(h.t)&&finite(h.bpm)&&h.t>=run.started_ms&&h.t<=run.ended_ms&&h.bpm>=25&&h.bpm<=250,'Invalid heart rate');
 requireThat(run.kcal===null||finite(run.kcal)&&run.kcal>=0&&run.kcal<=100000,'Invalid energy');
 return {km:meters/1000,seconds:Math.max(1,Math.round(active/1000)),route:route.map(p=>({lat:p.lat,lng:p.lng})),started_at:new Date(run.started_ms).toISOString(),recorded_at:new Date(run.ended_ms).toISOString(),offset_minutes:run.offset_minutes,
 details:{title:'Corrida no Strider Watch',activity_type:'run',description:'',private_notes:'',visibility:'private',muted:true,media:[],tag:'Treino leve',effort:'Moderado',splits,pace_series:pace,...run.kcal===null?{}:{kcal:run.kcal}},
 telemetry:{route,hr:run.hr,intervals:run.intervals,heart_rate_avg:run.hr.length?run.hr.reduce((a,h)=>a+h.bpm,0)/run.hr.length:null,kcal:run.kcal,platform:run.platform,energy_kind:run.platform==='watchos'?'active':'total'}};
}
export function decode64(v:string){requireThat(typeof v==='string'&&v.length<=6000000,'Invalid encoding');try{return Uint8Array.from(atob(v),c=>c.charCodeAt(0));}catch{throw new Error('Invalid encoding');}}
export async function verifyEnvelope(envelope:Record<string,unknown>,owner:string,now=Date.now()){
 requireThat(typeof envelope.payload==='string'&&typeof envelope.signature==='string'&&typeof envelope.public_key==='string','Invalid envelope');
 const bytes=decode64(envelope.payload);requireThat(bytes.length<=4000000,'Payload too large');
 const keyBytes=decode64(envelope.public_key),signature=decode64(envelope.signature);requireThat(keyBytes.length<=512&&signature.length===64,'Invalid signing key');
 const key=await crypto.subtle.importKey('spki',keyBytes,{name:'ECDSA',namedCurve:'P-256'},false,['verify']);
 requireThat(await crypto.subtle.verify({name:'ECDSA',hash:'SHA-256'},key,signature,bytes),'Invalid signature');
 const run=JSON.parse(new TextDecoder('utf-8',{fatal:true}).decode(bytes)) as WatchRun;
 const normalized=normalize(run,owner,now);
 const hash=Array.from(new Uint8Array(await crypto.subtle.digest('SHA-256',bytes)),b=>b.toString(16).padStart(2,'0')).join('');
 return {run,normalized,hash,publicKey:envelope.public_key};
}
