// إشعارات الجهاز وهو مقفول (Firebase Cloud Messaging): Android وiOS والويب.
// كل الدوال آمنة: لو Firebase مش متظبط أو الجهاز مش مدعوم (ويندوز/لينكس) بترجّع حالة بدل ما التطبيق يقع.
import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

import '../config.dart';
import '../data/content.dart';

enum PushState { ok, denied, unavailable, error }

class PushResult {
  const PushResult(this.state, [this.token]);
  final PushState state;
  final String? token;
}

class PushService {
  PushService._();
  static final PushService instance = PushService._();

  bool _ready = false;

  /// FCM مدعوم على Android وiOS والويب. (ويندوز/لينكس/ماك: الإيميل بيغطّيهم)
  static bool get platformSupported => kIsWeb || defaultTargetPlatform == TargetPlatform.android || defaultTargetPlatform == TargetPlatform.iOS;

  bool get available => kPushOn && platformSupported && _ready;
  String get platformName => kIsWeb ? 'web' : (defaultTargetPlatform == TargetPlatform.iOS ? 'ios' : 'android');

  Future<void> init() async {
    if (!kPushOn || !platformSupported || _ready) return;
    try {
      if (Firebase.apps.isEmpty) {
        await Firebase.initializeApp(
          options: const FirebaseOptions(apiKey: kFirebaseApiKey, appId: kFirebaseAppId, messagingSenderId: kFirebaseSenderId, projectId: kFirebaseProjectId),
        );
      }
      _ready = true;
    } catch (e) {
      debugPrint('Firebase مش شغّال، إشعارات الجهاز هتتعطّل: $e');
    }
  }

  FirebaseMessaging get _fm => FirebaseMessaging.instance;

  /// بيطلب إذن الإشعارات ويرجّع توكن الجهاز
  Future<PushResult> enable() async {
    if (!available) return const PushResult(PushState.unavailable);
    try {
      final s = await _fm.requestPermission(alert: true, badge: true, sound: true);
      if (s.authorizationStatus == AuthorizationStatus.denied) return const PushResult(PushState.denied);
      final t = await _fm.getToken(vapidKey: kIsWeb && kFirebaseVapidKey.isNotEmpty ? kFirebaseVapidKey : null);
      return t == null ? const PushResult(PushState.error) : PushResult(PushState.ok, t);
    } catch (e) {
      debugPrint('تفعيل إشعارات الجهاز فشل: $e');
      return const PushResult(PushState.error);
    }
  }

  /// التوكن الحالي من غير ما يطلب إذن (لتحديث التسجيل عند فتح التطبيق)
  Future<String?> currentToken() async {
    if (!available) return null;
    try {
      return await _fm.getToken(vapidKey: kIsWeb && kFirebaseVapidKey.isNotEmpty ? kFirebaseVapidKey : null);
    } catch (_) {
      return null;
    }
  }

  Future<void> disable() async {
    if (!available) return;
    try {
      await _fm.deleteToken();
    } catch (_) {}
  }

  Stream<String> get onTokenRefresh => _fm.onTokenRefresh;
  Stream<RemoteMessage> get onMessage => FirebaseMessaging.onMessage; // والتطبيق مفتوح
  Stream<RemoteMessage> get onOpened => FirebaseMessaging.onMessageOpenedApp; // ضغطت على الإشعار والتطبيق في الخلفية
  Future<RemoteMessage?> initialMessage() => _fm.getInitialMessage(); // ضغطت على الإشعار والتطبيق كان مقفول

  /// بيحوّل رسالة FCM لإشعار جوه التطبيق (نفس الـid بتاع صف قاعدة البيانات، فمفيش تكرار)
  static Notice toNotice(RemoteMessage m) {
    final d = m.data;
    return Notice(
      id: d['notice_id'] ?? m.messageId ?? DateTime.now().millisecondsSinceEpoch.toString(),
      kind: noticeKindFrom(d['kind']),
      title: m.notification?.title ?? '',
      body: m.notification?.body ?? '',
      at: DateTime.now(),
      route: d['route'],
      issue: int.tryParse(d['issue'] ?? ''),
    );
  }

  static String? routeOf(RemoteMessage m) => m.data['route'];
  static int? issueOf(RemoteMessage m) => int.tryParse(m.data['issue'] ?? '');
}
