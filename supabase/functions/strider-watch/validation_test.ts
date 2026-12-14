import {normalize, verifyEnvelope, type WatchRun} from './validation.ts';
const owner='aaaaaaaa-aaaa-4111-8111-aaaaaaaaaaaa';
function assert(ok:unknown,message='Assertion failed'):asserts ok{if(!ok)throw Error(message);}
function rejects(fn:()=>unknown, message:string){try{fn();}catch{return;}throw Error(message);}
function fixture():WatchRun{
 const start=Date.parse('2026-11-29T12:00:00Z');
 return {version:1,owner,device_id:'bbbbbbbb-bbbb-4111-8111-bbbbbbbbbbbb',run_id:'cccccccc-cccc-4111-8111-cccccccccccc',platform:'wearos',started_ms:start,ended_ms:start+400000,offset_minutes:-180,active_ms:400000,distance_m:1300,
 intervals:[[start,start+400000]],route:Array.from({length:131},(_,i)=>({lat:i*10/6371000*180/Math.PI,lng:0,t:start+i*3000,acc:5,segment:0,alt:100+i*.1,mocked:false})),hr:[],kcal:null};
}
const now=Date.parse('2026-11-29T14:00:00Z');
Deno.test('recalculates km, partial splits, moving time, privacy and missing sensors',()=>{
 const r=normalize(fixture(),owner,now);assert(Math.abs(r.km-1.3)<1e-6);assert(r.seconds===400);
 assert(r.details.splits.length===2);assert(Math.abs(r.details.splits[0].m-1000)<1e-6);assert(Math.abs(r.details.splits[1].m-300)<1e-6);
 assert(Math.abs(r.details.splits.reduce((a,s)=>a+s.s,0)-400)<1e-6);assert(r.details.visibility==='private'&&r.details.muted);assert(!('kcal' in r.details));assert(r.telemetry.heart_rate_avg===null);
});
Deno.test('does not connect GPS or charge paused time across resume',()=>{
 const r=fixture(),s=r.started_ms;r.intervals=[[s,s+200000],[s+300000,s+500000]];r.ended_ms=s+500000;
 r.route=[{lat:0,lng:0,t:s,acc:5,segment:0},{lat:.004,lng:0,t:s+180000,acc:5,segment:0},{lat:1,lng:0,t:s+300000,acc:5,segment:1},{lat:1.004,lng:0,t:s+480000,acc:5,segment:1}];r.distance_m=889.559413;
 const n=normalize(r,owner,now);assert(Math.abs(n.km-.889559413)<1e-5);assert(n.seconds===400);assert(Math.abs(n.details.splits[0].s-400)<1e-6);
});
Deno.test('rejects owner substitution, mock GPS, overlapping pauses and distance tampering',()=>{
 const r=fixture();rejects(()=>normalize(r,'dddddddd-dddd-4111-8111-dddddddddddd',now),'Wrong owner accepted');
 r.route[4].mocked=true;rejects(()=>normalize(r,owner,now),'Mock accepted');r.route[4].mocked=false;
 r.intervals.push([r.started_ms,r.ended_ms]);rejects(()=>normalize(r,owner,now),'Overlap accepted');r.intervals.pop();
 r.distance_m=99999;rejects(()=>normalize(r,owner,now),'Distance forgery accepted');
});
Deno.test('filters poor GPS accuracy and stationary jitter without inventing distance',()=>{
 const r=fixture();r.route.splice(20,0,{lat:50,lng:0,t:r.route[19].t+1000,acc:100,segment:0});const n=normalize(r,owner,now);assert(Math.abs(n.km-1.3)<1e-6);
 r.route=r.route.map((p,i)=>({...p,lat:i%2*.000001,acc:15}));r.distance_m=0;rejects(()=>normalize(r,owner,now),'Stationary jitter credited');
});
Deno.test('rejects sustained vehicle speed even with slow total average',()=>{
 const r=fixture();r.route=r.route.map((p,i)=>({...p,t:r.started_ms+i*1000}));r.active_ms=1000000;r.ended_ms=r.started_ms+1000000;r.intervals=[[r.started_ms,r.ended_ms]];
 rejects(()=>normalize(r,owner,now),'Vehicle accepted');
});
Deno.test('signature binds immutable payload and account',async()=>{
 const pair=await crypto.subtle.generateKey({name:'ECDSA',namedCurve:'P-256'},true,['sign','verify']);
 const b64=(v:ArrayBuffer)=>btoa(String.fromCharCode(...new Uint8Array(v)));
 const bytes=new TextEncoder().encode(JSON.stringify(fixture()));
 const envelope={payload:b64(bytes.buffer),signature:b64(await crypto.subtle.sign({name:'ECDSA',hash:'SHA-256'},pair.privateKey,bytes)),public_key:b64(await crypto.subtle.exportKey('spki',pair.publicKey))};
 const result=await verifyEnvelope(envelope,owner,now);assert(result.hash.length===64);assert(result.normalized.seconds===400);
 let failed=false;try{await verifyEnvelope({...envelope,payload:b64(new TextEncoder().encode(JSON.stringify({...fixture(),distance_m:2000})).buffer)},owner,now);}catch{failed=true;}assert(failed,'Tampered signature accepted');
 failed=false;try{await verifyEnvelope(envelope,'dddddddd-dddd-4111-8111-dddddddddddd',now);}catch{failed=true;}assert(failed,'Wrong account accepted');
});
