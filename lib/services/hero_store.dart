// محتوى غلاف الصفحة الرئيسية (الـ Hero) القابل للتعديل من الأدمن.
// - أونلاين: بيتقرأ ويتكتب في جدول site_content (key = home_hero) والصورة في bucket اسمه cover
// - محلي (من غير مفاتيح Supabase): بيتحفظ في SharedPreferences
import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show Supabase, FileOptions;

import '../config.dart';

class HeroContent {
  const HeroContent({required this.badge, required this.title, required this.subtitle, this.coverUrl = ''});

  /// الشارة اللي فوق العنوان
  final String badge;

  /// العنوان. الجزء اللي بين نجمتين بياخد اللون المميّز: الاختلاف *لا يعني* العجز.
  final String title;

  /// الفقرة الوصفية
  final String subtitle;

  /// رابط صورة الغلاف. فاضي = صورة المجلة الأصلية (assets/images/cover.jpg)
  final String coverUrl;

  static const defaults = HeroContent(
    badge: 'العدد الأول',
    title: 'الاختلاف *لا يعني* العجز.',
    subtitle: '«منظور» مجلة بتغيّر نظرة المجتمع للإعاقة: من الشفقة للفهم، ومن الحكم على الشخص للنظر في البيئة اللي حواليه.',
  );

  /// أي حقل فاضي بيرجع لقيمته الافتراضية
  factory HeroContent.fromJson(Map<String, dynamic> j) {
    String s(String k, String d) {
      final v = j[k];
      return v is String && v.trim().isNotEmpty ? v.trim() : d;
    }

    final cover = j['cover_url'];
    return HeroContent(
      badge: s('badge', defaults.badge).replaceAll(' · نوفمبر ٢٠٢٦', ''), // لو الشارة القديمة محفوظة
      title: s('title', defaults.title),
      subtitle: s('subtitle', defaults.subtitle),
      coverUrl: cover is String ? cover.trim() : '',
    );
  }

  Map<String, dynamic> toJson() => {'badge': badge, 'title': title, 'subtitle': subtitle, 'cover_url': coverUrl};
}

class HeroStore {
  HeroStore._();
  static final instance = HeroStore._();

  static const _table = 'site_content';
  static const _key = 'home_hero';
  static const _bucket = 'cover';
  static const _prefsKey = 'site_content.home_hero';

  /// المحتوى الحالي (الـ Hero بيسمع عليه ويتحدّث لوحده)
  final content = ValueNotifier<HeroContent>(HeroContent.defaults);

  /// هل المستخدم الحالي أدمن؟ (بيحدّد ظهور زر التعديل)
  final admin = ValueNotifier<bool>(false);

  StreamSubscription<dynamic>? _authSub;

  /// الأدمن = مستخدم Supabase عنده role = admin في الـ app_metadata.
  /// لو عندك نظام أدمن تاني (عمود في profiles مثلاً) غيّر الدالة دي بس.
  void _syncAdmin() {
    bool v;
    if (!kBackendOn) {
      v = kDebugMode; // محلي: الزر بيظهر في وضع التطوير بس عشان تجرّب
    } else {
      try {
        v = Supabase.instance.client.auth.currentUser?.appMetadata['role'] == 'admin';
      } catch (_) {
        v = false;
      }
    }
    if (admin.value != v) admin.value = v;
  }

  void _watchAuth() {
    _syncAdmin();
    if (!kBackendOn || _authSub != null) return;
    try {
      _authSub = Supabase.instance.client.auth.onAuthStateChange.listen((_) => _syncAdmin());
    } catch (_) {}
  }

  /// بيعرض النسخة المحفوظة في الجهاز فورًا، وبعدين بيجيب الأحدث من قاعدة البيانات
  Future<void> load() async {
    _watchAuth();
    final prefs = await SharedPreferences.getInstance();
    final cached = prefs.getString(_prefsKey);
    if (cached != null) {
      try {
        content.value = HeroContent.fromJson(jsonDecode(cached) as Map<String, dynamic>);
      } catch (_) {}
    }
    if (!kBackendOn) return;
    try {
      final row = await Supabase.instance.client.from(_table).select('data').eq('key', _key).maybeSingle();
      final data = row?['data'];
      if (data is Map<String, dynamic>) {
        final c = HeroContent.fromJson(data);
        content.value = c;
        await prefs.setString(_prefsKey, jsonEncode(c.toJson()));
      }
    } catch (e) {
      debugPrint('تعذّر تحميل محتوى الغلاف: $e');
    }
  }

  /// بيرمي استثناء لو الحفظ فشل (مثلًا المستخدم مش أدمن)
  Future<void> save(HeroContent c) async {
    final clean = HeroContent.fromJson(c.toJson()); // الفاضي يرجع للافتراضي
    if (kBackendOn) {
      await Supabase.instance.client.from(_table).upsert({
        'key': _key,
        'data': clean.toJson(),
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      });
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefsKey, jsonEncode(clean.toJson()));
    content.value = clean;
  }

  /// بيرفع صورة الغلاف ويرجّع رابطها العام
  Future<String> uploadCover(Uint8List bytes, String ext) async {
    if (!kBackendOn) {
      throw UnsupportedError('رفع الصورة محتاج اتصال بـ Supabase. في الوضع المحلي الصق رابط صورة.');
    }
    var e = ext.toLowerCase().replaceAll('.', '');
    if (e.isEmpty) e = 'jpg';
    final type = switch (e) { 'png' => 'image/png', 'webp' => 'image/webp', _ => 'image/jpeg' };
    final path = 'covers/cover_${DateTime.now().millisecondsSinceEpoch}.$e'; // اسم فريد = مفيش كاش قديم
    final storage = Supabase.instance.client.storage.from(_bucket);
    await storage.uploadBinary(path, bytes, fileOptions: FileOptions(contentType: type));
    return storage.getPublicUrl(path);
  }
}