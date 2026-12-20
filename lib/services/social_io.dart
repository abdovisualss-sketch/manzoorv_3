// تسجيل الدخول بجوجل / فيسبوك على الأندرويد والآيفون والكمبيوتر
import 'dart:io';

import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../config.dart';

HttpServer? _server;

Future<void> startOAuth(OAuthProvider provider) async {
  final auth = Supabase.instance.client.auth;
  if (Platform.isAndroid || Platform.isIOS) {
    // الموبايل: بنفتح المتصفح، والجلسة بترجع للتطبيق عن طريق الـdeep link (manzour://login-callback)
    await auth.signInWithOAuth(provider, redirectTo: kMobileRedirect, authScreenLaunchMode: LaunchMode.externalApplication);
    return;
  }
  // الكمبيوتر: بنستقبل الرد على سيرفر محلي صغير ونبدّل الكود بجلسة
  await _server?.close(force: true);
  final server = _server = await HttpServer.bind(InternetAddress.loopbackIPv4, kDesktopRedirectPort);
  try {
    final res = await auth.getOAuthSignInUrl(provider: provider, redirectTo: 'http://localhost:$kDesktopRedirectPort/auth');
    await launchUrl(Uri.parse('${res.url}'), mode: LaunchMode.externalApplication);
    await for (final req in server.timeout(const Duration(minutes: 3))) {
      // المتصفح ساعات بيطلب favicon وحاجات تانية: نتجاهلها ونستنى رد الدخول الحقيقي
      if (req.uri.path != '/auth') {
        req.response.statusCode = HttpStatus.notFound;
        await req.response.close();
        continue;
      }
      final code = req.uri.queryParameters['code'];
      final failed = req.uri.queryParameters['error'] != null;
      req.response
        ..headers.contentType = ContentType.html
        ..write('<meta charset="utf-8"><h2 dir="rtl" style="text-align:center;font-family:sans-serif;margin-top:20vh">${code != null ? 'تمام، ارجع للتطبيق.' : 'ماتمش تسجيل الدخول.'}</h2>');
      await req.response.close();
      if (code != null) await auth.exchangeCodeForSession(code);
      if (code != null || failed) break;
    }
  } finally {
    await server.close(force: true);
  }
}
