-- =====================================================================
-- إدارة المستخدمين: رئيس واحد بس (إيميل واحد) يشوف كل المسجّلين،
-- يخلّي حد أدمن أو يشيل منه الأدمن، ويحذف أي حساب.
--
-- شغّله مرة واحدة في Supabase ← SQL Editor (ينفع تشغّله تاني من غير مشاكل).
--
-- إزاي شغّال:
--   • الرئيس = حساب عنده في app_metadata:  "owner": true  و "role": "admin"
--     (role=admin بيخلّي كل صلاحيات النشر اللي عندك دلوقتي تفضل شغّالة زي ما هي).
--   • الأدمن العادي = "role": "admin" بس.
--   • علامة الرئيس بتتحط من SQL (الجزء اللي تحت) بس، ومفيش دالة ولا زرار في التطبيق يقدر يديها لحد.
--   • الدوال دي بتتأكد من الصلاحية جوه قاعدة البيانات نفسها، فحتى لو حد لعب في التطبيق مش هتمشي معاه.
-- =====================================================================

-- هل اللي بينفّذ دلوقتي هو الرئيس؟ (بنقرا من جدول المستخدمين مباشرة مش من الـJWT، عشان التغيير يتطبّق فورًا)
create or replace function public.is_owner()
returns boolean
language sql
stable
security definer
set search_path = public, auth
as $$
  select exists (
    select 1 from auth.users u
    where u.id = auth.uid() and u.raw_app_meta_data ->> 'owner' = 'true'
  );
$$;

-- 1) كل المسجّلين (الرئيس بس)
create or replace function public.admin_list_users()
returns table (
  id uuid,
  email text,
  name text,
  avatar_url text,
  provider text,
  created_at timestamptz,
  last_sign_in_at timestamptz,
  confirmed boolean,
  role text
)
language plpgsql
stable
security definer
set search_path = public, auth
as $$
begin
  if not public.is_owner() then
    raise exception 'forbidden' using errcode = '42501';
  end if;

  return query
  select
    u.id,
    coalesce(u.email, '')::text,
    coalesce(
      nullif(u.raw_user_meta_data ->> 'name', ''),
      nullif(u.raw_user_meta_data ->> 'full_name', ''),
      nullif(split_part(coalesce(u.email, ''), '@', 1), ''),
      'مستخدم'
    )::text,
    nullif(u.raw_user_meta_data ->> 'avatar_url', '')::text,
    coalesce(u.raw_app_meta_data ->> 'provider', 'email')::text,
    u.created_at,
    u.last_sign_in_at,
    (u.email_confirmed_at is not null),
    (case
       when u.raw_app_meta_data ->> 'owner' = 'true' then 'owner'
       when u.raw_app_meta_data ->> 'role' = 'admin' then 'admin'
       else 'user'
     end)::text
  from auth.users u
  order by
    (u.raw_app_meta_data ->> 'owner' = 'true') desc nulls last,
    u.created_at desc;
end;
$$;

-- 2) خلّي حد أدمن / شيل منه الأدمن (الرئيس بس)
create or replace function public.admin_set_role(target uuid, make_admin boolean)
returns void
language plpgsql
security definer
set search_path = public, auth
as $$
begin
  if not public.is_owner() then
    raise exception 'forbidden' using errcode = '42501';
  end if;
  if target = auth.uid() then
    raise exception 'self';
  end if;
  if exists (select 1 from auth.users u where u.id = target and u.raw_app_meta_data ->> 'owner' = 'true') then
    raise exception 'owner';
  end if;

  if make_admin then
    update auth.users u
       set raw_app_meta_data = coalesce(u.raw_app_meta_data, '{}'::jsonb) || jsonb_build_object('role', 'admin')
     where u.id = target;
  else
    update auth.users u
       set raw_app_meta_data = coalesce(u.raw_app_meta_data, '{}'::jsonb) - 'role'
     where u.id = target;
  end if;

  if not found then
    raise exception 'notfound';
  end if;
end;
$$;

-- 3) احذف حساب (الرئيس بس). مينفعش يحذف نفسه ولا يحذف الرئيس.
create or replace function public.admin_delete_user(target uuid)
returns void
language plpgsql
security definer
set search_path = public, auth
as $$
begin
  if not public.is_owner() then
    raise exception 'forbidden' using errcode = '42501';
  end if;
  if target = auth.uid() then
    raise exception 'self';
  end if;
  if exists (select 1 from auth.users u where u.id = target and u.raw_app_meta_data ->> 'owner' = 'true') then
    raise exception 'owner';
  end if;

  delete from auth.users u where u.id = target;

  if not found then
    raise exception 'notfound';
  end if;
exception
  -- لو فيه جدول عندك بيشاور على الحساب من غير on delete cascade
  when foreign_key_violation then
    raise exception 'in_use';
end;
$$;

-- الدوال دي للمسجّلين بس (مش للزوّار)، والصلاحية الحقيقية جوّاها
revoke all on function public.is_owner() from public, anon;
revoke all on function public.admin_list_users() from public, anon;
revoke all on function public.admin_set_role(uuid, boolean) from public, anon;
revoke all on function public.admin_delete_user(uuid) from public, anon;
grant execute on function public.is_owner() to authenticated;
grant execute on function public.admin_list_users() to authenticated;
grant execute on function public.admin_set_role(uuid, boolean) to authenticated;
grant execute on function public.admin_delete_user(uuid) to authenticated;

-- =====================================================================
-- تعيين الرئيس (الإيميل الوحيد اللي يتحكم).
-- غيّر الإيميل اللي تحت لإيميلك، وشغّل الجزء ده.
-- لو شغّلته بإيميل تاني، الرئيس القديم بيفضل أدمن عادي والرئاسة بتنتقل للجديد (فيه رئيس واحد دايمًا).
-- لازم الحساب يكون مسجّل في التطبيق قبل ما تشغّله.
-- =====================================================================
do $$
declare
  owner_email text := 'abdo43assa@gmail.com';   -- ← غيّره لإيميل الرئيس
begin
  update auth.users u
     set raw_app_meta_data = u.raw_app_meta_data - 'owner'
   where u.raw_app_meta_data ->> 'owner' is not null;

  update auth.users u
     set raw_app_meta_data = coalesce(u.raw_app_meta_data, '{}'::jsonb) || '{"role":"admin","owner":true}'::jsonb
   where lower(u.email) = lower(owner_email);

  if not found then
    raise exception 'مفيش حساب مسجّل بالإيميل ده (%). سجّل بيه في التطبيق الأول وبعدين شغّل السكريبت تاني.', owner_email;
  end if;
end $$;

-- للتأكد: لازم يظهر صف واحد بس عنده owner = true
-- select email, raw_app_meta_data from auth.users where raw_app_meta_data ->> 'owner' = 'true';
