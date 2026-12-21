// الربط الحقيقي بقاعدة بيانات Supabase (Postgres + Auth + Realtime + Edge Functions).
// بيتفعّل لوحده لما تمرّر SUPABASE_URL و SUPABASE_ANON_KEY (lib/config.dart).
// الجداول والسياسات: backend/schema.sql — والإيميلات: backend/supabase/functions — والشرح: DATABASE_SETUP.md
import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart' as sb;

import '../app_state.dart';
import '../data/content.dart';
import '../data/glossary.dart';
import 'backend.dart';
import 'social_io.dart' if (dart.library.js_interop) 'social_web.dart';

sb.SupabaseClient get _client => sb.Supabase.instance.client;

class SupabaseAuthService implements AuthService {
  AuthUser? _map(sb.User? u) {
    if (u == null) return null;
    final email = u.email ?? '';
    final meta = u.userMetadata ?? const <String, dynamic>{};
    String? str(String k) {
      final v = meta[k];
      return v is String && v.trim().isNotEmpty ? v.trim() : null;
    }

    // الاسم اللي المستخدم غيّره بإيده (name) له الأولوية، وبعده اسم حساب جوجل / فيسبوك (full_name).
    // فيسبوك ساعات مابيبعتش إيميل (لو الحساب برقم موبايل)، فعندنا اسم بديل.
    final name = str('name') ?? str('full_name') ?? (email.isNotEmpty ? email.split('@').first : 'قارئ منظور');
    // الرئيس: app_metadata.owner = true (بيتحط من SQL بس: backend/admin_users.sql). وهو كمان role=admin فصلاحيات النشر زي ما هي.
    final owner = u.appMetadata['owner'] == true;
    return AuthUser(name: name, email: email, isAdmin: owner || u.appMetadata['role'] == 'admin', isOwner: owner, avatarUrl: str('avatar_url'));
  }

  @override
  AuthUser? get current => _map(_client.auth.currentUser);
  @override
  bool get isLocal => false;
  @override
  bool get canReset => true;
  @override
  bool get canSocial => true;

  // جوجل وفيسبوك عن طريق Supabase OAuth. الجلسة بتوصل بعدين (changes)، وعلى الويب بعد رجوع الصفحة
  @override
  Future<void> signInWithProvider(SocialProvider provider) async {
    try {
      await startOAuth(provider == SocialProvider.google ? sb.OAuthProvider.google : sb.OAuthProvider.facebook);
    } catch (_) {
      throw const AuthException('social');
    }
  }

  // Supabase بيحفظ الجلسة لوحده، فخيار «خليني مسجّل» مش بيفرق هنا
  @override
  Future<AuthUser> signUp({required String name, required String email, required String password, required bool remember}) async {
    try {
      final r = await _client.auth.signUp(email: email.trim(), password: password, data: {'name': name.trim()});
      final u = _map(r.session?.user);
      if (u != null) return u;
      // تأكيد الإيميل مفعّل في Supabase: الحساب اتعمل بس لسه محتاج تأكيد
      throw const AuthException('confirm');
    } on sb.AuthException catch (e) {
      throw AuthException(e.message.toLowerCase().contains('already') ? 'exists' : 'unknown');
    } on AuthException {
      rethrow;
    } catch (_) {
      throw const AuthException('unknown');
    }
  }

  @override
  Future<AuthUser> signIn({required String email, required String password, required bool remember}) async {
    try {
      final r = await _client.auth.signInWithPassword(email: email.trim(), password: password);
      final u = _map(r.user);
      if (u == null) throw const AuthException('invalid');
      return u;
    } on sb.AuthException catch (e) {
      throw AuthException(e.message.toLowerCase().contains('not confirmed') ? 'unconfirmed' : 'invalid');
    } on AuthException {
      rethrow;
    } catch (_) {
      throw const AuthException('unknown');
    }
  }

  @override
  Future<void> signOut() => _client.auth.signOut();

  @override
  Future<void> resetPassword(String email) async {
    try {
      await _client.auth.resetPasswordForEmail(email.trim());
    } catch (_) {
      throw const AuthException('unknown');
    }
  }

  @override
  Future<AuthUser> updateName(String name) async {
    try {
      await _client.auth.updateUser(sb.UserAttributes(data: {'name': name.trim()}));
    } catch (_) {
      throw const AuthException('unknown');
    }
    final u = current;
    if (u == null) throw const AuthException('invalid');
    return u;
  }

  // الصورة في bucket اسمه avatars (backend/avatars.sql): ملف واحد لكل حساب باسم <id الحساب>/avatar.png،
  // ورابطه بيتحفظ في بيانات الحساب (avatar_url). رقم النسخة في آخر الرابط عشان المتصفح ياخد الصورة الجديدة.
  @override
  Future<AuthUser> updateAvatar(UploadFile? file) async {
    final id = _client.auth.currentUser?.id;
    if (id == null) throw const AuthException('invalid');
    final store = _client.storage.from('avatars');
    final path = '$id/avatar.png';
    try {
      String? url;
      if (file != null) {
        await store.uploadBinary(path, file.bytes, fileOptions: const sb.FileOptions(contentType: 'image/png', upsert: true));
        url = '${store.getPublicUrl(path)}?v=${DateTime.now().millisecondsSinceEpoch}';
      }
      await _client.auth.updateUser(sb.UserAttributes(data: {'avatar_url': url}));
      if (file == null) {
        try {
          await store.remove([path]);
        } catch (_) {} // الصورة اتشالت من الحساب أصلًا، لو مسح الملف فشل مش مشكلة
      }
    } catch (e) {
      assert(() {
        // ignore: avoid_print
        print('updateAvatar فشل: $e');
        return true;
      }());
      throw const AuthException('unknown');
    }
    final u = current;
    if (u == null) throw const AuthException('invalid');
    return u;
  }

  @override
  Future<void> changePassword({required String oldPassword, required String newPassword}) async {
    final email = _client.auth.currentUser?.email;
    if (email == null) throw const AuthException('invalid');
    try {
      // نتأكد من كلمة السر القديمة الأول
      await _client.auth.signInWithPassword(email: email, password: oldPassword);
    } catch (_) {
      throw const AuthException('invalid');
    }
    try {
      await _client.auth.updateUser(sb.UserAttributes(password: newPassword));
    } catch (_) {
      throw const AuthException('unknown');
    }
  }

  @override
  Stream<void>? get changes => _client.auth.onAuthStateChange.map((_) {});
}

class SupabaseBackend implements Backend {
  @override
  bool get remote => true;

  @override
  Future<List<Notice>> notices() async {
    final rows = await _client.from('notices').select().order('created_at', ascending: false).limit(50);
    return [for (final r in rows) Notice.fromJson(Map<String, dynamic>.from(r))];
  }

  @override
  Stream<Notice> liveNotices() {
    final ctrl = StreamController<Notice>.broadcast();
    final ch = _client.channel('public:notices');
    ch
        .onPostgresChanges(
          event: sb.PostgresChangeEvent.insert,
          schema: 'public',
          table: 'notices',
          callback: (payload) => ctrl.add(Notice.fromJson(Map<String, dynamic>.from(payload.newRecord))),
        )
        .subscribe();
    ctrl.onCancel = () => _client.removeChannel(ch);
    return ctrl.stream;
  }

  @override
  Future<List<Activity>> activities() async {
    final rows = await _client.from('activities').select().order('created_at', ascending: true);
    return [for (final r in rows) Activity.fromRow(Map<String, dynamic>.from(r))];
  }

  // الإدخال مسموح للمشرفين بس (سياسة RLS)، والـtrigger بيعمل إشعار لوحده
  @override
  Future<Activity> publishActivity(Activity a) async {
    final row = await _client
        .from('activities')
        .insert({'issue': a.issue, 'title': a.title, 'time_text': a.time, 'materials': a.materials, 'steps': a.steps, 'kind': a.kind.name, 'url': a.url})
        .select()
        .single();
    return Activity.fromRow(Map<String, dynamic>.from(row));
  }

  // الحذف للمشرف بس. لو الحساب مش مشرف، Supabase بيرجّع صفر صفوف من غير error، فبنتأكد إن صف اتمسح فعلًا
  @override
  Future<void> deleteActivity(Activity a) async {
    final id = a.id;
    if (id == null) throw const BackendException('builtin');
    try {
      final rows = await _client.from('activities').delete().eq('id', id).select('id');
      if (rows.isEmpty) throw const BackendException('forbidden');
    } on sb.PostgrestException catch (e) {
      throw BackendException(e.code == '42501' ? 'forbidden' : 'unknown');
    }
  }

  @override
  Future<List<Issue>> issues() async {
    final rows = await _client.from('issues').select().order('n', ascending: true);
    return [for (final r in rows) Issue.fromRow(Map<String, dynamic>.from(r))];
  }

  static const _pdfMax = 50 * 1024 * 1024, _coverMax = 10 * 1024 * 1024;

  bool _denied(Object e) {
    final s = e.toString().toLowerCase();
    return s.contains('row-level security') || s.contains('unauthorized') || s.contains('403') || s.contains('401');
  }

  // الرفع لـ Storage (bucket اسمه issues) والصف في جدول issues: الاتنين للمشرف بس (سياسات RLS في admin_features.sql).
  // رفع رقم عدد موجود بيستبدل ملفاته وبياناته من غير إشعار جديد.
  @override
  Future<Issue> publishIssue(IssueUpload u) async {
    if (u.pdf.ext != 'pdf') throw const BackendException('type');
    if (u.pdf.bytes.lengthInBytes > _pdfMax) throw const BackendException('size');
    final cov = u.cover;
    String? coverExt, coverMime;
    if (cov != null) {
      switch (cov.ext) {
        case 'jpg' || 'jpeg':
          coverExt = 'jpg';
          coverMime = 'image/jpeg';
        case 'png':
          coverExt = 'png';
          coverMime = 'image/png';
        case 'webp':
          coverExt = 'webp';
          coverMime = 'image/webp';
        default:
          throw const BackendException('type');
      }
      if (cov.bytes.lengthInBytes > _coverMax) throw const BackendException('size');
    }
    final store = _client.storage.from('issues');
    final stamp = DateTime.now().millisecondsSinceEpoch; // بيكسر كاش الرابط لو العدد اتستبدل
    try {
      final pdfPath = 'issue-${u.n}/manzour-issue-${u.n}.pdf';
      await store.uploadBinary(pdfPath, u.pdf.bytes, fileOptions: const sb.FileOptions(contentType: 'application/pdf', upsert: true));
      final row = <String, dynamic>{'n': u.n, 'title': u.title, 'date_text': u.date, 'pdf_url': '${store.getPublicUrl(pdfPath)}?v=$stamp'};
      if (cov != null) {
        final coverPath = 'issue-${u.n}/cover.$coverExt';
        await store.uploadBinary(coverPath, cov.bytes, fileOptions: sb.FileOptions(contentType: coverMime, upsert: true));
        row['cover_url'] = '${store.getPublicUrl(coverPath)}?v=$stamp'; // من غير غلاف جديد بنسيب القديم زي ما هو
      }
      final saved = await _client.from('issues').upsert(row).select().single();
      return Issue.fromRow(Map<String, dynamic>.from(saved));
    } on BackendException {
      rethrow;
    } catch (e) {
      throw BackendException(_denied(e) ? 'forbidden' : 'unknown');
    }
  }

  // ---------- حذف وتعديل الأعداد المنشورة ----------
  // مسار الملف جوه bucket «issues» من رابطه العام:
  // https://xxx.supabase.co/storage/v1/object/public/issues/<path>
  String? _issuePath(String? url) {
    if (url == null) return null;
    const marker = '/object/public/issues/';
    final i = url.indexOf(marker);
    if (i < 0) return null;
    return Uri.decodeComponent(url.substring(i + marker.length).split('?').first);
  }

  @override
  Future<void> deleteIssue(Issue issue) async {
    try {
      // لو RLS رفض، Supabase بيرجّع صفوف فاضية من غير error، فبنتأكد إن الصف اتمسح فعلًا
      final rows = await _client.from('issues').delete().eq('n', issue.n).select();
      if (rows.isEmpty) throw const BackendException('forbidden');
      final paths = [_issuePath(issue.pdf), _issuePath(issue.cover)].whereType<String>().toList();
      if (paths.isNotEmpty) {
        try {
          await _client.storage.from('issues').remove(paths);
        } catch (_) {} // ملف يتيم مش مشكلة، المهم الصف اتمسح
      }
    } on BackendException {
      rethrow;
    } on sb.PostgrestException catch (e) {
      throw BackendException(e.code == '42501' ? 'forbidden' : 'unknown');
    }
  }

  // تعديل عدد: الاسم والتاريخ، ولو معاه pdf أو cover بيتستبدلوا في Storage.
  // عدد جوه الكود (مالوش صف في القاعدة) لازم pdf معاه، وبيتحفظ بعلامة silent عشان مفيش إشعار ولا إيميل للمشتركين.
  @override
  Future<void> updateIssue({required int n, required String title, required String date, UploadFile? pdf, UploadFile? cover}) async {
    if (pdf != null) {
      if (pdf.ext != 'pdf') throw const BackendException('type');
      if (pdf.bytes.lengthInBytes > _pdfMax) throw const BackendException('size');
    }
    String? coverExt, coverMime;
    if (cover != null) {
      switch (cover.ext) {
        case 'jpg' || 'jpeg':
          coverExt = 'jpg';
          coverMime = 'image/jpeg';
        case 'png':
          coverExt = 'png';
          coverMime = 'image/png';
        case 'webp':
          coverExt = 'webp';
          coverMime = 'image/webp';
        default:
          throw const BackendException('type');
      }
      if (cover.bytes.lengthInBytes > _coverMax) throw const BackendException('size');
    }
    try {
      final existing = await _client.from('issues').select('n, cover_url').eq('n', n).maybeSingle();
      if (existing == null && pdf == null) throw const BackendException('pdf');
      final store = _client.storage.from('issues');
      final stamp = DateTime.now().millisecondsSinceEpoch; // بيكسر كاش الرابط لو الملف اتستبدل
      final row = <String, dynamic>{'title': title, 'date_text': date};
      if (pdf != null) {
        final pdfPath = 'issue-$n/manzour-issue-$n.pdf';
        await store.uploadBinary(pdfPath, pdf.bytes, fileOptions: const sb.FileOptions(contentType: 'application/pdf', upsert: true));
        row['pdf_url'] = '${store.getPublicUrl(pdfPath)}?v=$stamp';
      }
      String? oldCover;
      if (cover != null) {
        final coverPath = 'issue-$n/cover.$coverExt';
        await store.uploadBinary(coverPath, cover.bytes, fileOptions: sb.FileOptions(contentType: coverMime, upsert: true));
        row['cover_url'] = '${store.getPublicUrl(coverPath)}?v=$stamp';
        final old = _issuePath(existing?['cover_url'] as String?);
        if (old != null && old != coverPath) oldCover = old; // غلاف قديم بامتداد مختلف: نمسحه بعد الحفظ
      }
      final List<Map<String, dynamic>> saved;
      if (existing == null) {
        saved = await _client.from('issues').insert({...row, 'n': n, 'silent': true}).select();
      } else {
        saved = await _client.from('issues').update(row).eq('n', n).select();
      }
      if (saved.isEmpty) throw const BackendException('forbidden');
      if (oldCover != null) {
        try {
          await store.remove([oldCover]);
        } catch (_) {} // ملف يتيم مش مشكلة
      }
    } on BackendException {
      rethrow;
    } catch (e) {
      throw BackendException(_denied(e) ? 'forbidden' : 'unknown');
    }
  }

  // ---------- معتقدات «خدعولك فقالوا» ----------
  // الجدول والـbucket (اسمه myths) وسياساتهم في backend/admin_myths.sql: القراءة للكل، والكتابة للمشرف بس.
  @override
  Future<List<Myth>> myths() async {
    final rows = await _client.from('myths').select().order('created_at', ascending: true);
    return [for (final r in rows) Myth.fromRow(Map<String, dynamic>.from(r))];
  }

  static const _mythImageMax = 10 * 1024 * 1024;

  /// اسم الملف جوه الـbucket من رابط الصورة العام (عشان نمسح الصورة القديمة لما تتبدّل)
  String? _mythPath(String? url) {
    if (url == null) return null;
    const marker = '/object/public/myths/';
    final i = url.indexOf(marker);
    if (i < 0) return null;
    return Uri.decodeComponent(url.substring(i + marker.length).split('?').first);
  }

  Future<void> _dropMythImage(String? url) async {
    final path = _mythPath(url);
    if (path == null) return;
    try {
      await _client.storage.from('myths').remove([path]);
    } catch (_) {} // لو ما اتمسحتش مش مشكلة، مجرد ملف زيادة
  }

  // جديد = insert، وتعديل معتقد من الأدمن = update بالـid، وتعديل معتقد جوه الكود = upsert بالـslot بتاعه.
  // لو الحساب مش مشرف، Supabase بيرجّع صفر صفوف من غير error، فبنتأكد إن صف اتحفظ فعلًا.
  @override
  Future<Myth> saveMyth(Myth m, {UploadFile? newImage, bool removeImage = false}) async {
    String? ext, mime;
    if (newImage != null) {
      switch (newImage.ext) {
        case 'jpg' || 'jpeg':
          ext = 'jpg';
          mime = 'image/jpeg';
        case 'png':
          ext = 'png';
          mime = 'image/png';
        case 'webp':
          ext = 'webp';
          mime = 'image/webp';
        default:
          throw const BackendException('type');
      }
      if (newImage.bytes.lengthInBytes > _mythImageMax) throw const BackendException('size');
    }
    final store = _client.storage.from('myths');
    final old = m.image != null && m.image!.startsWith('https://') ? m.image : null;
    String? url = removeImage ? null : old;
    String? uploaded;
    try {
      if (newImage != null) {
        final path = 'issue-${m.issue}/${DateTime.now().microsecondsSinceEpoch}.$ext';
        await store.uploadBinary(path, newImage.bytes, fileOptions: sb.FileOptions(contentType: mime));
        uploaded = store.getPublicUrl(path);
        url = uploaded;
      }
      final row = <String, dynamic>{'issue': m.issue, 'claim': m.claim, 'truth': m.truth, 'image_url': url, 'hidden': false};
      final List<Map<String, dynamic>> saved;
      final id = m.id;
      final slot = m.slot;
      if (id != null) {
        saved = await _client.from('myths').update(row).eq('id', id).select();
      } else if (slot != null) {
        saved = await _client.from('myths').upsert({...row, 'slot': slot}, onConflict: 'slot').select();
      } else {
        saved = await _client.from('myths').insert(row).select();
      }
      if (saved.isEmpty) throw const BackendException('forbidden');
      if (old != null && old != url) await _dropMythImage(old); // الصورة القديمة اتبدّلت أو اتشالت
      return Myth.fromRow(Map<String, dynamic>.from(saved.first));
    } catch (e) {
      if (uploaded != null) await _dropMythImage(uploaded); // الحفظ فشل، فمنسيبش الصورة الجديدة يتيمة
      if (e is BackendException) rethrow;
      throw BackendException(_denied(e) ? 'forbidden' : 'unknown');
    }
  }

  @override
  Future<Myth?> deleteMyth(Myth m) async {
    try {
      final slot = m.slot;
      if (slot == null) {
        final id = m.id;
        if (id == null) throw const BackendException('builtin');
        final rows = await _client.from('myths').delete().eq('id', id).select('id');
        if (rows.isEmpty) throw const BackendException('forbidden');
        await _dropMythImage(m.image);
        return null;
      }
      // معتقد جوه الكود: مينفعش نمسحه من الملف من التطبيق، فبنخبّيه
      final img = m.image != null && m.image!.startsWith('https://') ? m.image : null;
      final rows = await _client
          .from('myths')
          .upsert({'slot': slot, 'issue': m.issue, 'claim': m.claim, 'truth': m.truth, 'image_url': img, 'hidden': true}, onConflict: 'slot')
          .select();
      if (rows.isEmpty) throw const BackendException('forbidden');
      return Myth.fromRow(Map<String, dynamic>.from(rows.first));
    } on BackendException {
      rethrow;
    } catch (e) {
      throw BackendException(_denied(e) ? 'forbidden' : 'unknown');
    }
  }

  // ---------- مصطلحات القاموس ----------
  // الجدول (glossary_terms) والـbucket (glossary) وسياساتهم في backend/admin_glossary.sql:
  // القراءة للكل، والكتابة للمشرف والرئيس بس (التحقق جوه قاعدة البيانات مش في التطبيق).
  @override
  Future<List<GlossaryTerm>> glossaryTerms() async {
    final rows = await _client.from('glossary_terms').select().order('created_at', ascending: true);
    return [for (final r in rows) GlossaryTerm.fromRow(Map<String, dynamic>.from(r))];
  }

  static const _glossaryImageMax = 10 * 1024 * 1024;

  /// اسم الملف جوه الـbucket من رابط الصورة العام (عشان نمسح الصورة القديمة لما تتبدّل أو المصطلح يتحذف)
  String? _glossaryPath(String? url) {
    if (url == null) return null;
    const marker = '/object/public/glossary/';
    final i = url.indexOf(marker);
    if (i < 0) return null;
    return Uri.decodeComponent(url.substring(i + marker.length).split('?').first);
  }

  Future<void> _dropGlossaryImage(String? url) async {
    final path = _glossaryPath(url);
    if (path == null) return;
    try {
      await _client.storage.from('glossary').remove([path]);
    } catch (_) {} // لو ما اتمسحتش مش مشكلة، مجرد ملف زيادة
  }

  // جديد (id فاضي) = insert، وتعديل = update بالـid.
  // لو الحساب مش مشرف، Supabase بيرجّع صفر صفوف من غير error، فبنتأكد إن صف اتحفظ فعلًا.
  @override
  Future<GlossaryTerm> saveGlossaryTerm(GlossaryTerm t, {UploadFile? newImage, bool removeImage = false}) async {
    String? ext, mime;
    if (newImage != null) {
      switch (newImage.ext) {
        case 'jpg' || 'jpeg':
          ext = 'jpg';
          mime = 'image/jpeg';
        case 'png':
          ext = 'png';
          mime = 'image/png';
        case 'webp':
          ext = 'webp';
          mime = 'image/webp';
        default:
          throw const BackendException('type');
      }
      if (newImage.bytes.lengthInBytes > _glossaryImageMax) throw const BackendException('size');
    }
    final store = _client.storage.from('glossary');
    final old = t.imageUrl != null && t.imageUrl!.startsWith('https://') ? t.imageUrl : null;
    String? url = removeImage ? null : old;
    String? uploaded;
    try {
      if (newImage != null) {
        final path = 'terms/${DateTime.now().microsecondsSinceEpoch}.$ext';
        await store.uploadBinary(path, newImage.bytes, fileOptions: sb.FileOptions(contentType: mime));
        uploaded = store.getPublicUrl(path);
        url = uploaded;
      }
      final row = <String, dynamic>{
        'term': t.term,
        'english': t.english,
        'group_key': t.group.name,
        'short': t.short,
        'body': t.body,
        'example': t.example,
        'aliases': t.aliases,
        'image_url': url,
        'image_alt': url == null ? null : t.imageAlt,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      };
      final List<Map<String, dynamic>> saved;
      if (t.custom && t.id.isNotEmpty) {
        saved = await _client.from('glossary_terms').update(row).eq('id', t.id).select();
      } else {
        saved = await _client.from('glossary_terms').insert(row).select();
      }
      if (saved.isEmpty) throw const BackendException('forbidden');
      if (old != null && old != url) await _dropGlossaryImage(old); // الصورة القديمة اتبدّلت أو اتشالت
      return GlossaryTerm.fromRow(Map<String, dynamic>.from(saved.first));
    } catch (e) {
      if (uploaded != null) await _dropGlossaryImage(uploaded); // الحفظ فشل، فمنسيبش الصورة الجديدة يتيمة
      if (e is BackendException) rethrow;
      throw BackendException(_denied(e) ? 'forbidden' : 'unknown');
    }
  }

  @override
  Future<void> deleteGlossaryTerm(GlossaryTerm t) async {
    try {
      if (!t.custom || t.id.isEmpty) throw const BackendException('builtin');
      final rows = await _client.from('glossary_terms').delete().eq('id', t.id).select('id');
      if (rows.isEmpty) throw const BackendException('forbidden');
      await _dropGlossaryImage(t.imageUrl);
    } on BackendException {
      rethrow;
    } catch (e) {
      throw BackendException(_denied(e) ? 'forbidden' : 'unknown');
    }
  }

  // ---------- إدارة المستخدمين (الرئيس بس) ----------
  // كل حاجة بتعدّي على دوال في قاعدة البيانات (backend/admin_users.sql) وهي اللي بتتأكد إن اللي بينفّذ هو الرئيس،
  // فالحماية مش في التطبيق: أي حد غير الرئيس بياخد forbidden حتى لو نادى الدالة بإيده.
  BackendException _userError(Object e) {
    if (e is sb.PostgrestException) {
      final m = '${e.message}'.toLowerCase();
      if (e.code == '42501' || m.contains('forbidden')) return const BackendException('forbidden');
      for (final c in const ['self', 'owner', 'notfound', 'in_use']) {
        if (m.contains(c)) return BackendException(c);
      }
      // الدالة لسه متعملتش (admin_users.sql ما اتشغّلش)
      if (e.code == 'PGRST202' || e.code == '42883') return const BackendException('unsupported');
    }
    return const BackendException('unknown');
  }

  @override
  Future<List<ManagedUser>> listUsers() async {
    try {
      final rows = await _client.rpc('admin_list_users') as List;
      return [for (final r in rows) ManagedUser.fromRow(Map<String, dynamic>.from(r as Map))];
    } catch (e) {
      throw _userError(e);
    }
  }

  @override
  Future<void> setUserAdmin(String id, bool admin) async {
    try {
      await _client.rpc('admin_set_role', params: {'target': id, 'make_admin': admin});
    } catch (e) {
      throw _userError(e);
    }
  }

  @override
  Future<void> deleteUser(String id) async {
    try {
      await _client.rpc('admin_delete_user', params: {'target': id});
    } catch (e) {
      throw _userError(e);
    }
  }

  // ---------- نسخ التطبيق (جدول app_releases + bucket اسمه releases: backend/app_releases.sql) ----------
  @override
  Future<Map<String, AppRelease>> releases() async {
    final rows = await _client.from('app_releases').select();
    return {for (final r in rows) r['platform'].toString(): AppRelease.fromRow(Map<String, dynamic>.from(r))};
  }

  // الصلاحية للرئيس بس (سياسات RLS بتستخدم is_owner())، فأي حد غيره بياخد forbidden
  @override
  Future<AppRelease> saveRelease({required String platform, required String version, String? url, UploadFile? file}) async {
    final exts = platform == 'android' ? const ['apk'] : const ['exe', 'msi', 'zip'];
    final link = (url ?? '').trim();
    if (file != null && !exts.contains(file.ext)) throw const BackendException('type');
    if (file != null && file.bytes.lengthInBytes > 50 * 1024 * 1024) throw const BackendException('size'); // حد الخطة المجانية
    if (file == null && link.isNotEmpty) {
      final u = Uri.tryParse(link);
      if (u == null || u.scheme != 'https' || u.host.isEmpty) throw const BackendException('link');
    }
    try {
      final old = (await _client.from('app_releases').select().eq('platform', platform).maybeSingle());
      final before = old == null ? null : AppRelease.fromRow(Map<String, dynamic>.from(old));
      var outUrl = before?.url ?? '';
      String? outFile = before?.fileName;
      final store = _client.storage.from('releases');
      if (file != null) {
        // اسم آمن (حروف وأرقام بس) + رقم الإصدار، عشان كل نسخة ليها رابط جديد والمتصفح ميجيبش القديمة
        final safe = version.replaceAll(RegExp(r'[^0-9A-Za-z._-]'), '-');
        final path = '$platform/Manzour-${safe.isEmpty ? DateTime.now().millisecondsSinceEpoch : safe}.${file.ext}';
        await store.uploadBinary(path, file.bytes, fileOptions: const sb.FileOptions(upsert: true));
        outUrl = store.getPublicUrl(path);
        if (before?.fileName != null && before!.fileName != path) {
          try {
            await store.remove([before.fileName!]);
          } catch (_) {} // الملف القديم لو ما اتمسحش مش مشكلة
        }
        outFile = path;
      } else if (link.isNotEmpty) {
        outUrl = link;
        if (before?.fileName != null) {
          try {
            await store.remove([before!.fileName!]);
          } catch (_) {}
        }
        outFile = null;
      }
      if (outUrl.isEmpty) throw const BackendException('empty');
      final row = await _client
          .from('app_releases')
          .upsert({'platform': platform, 'version': version.trim(), 'url': outUrl, 'file_name': outFile, 'updated_at': DateTime.now().toUtc().toIso8601String()})
          .select()
          .single();
      return AppRelease.fromRow(Map<String, dynamic>.from(row));
    } on BackendException {
      rethrow;
    } on sb.PostgrestException catch (e) {
      if (e.code == '42501') throw const BackendException('forbidden');
      if (e.code == 'PGRST205' || e.code == '42P01') throw const BackendException('unsupported'); // الجدول لسه متعملش
      throw const BackendException('unknown');
    } catch (e) {
      throw BackendException(_denied(e) ? 'forbidden' : 'unknown');
    }
  }

  @override
  Future<String> subscribe(Subscription s) async {
    final r = await _invoke('subscribe', {'email': s.email, 'topics': s.topics});
    final d = r.data;
    return d is Map && d['status'] != null ? d['status'].toString() : 'pending';
  }

  @override
  Future<void> unsubscribe(String email) async {
    await _invoke('subscribe', {'action': 'unsubscribe', 'email': email});
  }

  // الدوال عليها حدود طلبات: 429 بنحوّلها لاستثناء يفهمه التطبيق
  Future<sb.FunctionResponse> _invoke(String fn, Map<String, dynamic> body) async {
    try {
      return await _client.functions.invoke(fn, body: body);
    } on sb.FunctionException catch (e) {
      if (e.status == 429) throw const RateLimitedException();
      final d = e.details;
      if (d is Map && d['error'] == 'mail') throw const MailFailedException();
      rethrow;
    }
  }

  @override
  Future<void> registerPush({required String token, required String platform, required List<String> topics}) async {
    await _invoke('push-register', {'action': 'register', 'token': token, 'platform': platform, 'topics': topics});
  }

  @override
  Future<void> unregisterPush(String token) async {
    await _invoke('push-register', {'action': 'unregister', 'token': token});
  }

  @override
  Future<Subscription?> mySubscription(String email) async {
    final row = await _client.from('subscribers').select('email, topics, status').eq('email', email.toLowerCase()).maybeSingle();
    if (row == null || row['status'] == 'unsubscribed') return null;
    return Subscription.fromTopics(row['email'] as String, (row['topics'] as List?) ?? const [], row['status'] as String);
  }
}
