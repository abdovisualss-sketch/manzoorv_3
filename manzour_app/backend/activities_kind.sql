-- ============================================================================
-- نوع النشاط + رابط النشاط التفاعلي
-- الصق الملف ده في: Supabase Dashboard → SQL Editor → New query → Run
-- آمن لو اتشغّل أكتر من مرة، والأنشطة القديمة بتبقى «ورقة وقلم» تلقائي.
-- ============================================================================

alter table public.activities
  add column if not exists kind text not null default 'paper'
  check (kind in ('paper', 'interactive', 'group'));

-- الرابط اختياري، ولو موجود لازم يبدأ بـ http:// أو https://
alter table public.activities
  add column if not exists url text
  check (url is null or url ~* '^https?://');
