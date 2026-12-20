# تسجيل الدخول بجوجل جوه التطبيق (من غير متصفح)

بعد الإعداد ده، زرار «المتابعة بحساب جوجل» على أندرويد وآيفون بيفتح نافذة اختيار حساب جوجل بتاعة الجهاز نفسها،
والدخول (أو إنشاء الحساب لأول مرة) بيتم جوه التطبيق. من غير الإعداد ده التطبيق بيفضل شغّال زي الأول بالمتصفح.

## ١) المكتبة
```
flutter pub add google_sign_in
```
لو `flutter run` اشتكى من `minSdk`، ارفعه في `android/app/build.gradle` (أو `build.gradle.kts`) لـ 23.

## ٢) Google Cloud Console ← APIs & Services ← Credentials
- **Web client** (موجود عندك أصلًا لأنك مفعّل جوجل في Supabase): انسخ الـ**Client ID** بتاعه.
- اعمل **OAuth client ID** جديد من نوع **Android**:
  - **Package name**: نفس `applicationId` في `android/app/build.gradle`.
  - **SHA-1**: لكل بصمة توقيع هتبني بيها (debug للتجربة، وrelease للنسخة النهائية، وبصمة Play App Signing لو هترفع على Google Play).
    للـdebug: `cd android && ./gradlew signingReport` وخد SHA1 من variant اسمه debug.
    أو: `keytool -list -v -keystore ~/.android/debug.keystore -alias androiddebugkey -storepass android -keypass android`
- (آيفون بس) اعمل **iOS client** وحط الـBundle ID، وأضف الـREVERSED_CLIENT_ID في Info.plist (CFBundleURLTypes).

## ٣) Supabase ← Authentication ← Providers ← Google
- **Client IDs**: الـWeb client ID **الأول**، وبعده (اختياري) Android وiOS مفصولين بفاصلة.
- (آيفون بس) فعّل **Skip nonce check**.

## ٤) config.dart
الصق الـWeb client ID في `_defaultGoogleWebClientId` (أو مرّره `--dart-define=GOOGLE_WEB_CLIENT_ID=...`).
للآيفون: `GOOGLE_IOS_CLIENT_ID`.

## ٥) التجربة
- على الـemulator لازم يكون **Google Play** (صورة فيها Play Store) ومسجّل فيه حساب جوجل.
- لو النافذة بتقفل لوحدها بعد ما تختار الحساب ومفيش دخول: غالبًا **SHA-1 أو اسم الباكدج** غلط في الـAndroid client، أو الـserverClientId مش Web client.
- `[28444] Developer console is not set up correctly`: الـserverClientId مش Web application client.
- `serverClientId must be provided`: `kGoogleWebClientId` فاضي.
- الرسائل التفصيلية بتطلع في الـconsole (debugPrint) وانت شغّال `flutter run`.

## ملاحظات
- **ويندوز:** جوجل مبيسمحش بتسجيل الدخول جوه نافذة مدمجة في التطبيق، فهناك لازم المتصفح. التسجيل بالإيميل وكلمة السر جوه التطبيق دايمًا.
- **فيسبوك على الموبايل:** لسه بيفتح المتصفح (Supabase بيحتاج تسجيل فيسبوك ويب على أندرويد حتى مع الـSDK).
