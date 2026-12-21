-- =====================================================================
-- قاموس منظور: إضافة مصطلحات (بصورها) من التطبيق نفسه، للمشرف والرئيس بس.
--
-- شغّله مرة واحدة في Supabase ← SQL Editor (ينفع تشغّله تاني من غير مشاكل).
--
--   • جدول glossary_terms: المصطلحات اللي بتتضاف من الأدمن (اللي جوه الكود في glossary.dart بتفضل زي ما هي).
--     القراءة للكل (أي زائر بيشوف القاموس)، والإضافة والتعديل والحذف للمشرف والرئيس بس.
--   • bucket اسمه glossary: صور المصطلحات. التحميل للكل، والرفع والتعديل والحذف للمشرف والرئيس بس.
--
-- مين يقدر يكتب؟
--   • الرئيس  = حساب عنده في app_metadata:  "owner": true   (admin_users.sql)
--   • المشرف  = حساب عنده في app_metadata:  "role": "admin"
--   أي حد تاني (حتى لو مسجّل دخول) بياخد رفض من قاعدة البيانات نفسها، مش من التطبيق بس.
-- =====================================================================

-- هل اللي بينفّذ دلوقتي مشرف أو الرئيس؟ (بنقرا من جدول المستخدمين مباشرة مش من الـJWT،
-- عشان لو شلت صلاحية حد أو ادّيتها له يتطبّق فورًا)
create or replace function public.is_glossary_editor()
returns boolean
language sql
stable
security definer
set search_path = public, auth
as $$
  select exists (
    select 1 from auth.users u
    where u.id = auth.uid()
      and (u.raw_app_meta_data ->> 'owner' = 'true' or u.raw_app_meta_data ->> 'role' = 'admin')
  );
$$;

create table if not exists public.glossary_terms (
  id         uuid primary key default gen_random_uuid(),
  term       text not null check (length(btrim(term)) > 0),     -- اسم المصطلح (العنوان)
  english    text,                                              -- المقابل الإنجليزي
  group_key  text not null default 'access'
             check (group_key in ('access', 'education', 'tech', 'conditions')),
  short      text not null default '',                          -- ملخص في سطر
  body       text not null check (length(btrim(body)) > 0),     -- الشرح
  example    text,
  aliases    text[] not null default '{}',                      -- صيغ تانية بتتلقط في النصوص
  image_url  text,                                              -- رابط الصورة في bucket glossary
  image_alt  text,                                              -- وصف الصورة لقارئ الشاشة
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

alter table public.glossary_terms enable row level security;

drop policy if exists "glossary: read for all" on public.glossary_terms;
create policy "glossary: read for all"
  on public.glossary_terms for select
  using (true);

drop policy if exists "glossary: editors write" on public.glossary_terms;
create policy "glossary: editors write"
  on public.glossary_terms for all
  to authenticated
  using (public.is_glossary_editor())
  with check (public.is_glossary_editor());

-- bucket الصور (عام للعرض)
insert into storage.buckets (id, name, public)
values ('glossary', 'glossary', true)
on conflict (id) do update set public = true;

drop policy if exists "glossary bucket: editors upload" on storage.objects;
create policy "glossary bucket: editors upload"
  on storage.objects for insert
  to authenticated
  with check (bucket_id = 'glossary' and public.is_glossary_editor());

drop policy if exists "glossary bucket: editors update" on storage.objects;
create policy "glossary bucket: editors update"
  on storage.objects for update
  to authenticated
  using (bucket_id = 'glossary' and public.is_glossary_editor())
  with check (bucket_id = 'glossary' and public.is_glossary_editor());

drop policy if exists "glossary bucket: editors delete" on storage.objects;
create policy "glossary bucket: editors delete"
  on storage.objects for delete
  to authenticated
  using (bucket_id = 'glossary' and public.is_glossary_editor());
