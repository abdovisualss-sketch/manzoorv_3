-- ============================================================================
-- قاعدة بيانات «منظور» على Supabase (Postgres)
-- الصق الملف ده كله في: Supabase Dashboard → SQL Editor → New query → Run
-- بيعمل: notices (الإشعارات) + activities (الأنشطة) + subscribers (مشتركين الإيميل)
--        + push_tokens (أجهزة إشعارات الجهاز) + rate_events/rate_check (حدود الطلبات)
-- ومعاهم سياسات الأمان (RLS) والـtrigger اللي بيعمل إشعار لوحده لما ينزل نشاط.
-- ============================================================================

-- ---------- الإشعارات: عدد جديد / نشاط جديد / تحديث ----------
create table if not exists public.notices (
  id          uuid primary key default gen_random_uuid(),
  kind        text not null check (kind in ('issue', 'activity', 'update')),
  title       text not null,
  body        text not null default '',
  route       text,            -- الصفحة اللي الإشعار بيفتحها: /read أو /activities أو /issues ...
  issue       int,             -- رقم العدد (لو الإشعار بتاع عدد)
  created_at  timestamptz not null default now()
);

-- ---------- الأنشطة اللي بتتضاف بعد نزول النسخة ----------
create table if not exists public.activities (
  id          uuid primary key default gen_random_uuid(),
  issue       int  not null,
  title       text not null,
  time_text   text not null,
  materials   text not null,
  steps       text[] not null default '{}',
  created_at  timestamptz not null default now()
);

-- ---------- مشتركين الإيميل ----------
-- الكتابة فيه بتتم من Edge Functions بس (service role). التطبيق مش بيكتب فيه مباشرة.
create table if not exists public.subscribers (
  id            uuid primary key default gen_random_uuid(),
  email         text not null unique check (email = lower(email)),
  topics        text[] not null default array['issue', 'activity', 'update'],
  status        text not null default 'pending' check (status in ('pending', 'active', 'unsubscribed')),
  token         uuid not null default gen_random_uuid(),   -- بيتحط في لينك التأكيد وإلغاء الاشتراك
  created_at    timestamptz not null default now(),
  confirmed_at  timestamptz
);

-- ============================ الأمان (RLS) ============================
alter table public.notices     enable row level security;
alter table public.activities  enable row level security;
alter table public.subscribers enable row level security;

-- أي حد (حتى من غير حساب) يقدر يقرأ الإشعارات والأنشطة
drop policy if exists "notices: الكل يقرأ" on public.notices;
create policy "notices: الكل يقرأ" on public.notices for select using (true);

drop policy if exists "activities: الكل يقرأ" on public.activities;
create policy "activities: الكل يقرأ" on public.activities for select using (true);

-- النشر (insert/update/delete) للمشرفين بس: حساب فيه app_metadata.role = 'admin'
-- (بتحط الدور من Dashboard → Authentication → Users → اختار الحساب → Edit، أو من SQL تحت)
drop policy if exists "notices: المشرف يدير" on public.notices;
create policy "notices: المشرف يدير" on public.notices for all to authenticated
  using      ((auth.jwt() -> 'app_metadata' ->> 'role') = 'admin')
  with check ((auth.jwt() -> 'app_metadata' ->> 'role') = 'admin');

drop policy if exists "activities: المشرف يدير" on public.activities;
create policy "activities: المشرف يدير" on public.activities for all to authenticated
  using      ((auth.jwt() -> 'app_metadata' ->> 'role') = 'admin')
  with check ((auth.jwt() -> 'app_metadata' ->> 'role') = 'admin');

-- المشترك المسجّل يقدر يشوف اشتراكه هو بس (عشان الإعدادات تعرض حالته)
drop policy if exists "subscribers: اشتراكي أنا" on public.subscribers;
create policy "subscribers: اشتراكي أنا" on public.subscribers for select to authenticated
  using (email = lower(auth.jwt() ->> 'email'));
-- مفيش policy للـinsert/update/delete: فاللي يكتب هو الـEdge Functions بس.

-- ================= نشاط جديد = إشعار جديد تلقائيًا =================
create or replace function public.notice_on_activity() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  insert into public.notices (kind, title, body, route, issue)
  values (
    'activity',
    'نشاط جديد: ' || new.title,
    'نشاط جديد في العدد ' || new.issue::text || ' (' || new.time_text || ' · ' || new.materials || ')',
    '/activities',
    new.issue
  );
  return new;
end $$;

drop trigger if exists activities_notice on public.activities;
create trigger activities_notice after insert on public.activities
  for each row execute function public.notice_on_activity();

-- ============ إشعارات لحظية (Realtime) للتطبيق وهو مفتوح ============
-- لو طلع إن الجدول متضاف قبل كده بيدّيك error: تجاهله.
alter publication supabase_realtime add table public.notices;

-- ================= حدود الطلبات (Rate limiting) =================
-- الـEdge Functions بتسجّل كل طلب هنا (بـhash للـIP والإيميل، مش القيمة الحقيقية)
-- وبتسأل rate_check قبل ما تنفّذ. الحدود نفسها متعرّفة في الدوال (شوف DATABASE_SETUP.md).
create table if not exists public.rate_events (
  id          bigint generated always as identity primary key,
  bucket      text not null,
  key         text not null,
  created_at  timestamptz not null default now()
);
create index if not exists rate_events_lookup on public.rate_events (bucket, key, created_at desc);
alter table public.rate_events enable row level security;   -- من غير policies: service role بس

create or replace function public.rate_check(p_bucket text, p_key text, p_limit int, p_window_seconds int)
returns table (allowed boolean, retry_after int)
language plpgsql security definer set search_path = public as $$
declare
  n int;
  oldest timestamptz;
begin
  -- قفل خفيف عشان طلبين في نفس اللحظة ما يعدّوش الحد
  perform pg_advisory_xact_lock(hashtext(p_bucket || ':' || p_key));
  select count(*), min(created_at) into n, oldest
    from public.rate_events
   where bucket = p_bucket and key = p_key
     and created_at > now() - make_interval(secs => p_window_seconds);
  if n >= p_limit then
    return query select false, greatest(1, ceil(extract(epoch from (oldest + make_interval(secs => p_window_seconds) - now())))::int);
    return;
  end if;
  insert into public.rate_events (bucket, key) values (p_bucket, p_key);
  if random() < 0.02 then   -- تنضيف دوري للقديم
    delete from public.rate_events where created_at < now() - interval '2 days';
  end if;
  return query select true, 0;
end $$;
revoke all on function public.rate_check(text, text, int, int) from public, anon, authenticated;
grant execute on function public.rate_check(text, text, int, int) to service_role;

-- ================= منع إرسال نفس الإشعار مرتين =================
-- الـwebhook ممكن يتبعت أكتر من مرة؛ notify بتحجز الإشعار بـnotified_at قبل ما تبعت.
alter table public.notices add column if not exists notified_at timestamptz;

-- ================= أجهزة إشعارات الجهاز (Push / FCM) =================
-- التسجيل من دالة push-register بس (service role)، والتطبيق مش بيكتب هنا مباشرة.
create table if not exists public.push_tokens (
  token         text primary key,
  platform      text not null check (platform in ('android', 'ios', 'web')),
  topics        text[] not null default array['issue', 'activity', 'update'],
  created_at    timestamptz not null default now(),
  last_seen_at  timestamptz not null default now()
);
alter table public.push_tokens enable row level security;   -- من غير policies: service role بس

-- ============================ أمثلة استخدام ============================
-- 1) خلّي حسابك مشرف (غيّر الإيميل):
--    update auth.users
--       set raw_app_meta_data = coalesce(raw_app_meta_data, '{}'::jsonb) || '{"role":"admin"}'
--     where email = 'you@example.com';
--    (سجّل خروج ودخول تاني في التطبيق عشان الدور يوصل للـtoken)
--
-- 2) انشر عدد جديد (الإشعار بيوصل لحظيًا للتطبيق، والـwebhook بيبعت إيميل للمشتركين):
--    insert into public.notices (kind, title, body, route, issue)
--    values ('issue', 'العدد الثاني نزل: الإعاقة البصرية والحركية',
--            'اقرأه جوه الموقع أو نزّله PDF.', '/read', 2);
--
-- 3) انشر تحديث في الموقع:
--    insert into public.notices (kind, title, body, route)
--    values ('update', 'صفحة جديدة', 'ضفنا صفحة كذا.', '/');
