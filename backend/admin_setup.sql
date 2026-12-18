-- ============================================================================
-- مشرف «منظور» الوحيد: abdo43assa@gmail.com
-- الصق الملف ده في: Supabase Dashboard → SQL Editor → New query → Run
--
-- سياسات الأمان اللي في schema.sql بتسمح بالنشر (activities / notices) لأي حساب
-- فيه app_metadata.role = 'admin' بس. الدور ده مبيتغيّرش من التطبيق ولا من أي مستخدم،
-- فكده قاعدة البيانات نفسها هي اللي بتقفل النشر على المشرف.
--
-- لازم الحساب يكون متسجّل في التطبيق الأول (سجّل بالإيميل ده) عشان يبقى موجود في auth.users.
-- بعد التشغيل: سجّل خروج ودخول تاني في التطبيق عشان الدور يوصل للـ token.
-- ============================================================================

-- 1) خلّي الحساب ده مشرف
update auth.users
   set raw_app_meta_data = coalesce(raw_app_meta_data, '{}'::jsonb) || '{"role":"admin"}'
 where lower(email) = 'abdo43assa@gmail.com';

-- 2) شيل دور المشرف من أي حساب تاني
update auth.users
   set raw_app_meta_data = raw_app_meta_data - 'role'
 where lower(email) <> 'abdo43assa@gmail.com'
   and raw_app_meta_data ->> 'role' = 'admin';

-- 3) تأكيد: لازم يطلعلك صف واحد بس، إيميله abdo43assa@gmail.com ودوره admin
select email, raw_app_meta_data ->> 'role' as role
  from auth.users
 where raw_app_meta_data ->> 'role' = 'admin';
