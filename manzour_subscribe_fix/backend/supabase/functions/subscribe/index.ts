// POST /functions/v1/subscribe
//   { email, topics: ["issue","activity","update"] }          → اشتراك (double opt-in: بيبعت إيميل تأكيد)
//   { action: "unsubscribe", email }                           → إلغاء، وبيتقبل بس لو المستخدم مسجّل دخول بنفس الإيميل
// بيكتب في جدول subscribers بالـservice role، والتطبيق نفسه مش بيكتب فيه مباشرة.
//
// حدود الطلبات (تقدر تغيّر الرقم العام من سر MAX_CONFIRM_PER_DAY):
//   - لكل IP:            ٥ طلبات اشتراك كل ١٠ دقايق  (و١٠ طلبات إلغاء كل ١٠ دقايق)
//   - لكل إيميل:         إيميل تأكيد واحد كل دقيقة، وبحد أقصى ٣ كل ٢٤ ساعة
//   - على الموقع كله:     ٢٠٠ إيميل تأكيد كل ٢٤ ساعة (يحمي حصة الإرسال عند المزوّد)
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";
import { corsHeaders, esc, json, tooMany } from "../_shared/http.ts";
import { layout, sendMails } from "../_shared/mail.ts";
import { clientIp, envInt, limit } from "../_shared/ratelimit.ts";

const SUPABASE_URL = Deno.env.get("SUPABASE_URL")!;
const admin = createClient(SUPABASE_URL, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!);
const TOPICS = ["issue", "activity", "update"];
const EMAIL_RE = /^[^\s@]+@[^\s@]+\.[^\s@]{2,}$/;
const MAX_CONFIRM_PER_DAY = envInt("MAX_CONFIRM_PER_DAY", 200);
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
    // مشترك فعلًا: بنحدّث الأنواع بس (من غير إيميل تأكيد جديد)
    await admin.from("subscribers").update({ topics }).eq("email", email);
    return json({ status: "active" });
  }

  // من هنا هنبعت إيميل تأكيد: نطبّق حدود الإيميل والحد العام
  const cooldown = await limit(admin, "confirm_cooldown", email, 1, 60);
  if (!cooldown.ok) return tooMany(cooldown.retryAfter);
  const perEmail = await limit(admin, "confirm_email", email, 3, DAY);
  if (!perEmail.ok) return tooMany(perEmail.retryAfter);
  const site = await limit(admin, "confirm_global", "all", MAX_CONFIRM_PER_DAY, DAY);
  if (!site.ok) return tooMany(site.retryAfter);

  // لو لسه مستني تأكيد بنستخدم نفس الـtoken، عشان لينك أي إيميل قديم يفضل شغّال
  const token = existing?.status === "pending" && existing.token ? existing.token : crypto.randomUUID();
  const { error } = await admin
    .from("subscribers")
    .upsert({ email, topics, status: "pending", token }, { onConflict: "email" });
  if (error) {
    console.error(error);
    return json({ error: "db" }, 500);
  }

  const link = `${SUPABASE_URL}/functions/v1/confirm?token=${token}`;
  try {
    const result = await sendMails([{
      to: email,
      subject: "أكّد اشتراكك في مجلة منظور",
      html: layout({
        title: "أكّد اشتراكك",
        body: `<p>دوس على الزرار تحت عشان نبدأ نبعتلك كل عدد أو نشاط جديد في «منظور».</p><p style="font-size:13px">لو ماطلبتش الاشتراك ده، تجاهل الرسالة وماحدش هيبعتلك حاجة.</p>`,
        button: { label: "أكّد اشتراكي", url: esc(link) },
      }),
    }]);
    // sendMails مش بترمي خطأ لو المزوّد رفض الرسالة، فلازم نفحص النتيجة بنفسنا
    if (result.sent === 0) throw new Error("mail_rejected");
  } catch (e) {
    console.error(e);
    // اشتراك جديد وإيميله ما اتبعتش: نمسحه عشان ما يفضلش «مستني تأكيد»
    if (!existing) await admin.from("subscribers").delete().eq("email", email).eq("status", "pending");
    return json({ error: "mail" }, 502);
  }
  return json({ status: "pending" });
});
