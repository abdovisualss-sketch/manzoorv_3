-- ============================================================================
-- «منظور»: تعديل الأعداد وحذفها
--   ١) عمود silent: عدد جوه التطبيق (زي العدد الأول) لما يتحوّل لعدد عادي من زرار «تعديل» مفيش إشعار ولا إيميل
--   ٢) لما عدد يتحذف، إشعار «العدد ... نزل» بتاعه يتحذف معاه
-- الصق الملف ده في: Supabase Dashboard → SQL Editor → New query → Run
-- تقدر تشغّله أكتر من مرة من غير مشاكل. ولازم admin_features.sql يكون اتشغّل قبله.
-- (الصلاحيات نفسها موجودة أصلًا: سياسة "issues: المشرف يدير" for all + سياسات حذف واستبدال ملفات الـbucket)
-- ============================================================================

-- ---------- ١) عمود silent ----------
alter table public.issues add column if not exists silent boolean not null default false;

create or replace function public.notice_on_issue() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if new.silent then
    return new;   -- عدد اتنشر قبل كده: من غير إشعار ولا إيميل
  end if;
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

-- ---------- ٢) حذف إشعار العدد مع العدد ----------
create or replace function public.notice_cleanup_on_issue_delete() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  delete from public.notices where kind = 'issue' and issue = old.n;
  return old;
end $$;

drop trigger if exists issues_notice_cleanup on public.issues;
create trigger issues_notice_cleanup after delete on public.issues
  for each row execute function public.notice_cleanup_on_issue_delete();
