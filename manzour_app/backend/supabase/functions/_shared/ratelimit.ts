// حدود الطلبات: بتعتمد على دالة rate_check في قاعدة البيانات (backend/schema.sql).
// الـIP والإيميل بيتخزّنوا كـhash مش كقيمة حقيقية.
import type { SupabaseClient } from "https://esm.sh/@supabase/supabase-js@2";

export function clientIp(req: Request): string {
  const cf = req.headers.get("cf-connecting-ip");
  if (cf) return cf.trim();
  const xff = req.headers.get("x-forwarded-for");
  if (xff) return xff.split(",")[0].trim();
  return "unknown";
}

export async function sha256(s: string): Promise<string> {
  const buf = await crypto.subtle.digest("SHA-256", new TextEncoder().encode(s));
  return Array.from(new Uint8Array(buf)).map((b) => b.toString(16).padStart(2, "0")).join("");
}

export type Limit = { ok: true } | { ok: false; retryAfter: number };

/** بيسجّل الطلب ويرجّع ok=false لو عدّى الحد: max طلبات في windowSec ثانية لنفس الـkey. */
export async function limit(
  admin: SupabaseClient,
  bucket: string,
  rawKey: string,
  max: number,
  windowSec: number,
): Promise<Limit> {
  const key = (await sha256(rawKey)).slice(0, 32);
  const { data, error } = await admin.rpc("rate_check", {
    p_bucket: bucket,
    p_key: key,
    p_limit: max,
    p_window_seconds: windowSec,
  });
  if (error || !Array.isArray(data) || data.length === 0) {
    // لو الجدول/الدالة مش موجودين (نسيت تشغّل schema.sql) بنرفض بدل ما نسيب الباب مفتوح
    console.error("rate_check failed:", error);
    return { ok: false, retryAfter: 30 };
  }
  const row = data[0] as { allowed: boolean; retry_after: number };
  return row.allowed ? { ok: true } : { ok: false, retryAfter: row.retry_after };
}

export function envInt(name: string, fallback: number): number {
  const n = parseInt(Deno.env.get(name) ?? "", 10);
  return Number.isFinite(n) && n > 0 ? n : fallback;
}
