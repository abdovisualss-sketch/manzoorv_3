// تسجيل الدخول بجوجل / فيسبوك على الموقع: الصفحة بتروح للمزوّد وترجع
import 'package:supabase_flutter/supabase_flutter.dart';

Future<void> startOAuth(OAuthProvider provider) => Supabase.instance.client.auth.signInWithOAuth(provider, redirectTo: Uri.base.origin);
