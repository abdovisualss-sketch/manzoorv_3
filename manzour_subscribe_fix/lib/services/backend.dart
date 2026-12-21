// طبقة البيانات: واجهة واحدة والتطبيق مش فارق معاه بيشتغل على إيه.
//   LocalBackend    = كل حاجة على الجهاز (الوضع الحالي، من غير سيرفر)
//   SupabaseBackend = قاعدة بيانات حقيقية (lib/services/supabase_backend.dart)
import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:shared_preferences/shared_preferences.dart';

import '../data/content.dart';
import '../data/glossary.dart';

/// اشتراك الإيميل: أنهي أنواع تتبعتلك
class Subscription {
  const Subscription({required this.email, this.issues = true, this.activities = true, this.updates = true, this.status = 'active'});
  final String email;
  final bool issues, activities, updates;
  final String status; // active | pending (مستني تأكيد الإيميل)

  List<String> get topics => [if (issues) 'issue', if (activities) 'activity', if (updates) 'update'];

  Subscription copyWith({String? email, bool? issues, bool? activities, bool? updates, String? status}) => Subscription(
        email: email ?? this.email,
        issues: issues ?? this.issues,
        activities: activities ?? this.activities,
        updates: updates ?? this.updates,
        status: status ?? this.status,
      );

  factory Subscription.fromTopics(String email, Iterable<dynamic> topics, String status) {
    final t = topics.map((e) => e.toString()).toSet();
    return Subscription(email: email, issues: t.contains('issue'), activities: t.contains('activity'), updates: t.contains('update'), status: status);
  }

  Map<String, dynamic> toJson() => {'email': email, 'topics': topics, 'status': status};

  static Subscription? tryParse(String? s) {
    if (s == null) return null;
    try {
      final j = jsonDecode(s) as Map<String, dynamic>;
      return Subscription.fromTopics(j['email'] as String, (j['topics'] as List?) ?? const [], (j['status'] as String?) ?? 'active');
    } catch (_) {
      return null;
    }
  }
}

/// السيرفر رفض الطلب لأنه جه كتير في وقت قصير (HTTP 429)
class RateLimitedException implements Exception {
  const RateLimitedException();
  @override
  String toString() => 'RateLimitedException';
}

/// خدمة الإيميل رفضت رسالة التأكيد
class MailFailedException implements Exception {
  const MailFailedException();
}

/// ملف اتختار من الجهاز عشان يترفع (اسمه + محتواه)
class UploadFile {
  const UploadFile(this.name, this.bytes);
  final String name;
  final Uint8List bytes;
  String get ext {
    final i = name.lastIndexOf('.');
    return i < 0 ? '' : name.substring(i + 1).toLowerCase();
  }
}

/// بيانات عدد جديد قبل الرفع (PDF إجباري، والغلاف اختياري)
class IssueUpload {
  const IssueUpload({required this.n, required this.title, required this.date, required this.pdf, this.cover});
  final int n;
  final String title, date;
  final UploadFile pdf;
  final UploadFile? cover;
}

/// رتبة الحساب: owner = الرئيس (واحد بس، بيتحدد من SQL)، admin = مشرف، user = قارئ عادي
enum UserRole { owner, admin, user }

/// حساب مسجّل في التطبيق، بيشوفه الرئيس بس في صفحة «إدارة المستخدمين»
class ManagedUser {
  const ManagedUser({
    required this.id,
    required this.email,
    required this.name,
    required this.role,
    this.avatarUrl,
    this.provider = 'email',
    this.createdAt,
    this.lastSignInAt,
    this.confirmed = true,
  });
  final String id, email, name, provider;
  final String? avatarUrl;
  final UserRole role;
  final DateTime? createdAt, lastSignInAt;
  final bool confirmed; // الإيميل اتأكّد ولا لسه

  bool get isOwner => role == UserRole.owner;
  bool get isAdmin => role == UserRole.admin || role == UserRole.owner;

  ManagedUser withRole(UserRole r) => ManagedUser(
        id: id,
        email: email,
        name: name,
        role: r,
        avatarUrl: avatarUrl,
        provider: provider,
        createdAt: createdAt,
        lastSignInAt: lastSignInAt,
        confirmed: confirmed,
      );

  factory ManagedUser.fromRow(Map<String, dynamic> r) {
    DateTime? dt(Object? v) => v == null ? null : DateTime.tryParse(v.toString())?.toLocal();
    return ManagedUser(
      id: r['id'].toString(),
      email: (r['email'] ?? '').toString(),
      name: (r['name'] ?? '').toString(),
      avatarUrl: r['avatar_url'] as String?,
      provider: (r['provider'] ?? 'email').toString(),
      createdAt: dt(r['created_at']),
      lastSignInAt: dt(r['last_sign_in_at']),
      confirmed: r['confirmed'] != false,
      role: switch (r['role']) {
        'owner' => UserRole.owner,
        'admin' => UserRole.admin,
        _ => UserRole.user,
      },
    );
  }
}

/// أحدث نسخة من تطبيق أندرويد أو الكمبيوتر (platform: android | windows)، الرئيس بس هو اللي بيحدّثها
class AppRelease {
  const AppRelease({required this.platform, required this.version, required this.url, this.fileName, this.updatedAt});
  final String platform, version, url;
  final String? fileName; // اسم الملف لو اترفع على Storage (null = رابط خارجي)
  final DateTime? updatedAt;

  factory AppRelease.fromRow(Map<String, dynamic> r) => AppRelease(
        platform: r['platform'].toString(),
        version: (r['version'] ?? '').toString(),
        url: (r['url'] ?? '').toString(),
        fileName: r['file_name'] as String?,
        updatedAt: r['updated_at'] == null ? null : DateTime.tryParse(r['updated_at'].toString())?.toLocal(),
      );
}

/// خطأ نقدر نشرحه للمشرف. الأكواد: type | size | forbidden | builtin | unsupported | pdf | unknown
/// وفي إدارة المستخدمين كمان: self (على نفسك) | owner (على الرئيس) | notfound | in_use (الحساب مرتبط ببيانات)
class BackendException implements Exception {
  const BackendException(this.code);
  final String code;
  @override
  String toString() => 'BackendException($code)';
}

abstract class Backend {
  /// true = متوصّل بسيرفر حقيقي
  bool get remote;

  /// الإشعارات (الأحدث الأول)
  Future<List<Notice>> notices();

  /// إشعارات لحظية: كل ما حد ينشر عدد/نشاط/تحديث بيوصل هنا فورًا
  Stream<Notice> liveNotices();

  /// الأنشطة اللي اتضافت بعد النسخة (اللي في kActivities بتفضل جوه التطبيق)
  Future<List<Activity>> activities();

  /// بيرجّع النشاط بعد ما اتحفظ (وليه id) عشان يتحذف بعدين
  Future<Activity> publishActivity(Activity a);

  /// المشرف بس (سياسة RLS في Supabase بتقفلها على أي حد تاني)
  Future<void> deleteActivity(Activity a);

  /// الأعداد اللي اتنشرت من الأدمن (غير اللي جوه kIssues)
  Future<List<Issue>> issues();

  /// رفع عدد جديد (PDF + غلاف): المشرف بس، ومتاح مع Supabase بس
  Future<Issue> publishIssue(IssueUpload u);

  /// حذف عدد منشور من الأدمن (الصف + ملفاته). المشرف بس، ومع Supabase بس.
  Future<void> deleteIssue(Issue issue);

  /// تعديل عدد منشور: الاسم والتاريخ، ولو بعتّ pdf أو cover بيتستبدلوا.
  /// العدد اللي جوه الكود (من غير صف في القاعدة) لازم pdf معاه، وبيتحفظ من غير إشعار ولا إيميل للمشتركين.
  /// المشرف بس، ومع Supabase بس.
  Future<void> updateIssue({required int n, required String title, required String date, UploadFile? pdf, UploadFile? cover});

  /// معتقدات «خدعوك فقالوا» اللي اتضافت أو اتعدّلت أو اتحذفت من الأدمن (غير اللي جوه kMythsByIssue)
  Future<List<Myth>> myths();

  /// حفظ معتقد: جديد (من غير id وslot) أو تعديل. newImage = صورة جديدة، removeImage = شيل الصورة.
  /// المشرف بس، ومتاح مع Supabase بس.
  Future<Myth> saveMyth(Myth m, {UploadFile? newImage, bool removeImage = false});

  /// حذف معتقد: اللي اتضاف من الأدمن بيتمسح، واللي جوه الكود بيتخبّى (وبيرجّع صف الإخفاء)
  Future<Myth?> deleteMyth(Myth m);

  /// مصطلحات القاموس اللي اتضافت من المشرف أو الرئيس (غير اللي جوه kGlossary). القراءة للكل.
  Future<List<GlossaryTerm>> glossaryTerms();

  /// حفظ مصطلح: جديد (id فاضي) أو تعديل. newImage = صورة جديدة، removeImage = شيل الصورة.
  /// المشرف والرئيس بس (سياسة RLS في backend/admin_glossary.sql)، ومتاح مع Supabase بس.
  /// أكواد الخطأ: type | size | forbidden | unsupported | unknown
  Future<GlossaryTerm> saveGlossaryTerm(GlossaryTerm t, {UploadFile? newImage, bool removeImage = false});

  /// حذف مصطلح اتضاف من الأدمن (والصورة بتاعته). المشرف والرئيس بس.
  Future<void> deleteGlossaryTerm(GlossaryTerm t);

  /// الرئيس بس: كل الحسابات المسجّلة (الرئيس الأول بعدين الأحدث). متاح مع Supabase بس.
  /// الصلاحية بتتفحص في قاعدة البيانات (backend/admin_users.sql) مش في التطبيق.
  Future<List<ManagedUser>> listUsers();

  /// الرئيس بس: خلّي حساب مشرف (admin = true) أو شيل منه الإشراف (false). مينفعش على نفسه ولا على الرئيس.
  Future<void> setUserAdmin(String id, bool admin);

  /// الرئيس بس: حذف حساب نهائيًا. مينفعش على نفسه ولا على الرئيس.
  Future<void> deleteUser(String id);

  /// أحدث نسخة من تطبيق أندرويد والكمبيوتر (المفتاح: android | windows). القراءة للكل.
  Future<Map<String, AppRelease>> releases();

  /// الرئيس بس: حفظ أحدث نسخة. إما [file] (بيتخزّن على Supabase Storage) أو [url] (رابط مباشر https).
  /// لو الاتنين فاضيين بيتحدّث رقم الإصدار بس والرابط القديم بيفضل. أكواد الخطأ: type | size | link | empty | forbidden | unsupported
  Future<AppRelease> saveRelease({required String platform, required String version, String? url, UploadFile? file});

  /// بيرجّع الحالة: active أو pending (لازم تأكيد من الإيميل)
  Future<String> subscribe(Subscription s);
  Future<void> unsubscribe(String email);
  Future<Subscription?> mySubscription(String email);

  /// إشعارات الجهاز وهو مقفول: تسجيل/مسح توكن الجهاز (FCM)
  Future<void> registerPush({required String token, required String platform, required List<String> topics});
  Future<void> unregisterPush(String token);
}

class LocalBackend implements Backend {
  LocalBackend(this._p);
  final SharedPreferences _p;
  static const _actKey = 'manzour-extra-activities', _noticeKey = 'manzour-local-notices';

  @override
  bool get remote => false;

  List<Map<String, dynamic>> _readList(String key) {
    try {
      final s = _p.getString(key);
      if (s == null) return [];
      return (jsonDecode(s) as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
    } catch (_) {
      return [];
    }
  }

  @override
  Future<List<Notice>> notices() async => [...kNotices, ..._readList(_noticeKey).map(Notice.fromJson)];

  @override
  Stream<Notice> liveNotices() => const Stream<Notice>.empty();

  @override
  Future<List<Activity>> activities() async {
    final rows = _readList(_actKey);
    var changed = false;
    for (var i = 0; i < rows.length; i++) {
      // أنشطة اتضافت قبل ما الحذف يتعمل: بنديها id مرة واحدة
      if ((rows[i]['id'] ?? '').toString().isEmpty) {
        rows[i]['id'] = 'local-legacy-${DateTime.now().microsecondsSinceEpoch}-$i';
        changed = true;
      }
    }
    if (changed) await _p.setString(_actKey, jsonEncode(rows));
    return rows.map(Activity.fromJson).toList();
  }

  @override
  Future<Activity> publishActivity(Activity a) async {
    final saved = Activity(id: 'local-${DateTime.now().microsecondsSinceEpoch}', issue: a.issue, title: a.title, time: a.time, materials: a.materials, steps: a.steps, kind: a.kind, url: a.url);
    final acts = _readList(_actKey)..add(saved.toJson());
    await _p.setString(_actKey, jsonEncode(acts));
    final n = Notice(id: 'local-act-${DateTime.now().millisecondsSinceEpoch}', kind: NoticeKind.activity, title: 'نشاط جديد: ${a.title}', body: 'اتضاف نشاط جديد في العدد ${a.issue}.', at: DateTime.now(), route: '/activities', issue: a.issue);
    final ns = _readList(_noticeKey)..add(n.toJson());
    await _p.setString(_noticeKey, jsonEncode(ns));
    return saved;
  }

  @override
  Future<void> deleteActivity(Activity a) async {
    final id = a.id;
    if (id == null) throw const BackendException('builtin');
    final acts = _readList(_actKey)..removeWhere((e) => e['id'] == id);
    await _p.setString(_actKey, jsonEncode(acts));
    final ns = _readList(_noticeKey)..removeWhere((e) => e['kind'] == 'activity' && e['issue'] == a.issue && e['title'] == 'نشاط جديد: ${a.title}');
    await _p.setString(_noticeKey, jsonEncode(ns));
  }

  // رفع الملفات محتاج سيرفر: من غير Supabase مفيش مكان يتخزن فيه الـPDF
  @override
  Future<List<Issue>> issues() async => const [];

  @override
  Future<Issue> publishIssue(IssueUpload u) async => throw const BackendException('unsupported');

  @override
  Future<void> deleteIssue(Issue issue) async => throw const BackendException('unsupported');

  @override
  Future<void> updateIssue({required int n, required String title, required String date, UploadFile? pdf, UploadFile? cover}) async => throw const BackendException('unsupported');

  // المعتقدات برضو محتاجة سيرفر (الصور بتتخزّن في Storage)
  @override
  Future<List<Myth>> myths() async => const [];

  @override
  Future<Myth> saveMyth(Myth m, {UploadFile? newImage, bool removeImage = false}) async => throw const BackendException('unsupported');

  @override
  Future<Myth?> deleteMyth(Myth m) async => throw const BackendException('unsupported');

  // مصطلحات القاموس المضافة برضو محتاجة سيرفر (الصور بتتخزّن في Storage)
  @override
  Future<List<GlossaryTerm>> glossaryTerms() async => const [];

  @override
  Future<GlossaryTerm> saveGlossaryTerm(GlossaryTerm t, {UploadFile? newImage, bool removeImage = false}) async => throw const BackendException('unsupported');

  @override
  Future<void> deleteGlossaryTerm(GlossaryTerm t) async => throw const BackendException('unsupported');

  // الحسابات الحقيقية محتاجة سيرفر: في الوضع المحلي مفيش مستخدمين نديرهم
  @override
  Future<List<ManagedUser>> listUsers() async => throw const BackendException('unsupported');

  @override
  Future<void> setUserAdmin(String id, bool admin) async => throw const BackendException('unsupported');

  @override
  Future<void> deleteUser(String id) async => throw const BackendException('unsupported');

  // النسخ المرفوعة محتاجة سيرفر: محليًا بنفضل على الروابط اللي في config.dart
  @override
  Future<Map<String, AppRelease>> releases() async => const {};

  @override
  Future<AppRelease> saveRelease({required String platform, required String version, String? url, UploadFile? file}) async => throw const BackendException('unsupported');

  // من غير سيرفر مفيش إيميل بيتبعت: الاشتراك بيتسجّل على الجهاز بس (AppController بيحفظه)
  @override
  Future<String> subscribe(Subscription s) async => 'active';

  @override
  Future<void> unsubscribe(String email) async {}

  @override
  Future<Subscription?> mySubscription(String email) async => null;

  @override
  Future<void> registerPush({required String token, required String platform, required List<String> topics}) async {}

  @override
  Future<void> unregisterPush(String token) async {}
}
