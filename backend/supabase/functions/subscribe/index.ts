// POST /functions/v1/subscribe
//   { email, topics: ["issue","activity","update"] }          → اشتراك بيتفعّل على طول (من غير إيميل تأكيد)
//   { action: "unsubscribe", email }                           → إلغاء، وبيتقبل بس لو المستخدم مسجّل دخول بنفس الإيميل
// بيكتب في جدول subscribers بالـservice role، والتطبيق نفسه مش بيكتب فيه مباشرة.
//
// حدود الطلبات (تقدر تغيّر الرقم العام من سر MAX_NEW_SUBS_PER_DAY):
//   - لكل IP:         ٥ طلبات اشتراك كل ١٠ دقايق  (و١٠ طلبات إلغاء كل ١٠ دقايق)
//   - على الموقع كله:  ٢٠٠ اشتراك جديد كل ٢٤ ساعة (عشان محدش يملا القايمة بإيميلات وهمية)
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";
import { corsHeaders, json, tooMany } from "../_shared/http.ts";
import { clientIp, envInt, limit } from "../_shared/ratelimit.ts";

const SUPABASE_URL = Deno.env.get("SUPABASE_URL")!;
const admin = createClient(SUPABASE_URL, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!);
const TOPICS = ["issue", "activity", "update"];
const EMAIL_RE = /^[^\s@]+@[^\s@]+\.[^\s@]{2,}$/;
const MAX_NEW_SUBS_PER_DAY = envInt("MAX_NEW_SUBS_PER_DAY", 200);
const TEN_MIN = 600;
const DAY = 86400;

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: corsHeaders });
  if (req.method !== "POST") return json({ error: "method_not_allowed" }, 405);

  let body: { email?: unknown; topics?: unknown; action?: unknown };
  try {
    body = await req.json();
  } catch {
    return json({ error: "bad_json" }, 400);
  }

  const email = String(body.email ?? "").trim().toLowerCase();
  if (!EMAIL_RE.test(email) || email.length > 254) return json({ error: "invalid_email" }, 400);
  const ip = clientIp(req);

  // ---------- إلغاء الاشتراك من جوه التطبيق ----------
  if (body.action === "unsubscribe") {
    const l = await limit(admin, "unsub_ip", ip, 10, TEN_MIN);
    if (!l.ok) return tooMany(l.retryAfter);
    const jwt = (req.headers.get("Authorization") ?? "").replace(/^Bearer\s+/i, "");
    const { data } = await admin.auth.getUser(jwt);
    if (!data?.user?.email || data.user.email.toLowerCase() !== email) return json({ error: "forbidden" }, 403);
    await admin.from("subscribers").update({ status: "unsubscribed" }).eq("email", email);
    return json({ status: "unsubscribed" });
  }

  // ---------- اشتراك ----------
  const topics = (Array.isArray(body.topics) ? body.topics : []).map(String).filter((t) => TOPICS.includes(t));
  if (topics.length === 0) return json({ error: "no_topics" }, 400);

  const byIp = await limit(admin, "sub_ip", ip, 5, TEN_MIN);
  if (!byIp.ok) return tooMany(byIp.retryAfter);

  const { data: existing } = await admin.from("subscribers").select("status, token").eq("email", email).maybeSingle();
  if (existing?.status === "active") {
    // مشترك فعلًا: بنحدّث الأنواع بس
    await admin.from("subscribers").update({ topics }).eq("email", email);
    return json({ status: "active" });
  }

  const site = await limit(admin, "sub_global", "all", MAX_NEW_SUBS_PER_DAY, DAY);
  if (!site.ok) return tooMany(site.retryAfter);

  // بنحافظ على الـtoken القديم عشان لينك «إلغاء الاشتراك» في أي إيميل قديم يفضل شغّال
  const token = existing?.token ?? crypto.randomUUID();
  const { error } = await admin
    .from("subscribers")
    .upsert({ email, topics, status: "active", token, confirmed_at: new Date().toISOString() }, { onConflict: "email" });
  if (error) {
    console.error(error);
    return json({ error: "db" }, 500);
  }
  return json({ status: "active" });
});
