// إرسال الإيميل عن طريق Resend. لو عايز مزوّد تاني (Brevo, SendGrid, SES...) غيّر الدالة دي بس.
// مهم: لازم تضيف الدومين abdovisuals.com في Resend وتحط سجلات الـDNS اللي بيطلبها (SPF/DKIM)
// وتستنى لحد ما يبقى Verified، وإلا مش هيبعت لحد غير صاحب الحساب.
const RESEND_API_KEY = Deno.env.get("RESEND_API_KEY") ?? "";
export const MAIL_FROM = Deno.env.get("MAIL_FROM") ?? "منظور <contact@abdovisuals.com>";
const REPLY_TO = Deno.env.get("MAIL_REPLY_TO") ?? "contact@abdovisuals.com";

export type Mail = {
  to: string;
  subject: string;
  html: string;
  text?: string;
  headers?: Record<string, string>;
};

const sleep = (ms: number) => new Promise((r) => setTimeout(r, ms));

export async function sendMails(mails: Mail[]): Promise<{ sent: number; failed: number }> {
  if (!RESEND_API_KEY) throw new Error("RESEND_API_KEY مش متظبط");
  let sent = 0;
  let failed = 0;
  for (let i = 0; i < mails.length; i += 100) {
    if (i > 0) await sleep(700); // نهدّي بين الدفعات عشان ما نخبطش في حد الطلبات عند المزوّد
    const chunk = mails.slice(i, i + 100).map((m) => ({ from: MAIL_FROM, reply_to: REPLY_TO, ...m }));
    const res = await fetch("https://api.resend.com/emails/batch", {
      method: "POST",
      headers: { Authorization: `Bearer ${RESEND_API_KEY}`, "Content-Type": "application/json" },
      body: JSON.stringify(chunk),
    });
    if (res.ok) sent += chunk.length;
    else {
      failed += chunk.length;
      console.error("Resend error", res.status, await res.text());
    }
  }
  return { sent, failed };
}

// قالب إيميل عربي بسيط (RTL) بألوان المجلة
export function layout(opts: { title: string; body: string; button?: { label: string; url: string }; footer?: string }): string {
  const btn = opts.button
    ? `<p style="margin:24px 0"><a href="${opts.button.url}" style="background:#FFC93C;color:#0E3B2C;text-decoration:none;font-weight:700;padding:12px 26px;border-radius:99px;display:inline-block">${opts.button.label}</a></p>`
    : "";
  return `<!doctype html><html lang="ar" dir="rtl"><body style="margin:0;background:#F6EFE0;font-family:Tahoma,Arial,sans-serif;color:#12281F">
<div style="max-width:560px;margin:0 auto;padding:24px">
<div style="background:#0E3B2C;color:#F6EFE0;padding:18px 24px;border-radius:18px 18px 0 0;font-size:22px;font-weight:700">منظور</div>
<div style="background:#FFFAF0;padding:24px;border-radius:0 0 18px 18px;border:3px solid #0E3B2C;border-top:0;line-height:1.9">
<h2 style="margin:0 0 8px;color:#0E3B2C">${opts.title}</h2>
<div>${opts.body}</div>${btn}
${opts.footer ? `<p style="font-size:13px;color:#3D5247;margin-top:24px">${opts.footer}</p>` : ""}
<p style="font-size:13px;color:#3D5247;margin-top:8px">للتواصل: contact@abdovisuals.com</p>
</div></div></body></html>`;
}
