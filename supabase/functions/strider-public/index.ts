import { createClient } from "npm:@supabase/supabase-js@2";

import { paginasLegais } from "./legal.ts";

const publicKey = "sb_publishable_gsfObncawnN8hiJEf6hwqQ_MkAxUahN";
const headers = { "Access-Control-Allow-Origin": "*", "Access-Control-Allow-Headers": "apikey, content-type" };
Deno.serve(async (req: Request) => {
  const url = new URL(req.url);
  const rota = url.pathname.split("/").filter(Boolean).at(-1) ?? "";
  if ((req.method === "GET" || req.method === "HEAD") &&
      Object.hasOwn(paginasLegais, rota)) {
    return new Response(req.method === "GET" ? paginasLegais[rota] : null, {
      headers: {
        "Content-Type": "text/plain; charset=utf-8",
        "Cache-Control": "public, max-age=300",
        "X-Content-Type-Options": "nosniff",
      },
    });
  }
  if (req.method === "OPTIONS") return new Response(null, {headers});
  if (req.method === "GET" && url.pathname.endsWith("/invite")) {
    const kind = url.searchParams.has("duel") ? "duel" : url.searchParams.has("profile") ? "profile" : url.searchParams.has("post") ? "post" : url.searchParams.has("challenge") ? "challenge" : "clan";
    const id = url.searchParams.get(kind) ?? "";
    if (!/^[a-f0-9]{8}-[a-f0-9]{4}-[a-f0-9]{4}-[a-f0-9]{4}-[a-f0-9]{12}$/i.test(id)) return new Response("Convite inválido", {status:400});
    const agent = req.headers.get("user-agent") ?? "";
    const target = /android/i.test(agent) ? `intent://${kind}/${id}#Intent;scheme=strider;package=com.felipegouvea.strider;end` : `strider://${kind}/${id}`;
    // O domínio padrão das Edge Functions força HTML para text/plain.
    // Redirecionamento HTTP mantém o convite utilizável sem hospedar HTML ali.
    if (/android|iphone|ipad|ipod/i.test(agent)) {
      return new Response(null,{status:302,headers:{Location:target,"Cache-Control":"no-store"}});
    }
    return new Response(`Convite Strider. Abra este link em um celular com o aplicativo instalado.\n\n${target}`,{headers:{"Content-Type":"text/plain; charset=utf-8","Cache-Control":"no-store"}});
  }
  if (req.method !== "POST" || !url.pathname.endsWith("/cleanup")) return new Response("Not found",{status:404});
  if (req.headers.get("apikey") !== publicKey) return new Response("Unauthorized",{status:401});
  // Endpoint fixo: não aceita caminhos nem IDs do chamador. Só remove stories
  // que o relógio do banco já marcou como expirados. Segredo fica no servidor.
  const admin = createClient(Deno.env.get("SUPABASE_URL")!,Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!);
  try {
    const {data:claim,error:claimError} = await admin.rpc("strider_claim_story_cleanup");
    if (claimError) throw claimError;
    if (!claim) return Response.json({removed:0,throttled:true},{headers});
    let removed=0;
    for(let batch=0;batch<10;batch++) {
      const {data,error}=await admin.rpc("strider_expired_story_paths");
      if(error)throw error;
      const paths=(data??[]) as string[];
      if(!paths.length)break;
      const deletion=await admin.storage.from("strider-media").remove(paths);
      if(deletion.error)throw deletion.error;
      const metadata=await admin.from("strider_media").delete().in("path",paths).eq("kind","story");
      if(metadata.error)throw metadata.error;
      removed+=paths.length;
    }
    return Response.json({removed},{headers});
  } catch (_) {return Response.json({error:"Cleanup failed; next scheduled call will retry."},{status:500,headers});}
});
