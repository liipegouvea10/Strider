import {createClient} from 'npm:@supabase/supabase-js@2';
import {verifyEnvelope} from './validation.ts';
const headers={'Access-Control-Allow-Origin':'*','Access-Control-Allow-Headers':'authorization, apikey, content-type','Cache-Control':'no-store'};
Deno.serve(async(req:Request)=>{
 if(req.method==='OPTIONS')return new Response(null,{headers});
 if(req.method!=='POST')return Response.json({error:'Method not allowed'},{status:405,headers});
 const auth=req.headers.get('authorization');if(!auth?.startsWith('Bearer '))return Response.json({error:'Authentication required'},{status:401,headers});
 const admin=createClient(Deno.env.get('SUPABASE_URL')!,Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!,{auth:{persistSession:false}});
 const {data:user,error}=await admin.auth.getUser(auth.slice(7));if(error||!user.user)return Response.json({error:'Authentication required'},{status:401,headers});
 try{
  if(Number(req.headers.get('content-length')??0)>6000000)throw new Error('Payload too large');
  const raw=await req.text();if(raw.length>6000000)throw new Error('Payload too large');
  const verified=await verifyEnvelope(JSON.parse(raw),user.user.id);
  const {error:dbError}=await admin.rpc('strider_import_watch_run',{p_user:user.user.id,p_device:verified.run.device_id,p_platform:verified.run.platform,p_public_key:verified.publicKey,p_run:verified.run.run_id,p_digest:verified.hash,p_data:verified.normalized});
  if(dbError){if(['40001','40P01','55P03','57014'].includes(dbError.code))return Response.json({error:'Retry import'},{status:503,headers});throw new Error('Import rejected');}
  return Response.json({run_id:verified.run.run_id,digest:verified.hash,status:'imported',km:verified.normalized.km,seconds:verified.normalized.seconds,platform:verified.run.platform},{headers});
 }catch(e){return Response.json({error:e instanceof Error?e.message:'Import rejected'},{status:422,headers});}
});
