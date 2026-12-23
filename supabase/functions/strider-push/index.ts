import { createClient } from "npm:@supabase/supabase-js@2";

type Credential = {
  project_id: string;
  client_email: string;
  private_key: string;
};
type Job = {
  id: string;
  recipient: string;
  actor_name: string;
  duel_id: string | null;
  post_id?: string | null;
  kind?: string;
  session_id?: string;
  training_title?: string;
  tokens: string[];
};
const encode = (v: Uint8Array) =>
  btoa(String.fromCharCode(...v)).replaceAll("+", "-").replaceAll("/", "_")
    .replaceAll("=", "");
async function accessToken(c: Credential) {
  const now = Math.floor(Date.now() / 1000);
  const text = new TextEncoder();
  const unsigned =
    encode(text.encode(JSON.stringify({ alg: "RS256", typ: "JWT" }))) + "." +
    encode(
      text.encode(
        JSON.stringify({
          iss: c.client_email,
          scope: "https://www.googleapis.com/auth/firebase.messaging",
          aud: "https://oauth2.googleapis.com/token",
          iat: now,
          exp: now + 3600,
        }),
      ),
    );
  const pem = c.private_key.replace(/-----[^-]+-----|\s/g, "");
  const key = await crypto.subtle.importKey(
    "pkcs8",
    Uint8Array.from(atob(pem), (v) => v.charCodeAt(0)),
    { name: "RSASSA-PKCS1-v1_5", hash: "SHA-256" },
    false,
    ["sign"],
  );
  const signature = new Uint8Array(
    await crypto.subtle.sign("RSASSA-PKCS1-v1_5", key, text.encode(unsigned)),
  );
  const response = await fetch("https://oauth2.googleapis.com/token", {
    method: "POST",
    headers: { "Content-Type": "application/x-www-form-urlencoded" },
    body: new URLSearchParams({
      grant_type: "urn:ietf:params:oauth:grant-type:jwt-bearer",
      assertion: unsigned + "." + encode(signature),
    }),
    signal: AbortSignal.timeout(15000),
  });
  if (!response.ok) throw new Error("Firebase authentication unavailable");
  const body = await response.json();
  if (typeof body.access_token !== "string") {
    throw new Error("Firebase authentication unavailable");
  }
  return body.access_token as string;
}

Deno.serve(async (request) => {
  const secret = Deno.env.get("STRIDER_PUSH_WORKER_SECRET");
  if (!secret || !Deno.env.get("FIREBASE_SERVICE_ACCOUNT_JSON")) {
    return Response.json({ error: "Push configuration pending" }, {
      status: 503,
    });
  }
  if (
    request.method !== "POST" ||
    request.headers.get("Authorization") !== `Bearer ${secret}`
  ) return Response.json({ error: "Unauthorized" }, { status: 401 });
  try {
    const credential = JSON.parse(
      Deno.env.get("FIREBASE_SERVICE_ACCOUNT_JSON")!,
    ) as Credential;
    if (
      !/^[a-z][a-z0-9-]{4,62}$/.test(credential.project_id) ||
      !credential.private_key || !credential.client_email
    ) throw new Error("Invalid Firebase configuration");
    const token = await accessToken(credential);
    const db = createClient(
      Deno.env.get("SUPABASE_URL")!,
      Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!,
      { auth: { persistSession: false, autoRefreshToken: false } },
    );
    const claim = await db.rpc("strider_claim_push");
    if (claim.error) throw new Error("Queue unavailable");
    let sent = 0;
    for (const job of claim.data as Job[]) {
      const training = job.kind === "training_due" || job.kind === "training_missed";
      const workout = job.training_title || "Treino";
      const actor = job.actor_name || "Corredor";
      const activity = job.kind === "run";
      const notification = activity
        ? { title: "Nova atividade no Strider", body: `${actor} compartilhou uma atividade. Abra para conferir.` }
        : training
        ? job.kind === "training_due"
          ? { title: "Hoje tem treino no Strider", body: `${workout}. Abra a planilha para começar.` }
          : { title: "Seu treino ficou pendente", body: `${workout}. Consulte a planilha para reorganizar a semana.` }
        : { title: "Novo Desafio no Strider!", body: `@${actor} convidou você para um duelo 1x1.` };
      const destination = activity
        ? { post_id: job.post_id! }
        : training
        ? { session_id: job.session_id! }
        : { duel_id: job.duel_id! };
      let failure: string | null = job.tokens.length
        ? null
        : "No registered device";
      let delivered = 0;
      await Promise.all(job.tokens.map(async (device) => {
        try {
          const response = await fetch(
            `https://fcm.googleapis.com/v1/projects/${credential.project_id}/messages:send`,
            {
              method: "POST",
              headers: {
                Authorization: `Bearer ${token}`,
                "Content-Type": "application/json",
              },
              body: JSON.stringify({
                message: {
                  token: device,
                  notification,
                  data: {
                    recipient: job.recipient,
                    ...destination,
                    notification_id: job.id,
                  },
                  android: {
                    priority: "high",
                    ttl: "3600s",
                    notification: {
                      channel_id: "strider_social_v1",
                      tag: job.id,
                      icon: "strider_emblem",
                      color: "#19A94D",
                    },
                  },
                  apns: {
                    headers: {
                      "apns-collapse-id": job.id,
                      "apns-push-type": "alert",
                      "apns-priority": "10",
                    },
                    payload: { aps: { sound: "default" } },
                  },
                },
              }),
              signal: AbortSignal.timeout(15000),
            },
          );
          if (!response.ok) {
            const data = await response.json().catch(() => ({}));
            const details = data?.error?.details as
              | { errorCode?: string }[]
              | undefined;
            if (details?.some((d) => d.errorCode === "UNREGISTERED")) {
              await db.from("strider_push_devices").delete().eq("token", device)
                .eq("user_id", job.recipient);
            } else failure = `FCM HTTP ${response.status}`;
          } else delivered++;
        } catch (_) {
          failure = "Temporary delivery failure";
        }
      }));
      if (delivered === 0 && failure === null) failure = "No registered device";
      const finish = await db.rpc("strider_finish_push", {
        p_id: job.id,
        p_error: failure,
      });
      if (finish.error) throw new Error("Queue update unavailable");
      if (!failure) sent++;
    }
    return Response.json({ sent });
  } catch (_) {
    return Response.json({ error: "Push delivery unavailable" }, {
      status: 502,
    });
  }
});
