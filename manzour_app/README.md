# منظور — تطبيق Flutter

نفس موقع «منظور» (الرئيسية، ليه منظور؟، خدعولك فقالوا، الفريق، الأعداد، الأنشطة، القارئ، الحساب والإعدادات والإشعارات) في مشروع Flutter واحد يشتغل على الويب والموبايل والديسكتوب.

> **ربط قاعدة بيانات + إشعارات + اشتراك بالإيميل:** [DATABASE_SETUP.md](DATABASE_SETUP.md)

## التشغيل (أول مرة)
الفولدر ده فيه كود Dart والأصول (`lib/` و`assets/` و`pubspec.yaml`) من غير فولدرات المنصّات. عشان تولّدها:

```
cd manzour_app
flutter create . --project-name manzour_app --org com.manzour
flutter pub get
flutter run -d chrome        # أو أي جهاز
```

`flutter create .` مش بيمسح ملفاتك، بيضيف `android/` و`ios/` و`web/` وغيرهم بس.
بعدها: انسخ `assets/images/favicon.png` على `web/favicon.png` (وعلى `web/icons/` لو عايز أيقونة التطبيق).

## الصفحات
كل عنوان في الهيدر بقى صفحة لوحده (وعلى الويب كل صفحة ليها رابط مباشر، زي `/#/why`).

| الصفحة | المسار | الملف |
|---|---|---|
| الرئيسية | `/` | `lib/screens/home_screen.dart` |
| ليه منظور؟ | `/why` | `lib/screens/why_screen.dart` |
| خدعولك فقالوا | `/myths` | `lib/screens/myths_screen.dart` |
| الفريق | `/team` | `lib/screens/team_screen.dart` |
| الأعداد | `/issues` | `lib/screens/issues_screen.dart` |
| الأنشطة | `/activities` | `lib/screens/activities_screen.dart` |
| القارئ | `/read` | `lib/screens/reader_screen.dart` (بتقبل `ReaderArgs(issue:, page:)`) |
| تسجيل الدخول | `/login` | `lib/screens/login_screen.dart` + `lib/app_state.dart` |
| ملفي الشخصي | `/profile` | `lib/screens/profile_screen.dart` |
| الإعدادات | `/settings` | `lib/screens/settings_screen.dart` |
| الإشعارات | `/notifications` | `lib/screens/notifications_screen.dart` |
| تأكيد/إلغاء الاشتراك | `/subscribed?s=confirmed` | `lib/screens/subscribed_screen.dart` |

الألوان والخطوط في `lib/theme.dart` وعناصر الواجهة في `lib/widgets/`.

المحتوى كله (الأبواب، الخرافات، الفريق، الأعداد، الأنشطة) في `lib/data/content.dart`.

## الخطوط
Flutter مبيقرأش `woff2`، فالخطوط اتحوّلت لـ`ttf` وموجودة في `assets/fonts/`: العناوين **بانوراما**، المحتوى **ثمانية** (400/500/700/900)، والحروف والأرقام الإنجليزي **Poppins** (مقصوص على الحروف اللاتينية بس زي `unicode-range` في الموقع).
نسخة Light من ثمانية لسه ناقصة (الملف اللي اترفع كان اختصار ويندوز).

## صور الفريق
حط صور الأعضاء في `assets/images/team/` بالأسماء المكتوبة في `assets/images/team/README.txt`. لو الصورة مش موجودة بيظهر حرف أول الاسم.

## تنزيل العدد
`assets/downloads/manzour-issue-1.pdf`. على الويب بيتفتح في تبويب جديد، وعلى الموبايل/الديسكتوب بيتفتح بتطبيق الـPDF في الجهاز.

## إضافة عدد جديد
1. حط الـPDF في `assets/downloads/` وفي `kIssues` غيّر `out: true` وحط `cover` و`pdf`.
2. شغّل مرة واحدة:
   ```
   pip install pymupdf
   python tools/pdf_to_pages.py assets/downloads/manzour-issue-2.pdf 2
   ```
   الأداة بتطلّع صور الصفحات وبتطبعلك سطر لـ`pubspec.yaml` وكود تلصقه في `kPages`.

## الأنشطة
«أضف نشاط جديد» بيضيف النشاط على الجهاز فورًا (متخزّن محليًا)، وبيطلّعلك كود `Activity(...)` تلصقه في `kActivities` لو عايزه يبقى جزء من التطبيق نفسه.

## الحساب والإعدادات والإشعارات والاشتراك
- **من غير إعداد** (`LocalAuthService` + `LocalBackend`): الحسابات والإعدادات والاشتراك على الجهاز نفسه، فمفيش حساب بيتنقل بين جهازين، **ومفيش إيميل بيتبعت**. كلمة السر متخزّنة مشفّرة (PBKDF2 + salt) لكن ده مش بديل عن سيرفر.
- **الإشعارات**: الجرس في الهيدر بيعدّ الجديد، وصفحة `/notifications` فيها القائمة. من غير سيرفر بتيجي من `kNotices` في `lib/data/content.dart` (ضيف إشعار بـ`id` جديد مع كل نسخة).
- **الاشتراك بالإيميل**: فورم في الفوتر وفي الإعدادات (الإرسال من `contact@abdovisuals.com`، وعليه حدود طلبات). بيشتغل فعليًا بعد ربط قاعدة البيانات.
- **إشعارات الجهاز وهو مقفول** (Android وiOS والويب): زرار في الإعدادات، بتشتغل بعد ربط Firebase (`--dart-define=FIREBASE_*`) وفي `web/` ملف `firebase-messaging-sw.js` من مجلد `web_push/`.
- **للربط الحقيقي** مرّر `--dart-define=SUPABASE_URL=... --dart-define=SUPABASE_ANON_KEY=...` وكمّل من [DATABASE_SETUP.md](DATABASE_SETUP.md). `main.dart` بيختار الوضع لوحده.

## الحركة والإتاحة
- دخول الغلاف والعناوين بالتتابع، ظهور الأقسام والكروت عند التمرير، نبضة الكلمة المظلّلة، شريط متحرك، كروت بتتقلب، غلاف بيميل مع الماوس.
- دارك/لايت بدايرة بتتوسّع من الزرار (بتفتكر اختيارك، وأول مرة بتمشي مع إعداد الجهاز).
- أدوات الإتاحة تحت على الشمال: تكبير/تصغير الخط وتباين عالٍ (دايرة صغيرة بتتفتح على الشاشات الضيقة عشان ما تغطّيش المحتوى). كلها وإعدادات المظهر بتتحفظ على الجهاز.
- كل الحركة بتتقفل لوحدها لو الجهاز مظبوط على «تقليل الحركة».
- القارئ: أسهم الكيبورد، `+`/`-` للتكبير، `Home`/`End`، السحب بالإصبع (في العربي السحب لليمين = الصفحة التالية)، وتكملة من آخر صفحة وصلتلها للمسجّلين.
