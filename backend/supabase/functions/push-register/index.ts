// POST /functions/v1/push-register
//   { action: "register",   token, platform: "android"|"ios"|"web", topics: [...] }
//   { action: "unregister", token }
// بيسجّل/بيمسح جهاز (FCM token) لإشعارات الجهاز. التسجيل بيتكرّر مع كل فتح للتطبيق عشان last_seen_at.
// حد الطلبات: ٢٠ طلب كل ١٠ دقايق لكل IP.
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";
import { corsHeaders, json, tooMany } from "../_shared/http.ts";
import { clientIp, limit } from "../_shared/ratelimit.ts";

const admin = createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!);
const TOPICS = ["issue", "activity", "update"];
const PLATFORMS = ["android", "ios", "web"];
const TOKEN_RE = /^[\w\-:.]{50,4096}$/;

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: corsHeaders });
  if (req.method !== "POST") return json({ error: "method_not_allowed" }, 405);

  const l = await limit(admin, "push_ip", clientIp(req), 20, 600);
  if (!l.ok) return tooMany(l.retryAfter);

  let body: { action?: unknown; token?: unknown; platform?: unknown; topics?: unknown };
  try {
    body = await req.json();
  } catch {
    return json({ error: "bad_json" }, 400);
  }
  const token = String(body.token ?? "");
  if (!TOKEN_RE.test(token)) return json({ error: "invalid_token" }, 400);

  if (body.action === "unregister") {
    await admin.from("push_tokens").delete().eq("token", token);
    return json({ status: "unregistered" });
  }

  const platform = String(body.platform ?? "");
  if (!PLATFORMS.includes(platform)) return json({ error: "invalid_platform" }, 400);
  const topics = (Array.isArray(body.topics) ? body.topics : []).map(String).filter((t) => TOPICS.includes(t));

  if (topics.length === 0) {
    // مفيش أنواع مختارة = مفيش إشعارات، فنمسح التوكن
    await admin.from("push_tokens").delete().eq("token", token);
    return json({ status: "unregistered" });
  }
  const { error } = await admin
    .from("push_tokens")
    .upsert({ token, platform, topics, last_seen_at: new Date().toISOString() }, { onConflict: "token" });
  if (error) {
    console.error(error);
    return json({ error: "db" }, 500);
  }
  return json({ status: "registered" });
});
