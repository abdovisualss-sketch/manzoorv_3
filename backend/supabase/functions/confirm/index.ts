// GET /functions/v1/confirm?token=...   (لينك التأكيد اللي في الإيميل)
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";
import { redirectToSite } from "../_shared/http.ts";

const admin = createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!);
const UUID_RE = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

Deno.serve(async (req) => {
  const token = new URL(req.url).searchParams.get("token") ?? "";
  if (!UUID_RE.test(token)) return redirectToSite("invalid");
  const { data } = await admin
    .from("subscribers")
    .update({ status: "active", confirmed_at: new Date().toISOString() })
    .eq("token", token)
    .in("status", ["pending", "active"])
    .select("id");
  return redirectToSite(data && data.length > 0 ? "confirmed" : "invalid");
});
