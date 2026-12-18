-- ============================================================================
-- «منظور»: رفع الأعداد + حذف الأنشطة (للمشرف بس) + نوع النشاط ورابطه
-- الصق الملف ده كله في: Supabase Dashboard → SQL Editor → New query → Run
-- تقدر تشغّله أكتر من مرة من غير مشاكل. ولازم schema.sql و admin_setup.sql يكونوا اتشغلوا قبله.
--
-- الأمان: كل الصلاحيات هنا بتتحقق من app_metadata.role = 'admin' جوه قاعدة البيانات نفسها
-- (نفس شرط schema.sql). يعني حتى لو حد فتح التطبيق وغيّر الكود، السيرفر هيرفض.
-- ============================================================================

-- ---------- ١) نوع النشاط ورابطه (بدل activities_kind.sql لو لسه ما شغّلتوش) ----------
alter table public.activities add column if not exists kind text not null default 'paper' check (kind in ('paper', 'interactive', 'group'));
alter table public.activities add column if not exists url  text check (url is null or url ~* '^https?://');

-- ---------- ٢) حذف النشاط: السياسة موجودة أصلًا في schema.sql ("activities: المشرف يدير" for all) ----------
-- ومعاها: لما نشاط يتحذف، إشعار «نشاط جديد: ...» بتاعه بيتحذف كمان
create or replace function public.notice_cleanup_on_activity_delete() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  delete from public.notices
   where kind = 'activity' and issue = old.issue and title = 'نشاط جديد: ' || old.title;
  return old;
end $$;

drop trigger if exists activities_notice_cleanup on public.activities;
create trigger activities_notice_cleanup after delete on public.activities
  for each row execute function public.notice_cleanup_on_activity_delete();

-- ---------- ٣) جدول الأعداد اللي بتتنشر من التطبيق ----------
create table if not exists public.issues (
  n          int primary key check (n between 1 and 99),
  title      text not null,
  date_text  text not null,
  cover_url  text check (cover_url is null or cover_url ~* '^https://'),
  pdf_url    text not null check (pdf_url ~* '^https://'),
  created_at timestamptz not null default now()
);
alter table public.issues enable row level security;

drop policy if exists "issues: الكل يقرأ" on public.issues;
create policy "issues: الكل يقرأ" on public.issues for select using (true);

drop policy if exists "issues: المشرف يدير" on public.issues;
create policy "issues: المشرف يدير" on public.issues for all to authenticated
  using      ((auth.jwt() -> 'app_metadata' ->> 'role') = 'admin')
  with check ((auth.jwt() -> 'app_metadata' ->> 'role') = 'admin');

-- عدد جديد = إشعار جديد تلقائيًا (والـwebhook بيبعت الإيميل وإشعار الجهاز للمشتركين)
-- الـtrigger بيشتغل على الإدخال بس: استبدال ملفات عدد منشور قبل كده مبيبعتش إشعار تاني.
create or replace function public.notice_on_issue() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  insert into public.notices (kind, title, body, route, issue)
  values (
    'issue',
    'العدد ' || new.n::text || ' نزل: ' || new.title,
    'اقرأه أو نزّله PDF من أرشيف الأعداد.',
    '/issues',
    new.n
  );
  return new;
end $$;

drop trigger if exists issues_notice on public.issues;
create trigger issues_notice after insert on public.issues
  for each row execute function public.notice_on_issue();

-- ---------- ٤) مخزن ملفات الأعداد (PDF + أغلفة) ----------
-- القراءة للكل (الروابط عامة)، والرفع والاستبدال والحذف للمشرف بس.
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('issues', 'issues', true, 52428800, array['application/pdf', 'image/jpeg', 'image/png', 'image/webp'])
on conflict (id) do update
  set public = true,
      file_size_limit = excluded.file_size_limit,
      allowed_mime_types = excluded.allowed_mime_types;

drop policy if exists "issues files: الكل يقرأ" on storage.objects;
create policy "issues files: الكل يقرأ" on storage.objects for select
  using (bucket_id = 'issues');

drop policy if exists "issues files: المشرف يرفع" on storage.objects;
create policy "issues files: المشرف يرفع" on storage.objects for insert to authenticated
  with check (bucket_id = 'issues' and (auth.jwt() -> 'app_metadata' ->> 'role') = 'admin');

drop policy if exists "issues files: المشرف يستبدل" on storage.objects;
create policy "issues files: المشرف يستبدل" on storage.objects for update to authenticated
  using      (bucket_id = 'issues' and (auth.jwt() -> 'app_metadata' ->> 'role') = 'admin')
  with check (bucket_id = 'issues' and (auth.jwt() -> 'app_metadata' ->> 'role') = 'admin');

drop policy if exists "issues files: المشرف يحذف" on storage.objects;
create policy "issues files: المشرف يحذف" on storage.objects for delete to authenticated
  using (bucket_id = 'issues' and (auth.jwt() -> 'app_metadata' ->> 'role') = 'admin');

-- ---------- ٥) اختبار سريع (اختياري): لازم يرجّع صف للـbucket وصفوف للسياسات ----------
-- select id, public, file_size_limit from storage.buckets where id = 'issues';
-- select policyname from pg_policies where tablename in ('issues', 'objects') and policyname like 'issues%';
