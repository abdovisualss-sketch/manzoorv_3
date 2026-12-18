export const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
};

export function json(body: unknown, status = 200, extra: Record<string, string> = {}): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...corsHeaders, "Content-Type": "application/json", ...extra },
  });
}

// 429: طلبات كتير. التطبيق بيعرض رسالة «استنى شوية» لما يشوف الكود ده.
export function tooMany(retryAfter: number): Response {
  return json({ error: "rate_limited", retry_after: retryAfter }, 429, { "Retry-After": String(retryAfter) });
}

// Supabase بيمنع عرض HTML من الـEdge Functions (بيتحوّل لنص عادي)،
// فلينكات الإيميل بتعمل redirect لصفحة جوه التطبيق: SITE_URL/#/subscribed?s=...
export function redirectToSite(status: "confirmed" | "unsubscribed" | "invalid"): Response {
  const site = (Deno.env.get("SITE_URL") ?? "").replace(/\/+$/, "");
  return new Response(null, { status: 302, headers: { Location: `${site}/#/subscribed?s=${status}` } });
}

export function esc(s: string): string {
  return s.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;").replace(/"/g, "&quot;");
}
