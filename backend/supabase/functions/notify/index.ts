// بيتنادى من Database Webhook لما يتضاف صف جديد في جدول notices (عدد / نشاط / تحديث جديد).
// بيبعت: (١) إيميل لكل مشترك مفعّل مختار النوع ده، (٢) إشعار جهاز (FCM) لكل جهاز مسجّل مختار النوع ده.
// الحماية: header اسمه x-webhook-secret لازم يساوي WEBHOOK_SECRET (بتحطه في إعدادات الـwebhook).
// منع التكرار: بنحجز الإشعار بـnotified_at قبل الإرسال، فلو الـwebhook اتبعت مرتين مش هيتبعت إيميل مرتين.
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";
import { esc, json } from "../_shared/http.ts";
import { layout, sendMails } from "../_shared/mail.ts";
import { pushConfigured, sendPush } from "../_shared/fcm.ts";

const SUPABASE_URL = Deno.env.get("SUPABASE_URL")!;
const admin = createClient(SUPABASE_URL, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!);
const WEBHOOK_SECRET = Deno.env.get("WEBHOOK_SECRET") ?? "";
const SITE_URL = (Deno.env.get("SITE_URL") ?? "").replace(/\/+$/, "");

const LABEL: Record<string, string> = { issue: "عدد جديد", activity: "نشاط جديد", update: "تحديث" };

type Notice = { id: string; kind: string; title: string; body: string | null; route: string | null; issue: number | null };

Deno.serve(async (req) => {
  if (!WEBHOOK_SECRET || req.headers.get("x-webhook-secret") !== WEBHOOK_SECRET) {
    return json({ error: "unauthorized" }, 401);
  }
  let payload: { type?: string; table?: string; record?: Record<string, unknown> };
  try {
    payload = await req.json();
  } catch {
    return json({ error: "bad_json" }, 400);
  }
  if (payload.type !== "INSERT" || payload.table !== "notices" || !payload.record) return json({ skipped: true });

  const n = payload.record as unknown as Notice;
  if (!(n.kind in LABEL)) return json({ skipped: "kind" });

  // حجز الإشعار: لو اتحجز قبل كده نوقف
  const { data: claimed } = await admin
    .from("notices")
    .update({ notified_at: new Date().toISOString() })
    .eq("id", n.id)
    .is("notified_at", null)
    .select("id");
  if (!claimed || claimed.length === 0) return json({ skipped: "already_notified" });

  const route = n.route && n.route.startsWith("/") ? n.route : "/";
  const link = `${SITE_URL}/#${route}`;
  const result: Record<string, unknown> = {};

  // ---------- إيميل ----------
  try {
    const { data: subs, error } = await admin
      .from("subscribers")
      .select("email, token")
      .eq("status", "active")
      .contains("topics", [n.kind]);
    if (error) throw error;
    if (subs && subs.length > 0) {
      const mails = subs.map((s) => {
        const unsub = `${SUPABASE_URL}/functions/v1/unsubscribe?token=${s.token}`;
        return {
          to: s.email,
          subject: `${LABEL[n.kind]}: ${n.title}`,
          html: layout({
            title: esc(n.title),
            body: `<p>${esc(n.body ?? "")}</p>`,
            button: { label: "افتح في منظور", url: esc(link) },
            footer: `وصلتك الرسالة دي لأنك مشترك في إيميلات منظور. <a href="${esc(unsub)}">إلغاء الاشتراك</a>`,
          }),
          headers: { "List-Unsubscribe": `<${unsub}>` },
        };
      });
      result.email = await sendMails(mails);
    } else {
      result.email = { sent: 0, failed: 0 };
    }
  } catch (e) {
    console.error("email step failed", e);
    result.email = { error: String(e) };
  }

  // ---------- إشعارات الجهاز (وهو مقفول) ----------
  try {
    if (!pushConfigured()) {
      result.push = { skipped: "FCM_SERVICE_ACCOUNT مش متظبط" };
    } else {
      const { data: devices, error } = await admin.from("push_tokens").select("token").contains("topics", [n.kind]);
      if (error) throw error;
      const tokens = (devices ?? []).map((d) => d.token as string);
      if (tokens.length === 0) {
        result.push = { sent: 0, failed: 0 };
      } else {
        const r = await sendPush(tokens, {
          title: `${LABEL[n.kind]}: ${n.title}`,
          body: n.body ?? "",
          data: { notice_id: n.id, kind: n.kind, route, issue: n.issue == null ? "" : String(n.issue) },
          link,
        });
        if (r.dead.length > 0) await admin.from("push_tokens").delete().in("token", r.dead);
        result.push = { sent: r.sent, failed: r.failed, removed: r.dead.length };
      }
    }
  } catch (e) {
    console.error("push step failed", e);
    result.push = { error: String(e) };
  }

  return json(result);
});
