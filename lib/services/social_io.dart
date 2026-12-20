// تسجيل الدخول بجوجل / فيسبوك على الأندرويد والآيفون والكمبيوتر
import 'dart:io';

import 'package:flutter/foundation.dart' show debugPrint;
import 'package:google_sign_in/google_sign_in.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../config.dart';

HttpServer? _server;
bool _googleReady = false;

Future<void> startOAuth(OAuthProvider provider) async {
  final auth = Supabase.instance.client.auth;
  final mobile = Platform.isAndroid || Platform.isIOS;

  // جوجل على الموبايل: نافذة اختيار الحساب بتاعة الجهاز نفسها، والدخول جوه التطبيق من غير ما يفتح متصفح.
  // (محتاج kGoogleWebClientId في config.dart. لو فاضي بنكمّل بالمتصفح زي الأول.)
  if (mobile && provider == OAuthProvider.google && kGoogleWebClientId.isNotEmpty) {
    await _nativeGoogle(auth);
    return;
  }

  if (mobile) {
    // فيسبوك على الموبايل (وجوجل لو الإعداد فوق ما اتظبطش): بنفتح المتصفح، والجلسة بترجع بالـdeep link (manzour://login-callback)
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

/// جوجل الأصلي (Credential Manager على أندرويد): بيرجّع ID token، وSupabase بيفتح بيه جلسة.
/// لو الحساب جديد بيتعمل له حساب تلقائي، يعني «تسجيل حساب جديد» و«دخول» نفس الخطوة.
Future<void> _nativeGoogle(GoTrueClient auth) async {
  if (!_googleReady) {
    await GoogleSignIn.instance.initialize(
      serverClientId: kGoogleWebClientId, // لازم الـWeb client ID (مش بتاع أندرويد)
      clientId: Platform.isIOS && kGoogleIosClientId.isNotEmpty ? kGoogleIosClientId : null,
    );
    _googleReady = true;
  }

  final GoogleSignInAccount account;
  try {
    account = await GoogleSignIn.instance.authenticate();
  } on GoogleSignInException catch (e) {
    debugPrint('جوجل: ${e.code} ${e.description}');
    // المستخدم قفل النافذة: مش خطأ. (لو النافذة بتقفل لوحدها بعد اختيار الحساب، يبقى SHA-1 أو اسم الباكدج غلط في Google Cloud)
    if (e.code == GoogleSignInExceptionCode.canceled) return;
    rethrow;
  }

  final idToken = account.authentication.idToken;
  if (idToken == null) throw StateError('جوجل ما رجّعش ID token');

  // الـaccess token اختياري على أندرويد، ومطلوب على iOS. لو المستخدم رفضه مش بنوقف الدخول.
  String? accessToken;
  try {
    const scopes = ['email'];
    final authz = await account.authorizationClient.authorizationForScopes(scopes) ?? (Platform.isIOS ? await account.authorizationClient.authorizeScopes(scopes) : null);
    accessToken = authz?.accessToken;
  } catch (e) {
    debugPrint('جوجل: مفيش access token ($e)');
  }

  await auth.signInWithIdToken(provider: OAuthProvider.google, idToken: idToken, accessToken: accessToken);
}
