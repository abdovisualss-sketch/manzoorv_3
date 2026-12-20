-- =====================================================================
-- أحدث نسخة من تطبيق أندرويد وتطبيق الكمبيوتر (ويندوز): الرئيس بس يحدّثهم من صفحة «حمّل التطبيق».
--
-- شغّله مرة واحدة في Supabase ← SQL Editor، *بعد* admin_users.sql (محتاج دالة is_owner()).
-- ينفع تشغّله تاني من غير مشاكل.
--
--   • جدول app_releases: صف لكل نظام (android / windows) فيه رقم الإصدار ورابط التنزيل.
--     القراءة للكل (أي زائر بيشوف رابط التنزيل)، والكتابة للرئيس بس.
--   • bucket اسمه releases: لو الرئيس رفع الـAPK / المثبّت مباشرة من التطبيق بيتخزّن هنا.
--     التنزيل للكل، والرفع والتعديل والحذف للرئيس بس.
--     ملحوظة: الخطة المجانية في Supabase بتقبل ملفات لحد ٥٠ ميجا. لو الملف أكبر، ارفعه في أي مكان
--     (مثلًا GitHub Releases) والصق الرابط المباشر بدل الرفع.
-- =====================================================================

create table if not exists public.app_releases (
  platform   text primary key check (platform in ('android', 'windows')),
  version    text not null default '',
  url        text not null default '',
  file_name  text,                         -- اسم الملف لو اترفع على Storage (فاضي لو رابط خارجي)
  updated_at timestamptz not null default now()
);

alter table public.app_releases enable row level security;

drop policy if exists "releases: read for all" on public.app_releases;
create policy "releases: read for all"
  on public.app_releases for select
  using (true);

drop policy if exists "releases: owner writes" on public.app_releases;
create policy "releases: owner writes"
  on public.app_releases for all
  to authenticated
  using (public.is_owner())
  with check (public.is_owner());

-- bucket الملفات (عام للتنزيل)
insert into storage.buckets (id, name, public)
values ('releases', 'releases', true)
on conflict (id) do update set public = true;

drop policy if exists "releases bucket: owner uploads" on storage.objects;
create policy "releases bucket: owner uploads"
  on storage.objects for insert
  to authenticated
  with check (bucket_id = 'releases' and public.is_owner());

drop policy if exists "releases bucket: owner updates" on storage.objects;
create policy "releases bucket: owner updates"
  on storage.objects for update
  to authenticated
  using (bucket_id = 'releases' and public.is_owner())
  with check (bucket_id = 'releases' and public.is_owner());

drop policy if exists "releases bucket: owner deletes" on storage.objects;
create policy "releases bucket: owner deletes"
  on storage.objects for delete
  to authenticated
  using (bucket_id = 'releases' and public.is_owner());
