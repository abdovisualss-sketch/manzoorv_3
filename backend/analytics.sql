-- شغّله مرة واحدة في Supabase > SQL Editor (بعد admin_users.sql)
create table if not exists public.app_events(
  id bigint generated always as identity primary key,
  kind text not null check (kind in ('open','download','pdf','read_start','read_end','like','activities','activity_start')),
  issue int not null default 0,
  ref text not null default '' check (length(ref) < 80),
  platform text not null check (length(platform) < 20),
  device text not null check (length(device) < 40),
  created_at timestamptz not null default now(),
  unique (kind, device, issue, ref, platform));
alter table public.app_events enable row level security;
drop policy if exists app_events_insert on public.app_events;
create policy app_events_insert on public.app_events for insert to anon, authenticated with check (true);
grant insert on public.app_events to anon, authenticated;

create or replace function public.owner_stats() returns json
language plpgsql security definer set search_path = public as $$
begin
  if not coalesce(public.is_owner(), false) then raise exception 'forbidden'; end if;
  return (select json_object_agg(k, json_build_object('all', a, 'week', w)) from (
    select k, count(distinct who) a, count(distinct who) filter (where at > now() - interval '7 days') w
    from (
      select case when kind in ('open','download') then kind || ':' || platform else kind end k, device who, created_at at from app_events
      union all select 'signups', id::text, created_at from auth.users
      union all select 'subscribers', email, null from subscribers
    ) x group by k) y);
end $$;
revoke all on function public.owner_stats() from public, anon;
grant execute on function public.owner_stats() to authenticated;
