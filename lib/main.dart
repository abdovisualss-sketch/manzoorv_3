import 'screens/stats_screen.dart';
import 'screens/surveys_screen.dart';
import 'services/analytics.dart';
import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show Supabase;

import 'app_state.dart';
import 'config.dart';
import 'screens/activities_screen.dart';
import 'screens/download_screen.dart';
import 'screens/home_screen.dart';
import 'screens/issues_screen.dart';
import 'screens/login_screen.dart';
import 'screens/myths_screen.dart';
import 'screens/notifications_screen.dart';
import 'screens/profile_screen.dart';
import 'screens/reader_screen.dart';
import 'screens/settings_screen.dart';
import 'screens/subscribed_screen.dart';
import 'screens/glossary_screen.dart';
import 'screens/users_screen.dart';
import 'screens/team_screen.dart';
import 'screens/why_screen.dart';
import 'services/backend.dart';
import 'services/push.dart';
import 'services/supabase_backend.dart';
import 'widgets/app_shell.dart';
import 'widgets/common.dart';
import 'widgets/splash_screen.dart';

/// حالة الربط بقاعدة البيانات، بتظهر في اسم التاب بالمتصفح
enum BackendLink { local, failed, online }

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();

  // من غير مفاتيح Supabase (lib/config.dart): كل حاجة محلية. معاها: حسابات وإشعارات واشتراك حقيقيين.
  AuthService auth = LocalAuthService(prefs);
  Backend backend = LocalBackend(prefs);
  var link = BackendLink.local; // محلي = مفيش مفاتيح في config.dart
  if (kBackendOn) {
    try {
      await Supabase.initialize(url: kSupabaseUrl, publishableKey: kSupabaseAnonKey);
      auth = SupabaseAuthService();
      backend = SupabaseBackend();
      link = BackendLink.online;
    } catch (e) {
      debugPrint('Supabase مش شغّال، هنكمّل محلي: $e');
      link = BackendLink.failed;
    }
  }

  await PushService.instance.init(); // Firebase لإشعارات الجهاز (لو متظبط)

  final controller = AppController(prefs, auth, backend);
  controller.onOpen = (route, issue) {
    final nav = controller.navKey.currentState;
    if (nav != null) openRoute(nav, route, issue: issue);
  };
  runApp(ManzourApp(controller: controller, link: link));
  unawaited(controller.refresh()); // إشعارات + أنشطة + استقبال لحظي
  unawaited(Analytics.track('open'));
  if (link == BackendLink.online) unawaited(_refreshSession(controller));
}

/// بيجدّد جلسة الدخول من السيرفر في كل تشغيل، عشان أي تغيير في صلاحيات الحساب
/// (زي role=admin اللي بيتحط بـ SQL) يوصل للتطبيق من غير تسجيل خروج ودخول.
Future<void> _refreshSession(AppController controller) async {
  try {
    final auth = Supabase.instance.client.auth;
    if (auth.currentSession == null) return;
    await auth.refreshSession().timeout(const Duration(seconds: 10));
    controller.refreshUser();
  } catch (e) {
    debugPrint('تجديد الجلسة فشل (مش مشكلة لو مفيش نت): $e');
  }
}

/// بيخلّي السحب بالماوس والتراك باد يشتغل على الويب والديسكتوب
class _AppScroll extends MaterialScrollBehavior {
  const _AppScroll();
  @override
  Set<PointerDeviceKind> get dragDevices => {PointerDeviceKind.touch, PointerDeviceKind.mouse, PointerDeviceKind.stylus, PointerDeviceKind.trackpad};
}

class ManzourApp extends StatelessWidget {
  const ManzourApp({super.key, required this.controller, this.link = BackendLink.local});
  final AppController controller;
  final BackendLink link;

  /// اسم التاب: بيقولك التطبيق متوصل بقاعدة البيانات ولا شغّال محلي
  String get _title => switch (link) {
        BackendLink.online => 'منظور | مجلة منظور عن الإعاقة - Manzour Magazine',
        BackendLink.failed => 'منظور ⚠ فشل الاتصال',
        BackendLink.local => 'منظور ○ محلي',
      };

  /// المسارات المعروفة (أي حاجة غيرها بتفتح الرئيسية، فالشريط بيعتبرها «/»)
  static const _known = {'/', '/login', '/read', '/why', '/myths', '/team', '/issues', '/activities', '/download', '/profile', '/settings', '/notifications', '/subscribed', '/users', '/glossary', '/stats', '/surveys'};

  Route<void> _route(RouteSettings s) {
    // الاسم ممكن يجي معاه باراميترات (من لينكات الإيميل): /subscribed?s=confirmed
    final uri = Uri.tryParse(s.name ?? '/') ?? Uri(path: '/');
    final Widget page;
    switch (uri.path) {
      case '/login':
        page = LoginScreen(next: s.arguments is String ? s.arguments as String : '/');
      case '/read':
        page = ReaderScreen(args: s.arguments is ReaderArgs ? s.arguments as ReaderArgs : const ReaderArgs());
      case '/why':
        page = const WhyScreen();
      case '/myths':
        page = const MythsScreen();
      case '/team':
        page = const TeamScreen();
      case '/issues':
        page = const IssuesScreen();
      case '/activities':
        page = const ActivitiesScreen();
      case '/download':
        page = const DownloadScreen();
      case '/profile':
        page = const ProfileScreen();
      case '/settings':
        page = const SettingsScreen();
      case '/notifications':
        page = const NotificationsScreen();
      case '/users':
        page = const UsersScreen();
      case '/stats':
        page = const StatsScreen();
      case '/surveys':
        page = const SurveysScreen();
      case '/glossary':
        page = GlossaryScreen(focus: s.arguments is String ? s.arguments as String : null);
      case '/subscribed':
        page = SubscribedScreen(status: uri.queryParameters['s'] ?? 'confirmed');
      default:
        page = const HomeScreen();
    }
    // انتقال ناعم بين الصفحات
    return PageRouteBuilder<void>(
      settings: s,
      transitionDuration: const Duration(milliseconds: 320),
      reverseTransitionDuration: const Duration(milliseconds: 200),
      // الصفحة بتتلفّ في AppShell (شريط التنقّل)، والـ Fade على المحتوى بس عشان الشريط يفضل ثابت
      pageBuilder: (_, a, __) => AppShell(
        path: _known.contains(uri.path) ? uri.path : '/',
        child: FadeTransition(opacity: a.drive(CurveTween(curve: Curves.easeOut)), child: page),
      ),
      transitionsBuilder: (_, __, ___, child) => child,
    );
  }

  @override
  Widget build(BuildContext context) {
    return AppScope(
      controller: controller,
      child: Builder(builder: (context) {
        final app = AppScope.of(context);
        final pal = app.pal;
        return MaterialApp(
          title: _title,
          debugShowCheckedModeBanner: false,
          locale: const Locale('ar'),
          supportedLocales: const [Locale('ar')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          scrollBehavior: const _AppScroll(),
          theme: ThemeData(
            useMaterial3: true,
            brightness: app.dark ? Brightness.dark : Brightness.light,
            fontFamily: 'Poppins',
            fontFamilyFallback: const ['Thmanyah'],
            scaffoldBackgroundColor: pal.bg,
            colorScheme: ColorScheme.fromSeed(seedColor: pal.g, brightness: app.dark ? Brightness.dark : Brightness.light),
          ),
          navigatorKey: app.navKey,
          initialRoute: '/',
          onGenerateRoute: _route,
          builder: (context, child) {
            final mq = MediaQuery.of(context);
            return MediaQuery(
              data: mq.copyWith(textScaler: TextScaler.linear(app.fontPct / 100)),
              child: RepaintBoundary(key: app.rootKey, child: SplashGate(child: child ?? const SizedBox.shrink())),
            );
          },
        );
      }),
    );
  }
}
