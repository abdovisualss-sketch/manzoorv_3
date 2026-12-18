-- شغّل الملف ده مرة واحدة في Supabase > SQL Editor

-- 1) جدول محتوى الموقع (غلاف الرئيسية بيتخزّن فيه بالمفتاح home_hero)
create table if not exists public.site_content (
  key        text primary key,
  data       jsonb not null default '{}'::jsonb,
  updated_at timestamptz not null default now()
);

alter table public.site_content enable row level security;

-- القراءة للكل
create policy "site_content read" on public.site_content
  for select using (true);

-- الكتابة للأدمن بس (role = admin في app_metadata بتاع المستخدم)
create policy "site_content admin write" on public.site_content
  for all to authenticated
  using      ((auth.jwt() -> 'app_metadata' ->> 'role') = 'admin')
  with check ((auth.jwt() -> 'app_metadata' ->> 'role') = 'admin');

-- 2) مكان رفع صورة الغلاف (bucket عام للقراءة)
insert into storage.buckets (id, name, public)
values ('site-assets', 'site-assets', true)
on conflict (id) do nothing;

create policy "site-assets admin upload" on storage.objects
  for insert to authenticated
  with check (
    bucket_id = 'site-assets'
    and (auth.jwt() -> 'app_metadata' ->> 'role') = 'admin'
  );

-- 3) خلّي حساب معيّن أدمن (بدّل الإيميل). بعدها لازم الحساب يعمل تسجيل خروج ودخول من جديد
update auth.users
set raw_app_meta_data = coalesce(raw_app_meta_data, '{}'::jsonb) || '{"role": "admin"}'::jsonb
where email = 'ضع-إيميل-الأدمن-هنا@example.com';
