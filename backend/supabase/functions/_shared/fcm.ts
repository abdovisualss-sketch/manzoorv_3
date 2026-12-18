// إرسال إشعارات الجهاز عن طريق Firebase Cloud Messaging (HTTP v1).
// محتاج سر اسمه FCM_SERVICE_ACCOUNT = محتوى ملف الـservice account (JSON) من Firebase.
// لو مش متظبط، sendPush بترجّع skipped من غير ما تكسر باقي الإرسال.
type ServiceAccount = { project_id: string; client_email: string; private_key: string };

const RAW = Deno.env.get("FCM_SERVICE_ACCOUNT") ?? "";
let account: ServiceAccount | null = null;
try {
  account = RAW ? (JSON.parse(RAW) as ServiceAccount) : null;
} catch {
  console.error("FCM_SERVICE_ACCOUNT مش JSON سليم");
}

export const pushConfigured = () => account !== null;

const b64url = (data: ArrayBuffer | string): string => {
  const bytes = typeof data === "string" ? new TextEncoder().encode(data) : new Uint8Array(data);
  let bin = "";
  for (const b of bytes) bin += String.fromCharCode(b);
  return btoa(bin).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
};

let cached: { token: string; exp: number } | null = null;

async function accessToken(sa: ServiceAccount): Promise<string> {
  const now = Math.floor(Date.now() / 1000);
  if (cached && cached.exp - 60 > now) return cached.token;
  const unsigned = `${b64url(JSON.stringify({ alg: "RS256", typ: "JWT" }))}.${
    b64url(JSON.stringify({
      iss: sa.client_email,
      scope: "https://www.googleapis.com/auth/firebase.messaging",
      aud: "https://oauth2.googleapis.com/token",
      iat: now,
      exp: now + 3600,
    }))
  }`;
  const pem = sa.private_key.replace(/-----BEGIN PRIVATE KEY-----|-----END PRIVATE KEY-----|\s/g, "");
  const der = Uint8Array.from(atob(pem), (c) => c.charCodeAt(0));
  const key = await crypto.subtle.importKey("pkcs8", der, { name: "RSASSA-PKCS1-v1_5", hash: "SHA-256" }, false, ["sign"]);
  const sig = await crypto.subtle.sign("RSASSA-PKCS1-v1_5", key, new TextEncoder().encode(unsigned));
  const res = await fetch("https://oauth2.googleapis.com/token", {
    method: "POST",
    headers: { "Content-Type": "application/x-www-form-urlencoded" },
    body: new URLSearchParams({
      grant_type: "urn:ietf:params:oauth:grant-type:jwt-bearer",
      assertion: `${unsigned}.${b64url(sig)}`,
    }),
  });
  const j = await res.json();
  if (!res.ok || !j.access_token) throw new Error(`FCM auth failed: ${JSON.stringify(j)}`);
  cached = { token: j.access_token as string, exp: now + (Number(j.expires_in) || 3600) };
  return cached.token;
}

export type PushMsg = {
  title: string;
  body: string;
  data: Record<string, string>; // كل القيم لازم تكون نصوص
  link: string; // https فقط (للويب)
};

export type PushResult = { sent: number; failed: number; dead: string[]; skipped?: boolean };

export async function sendPush(tokens: string[], msg: PushMsg): Promise<PushResult> {
  if (!account) return { sent: 0, failed: 0, dead: [], skipped: true };
  const sa = account;
  const bearer = await accessToken(sa);
  const url = `https://fcm.googleapis.com/v1/projects/${sa.project_id}/messages:send`;
  let sent = 0;
  let failed = 0;
  const dead: string[] = [];
  let next = 0;

  const worker = async () => {
    while (next < tokens.length) {
      const token = tokens[next++];
      const res = await fetch(url, {
        method: "POST",
        headers: { Authorization: `Bearer ${bearer}`, "Content-Type": "application/json" },
        body: JSON.stringify({
          message: {
            token,
            notification: { title: msg.title, body: msg.body },
            data: msg.data,
            android: { priority: "high" },
            apns: { payload: { aps: { sound: "default" } } },
            ...(msg.link.startsWith("https://") ? { webpush: { fcm_options: { link: msg.link } } } : {}),
          },
        }),
      });
      if (res.ok) {
        sent++;
        continue;
      }
      failed++;
      const text = await res.text();
      // 404 / UNREGISTERED = الجهاز مبقاش موجود (اتمسح التطبيق أو الإذن): نمسح التوكن
      if (res.status === 404 || text.includes("UNREGISTERED")) dead.push(token);
      else console.error("FCM error", res.status, text.slice(0, 300));
    }
  };
  await Promise.all(Array.from({ length: Math.min(10, tokens.length) }, worker));
  return { sent, failed, dead };
}
