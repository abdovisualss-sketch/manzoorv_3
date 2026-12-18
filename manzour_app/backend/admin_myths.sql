-- ============================================================================
-- «منظور»: معتقدات «خدعولك فقالوا» من الأدمن (إضافة + تعديل + حذف + صورة)
-- الصق الملف ده كله في: Supabase Dashboard → SQL Editor → New query → Run
-- تقدر تشغّله أكتر من مرة من غير مشاكل. ولازم schema.sql و admin_setup.sql يكونوا اتشغلوا قبله.
--
-- الأمان: كل الصلاحيات هنا بتتحقق من app_metadata.role = 'admin' جوه قاعدة البيانات نفسها
-- (نفس شرط admin_features.sql)، يعني حتى لو حد غيّر كود التطبيق السيرفر هيرفض.
-- ============================================================================

-- ---------- ١) جدول المعتقدات ----------
-- slot: مفتاح المعتقد اللي جوه الكود (kMythsByIssue في content.dart) لما الأدمن يعدّله أو يحذفه،
--       بصيغة «رقم العدد:ترتيبه» زي 1:0. التعديل بيتخزّن هنا وبيحل محل نسخة الكود،
--       والحذف بيعلّم hidden = true فالمعتقد بيتخبّى من غير ما الكود يتغيّر.
--       المعتقد اللي الأدمن بيضيفه من الصفر مالوش slot.
create table if not exists public.myths (
  id         uuid primary key default gen_random_uuid(),
  issue      int  not null check (issue between 1 and 99),
  claim      text not null,
  truth      text not null,
  image_url  text check (image_url is null or image_url ~* '^https://'),
  slot       text unique,
  hidden     boolean not null default false,
  created_at timestamptz not null default now()
);
alter table public.myths enable row level security;

drop policy if exists "myths: الكل يقرأ" on public.myths;
create policy "myths: الكل يقرأ" on public.myths for select using (true);

drop policy if exists "myths: المشرف يدير" on public.myths;
create policy "myths: المشرف يدير" on public.myths for all to authenticated
  using      ((auth.jwt() -> 'app_metadata' ->> 'role') = 'admin')
  with check ((auth.jwt() -> 'app_metadata' ->> 'role') = 'admin');

-- ---------- ٢) مخزن صور المعتقدات (bucket اسمه myths) ----------
-- القراءة للكل (الروابط عامة)، والرفع والاستبدال والحذف للمشرف بس. الحد ١٠ ميجا للصورة.
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('myths', 'myths', true, 10485760, array['image/jpeg', 'image/png', 'image/webp'])
on conflict (id) do update
  set public = true,
      file_size_limit = excluded.file_size_limit,
      allowed_mime_types = excluded.allowed_mime_types;

drop policy if exists "myths files: الكل يقرأ" on storage.objects;
create policy "myths files: الكل يقرأ" on storage.objects for select
  using (bucket_id = 'myths');

drop policy if exists "myths files: المشرف يرفع" on storage.objects;
create policy "myths files: المشرف يرفع" on storage.objects for insert to authenticated
  with check (bucket_id = 'myths' and (auth.jwt() -> 'app_metadata' ->> 'role') = 'admin');

drop policy if exists "myths files: المشرف يستبدل" on storage.objects;
create policy "myths files: المشرف يستبدل" on storage.objects for update to authenticated
  using      (bucket_id = 'myths' and (auth.jwt() -> 'app_metadata' ->> 'role') = 'admin')
  with check (bucket_id = 'myths' and (auth.jwt() -> 'app_metadata' ->> 'role') = 'admin');

drop policy if exists "myths files: المشرف يحذف" on storage.objects;
create policy "myths files: المشرف يحذف" on storage.objects for delete to authenticated
  using (bucket_id = 'myths' and (auth.jwt() -> 'app_metadata' ->> 'role') = 'admin');

-- ---------- ٣) اختبار سريع (اختياري) ----------
-- select id, public, file_size_limit from storage.buckets where id = 'myths';
-- select policyname from pg_policies where tablename in ('myths', 'objects') and policyname like 'myths%';
--
-- لو عايز ترجّع معتقد جوه الكود اتحذف (اتخبّى) أو اتعدّل لنسخته الأصلية:
--   delete from public.myths where slot = '1:0';   -- ١ = رقم العدد، ٠ = ترتيب المعتقد (بيبدأ من صفر)
-- ============================================================================
