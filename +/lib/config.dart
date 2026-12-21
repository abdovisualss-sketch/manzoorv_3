// إعدادات الربط بقاعدة البيانات.
// سيبهم فاضيين = التطبيق بيشتغل محلي من غير سيرفر (الحسابات والاشتراك على الجهاز بس).
// للربط الحقيقي مرّرهم وقت التشغيل من غير ما تكتبهم في الكود:
//   flutter run -d chrome --dart-define=SUPABASE_URL=https://xxxx.supabase.co --dart-define=SUPABASE_ANON_KEY=eyJ...
//   flutter build web      --dart-define=SUPABASE_URL=... --dart-define=SUPABASE_ANON_KEY=...
// الـanon key معمول يتحط في تطبيق العميل، والحماية الحقيقية بتيجي من سياسات RLS في backend/schema.sql.
// ممنوع تحط الـservice_role key هنا أبدًا.
//
// ⬇ أسهل طريقة: الصق قيمتين مرة واحدة هنا، فيشتغل الـemulator وبناء الويب من غير أي --dart-define.
//   Supabase Dashboard ← Project Settings ← API: «Project URL» و«Publishable key» (أو الـanon key القديم).
//   الاتنين معمولين يتحطوا في تطبيق العميل. ممنوع تحط هنا service_role / secret key.
//   لو مرّرت --dart-define، القيمة اللي بتمرّرها هي اللي بتتاخد بدل دي.
const _defaultSupabaseUrl = 'https://ayewbtwogtqqimycupon.supabase.co';
const _defaultSupabaseKey = 'sb_publishable_wfW8rkGvNdlNEQnl8I9hlA_ulbrkMtp';
const kSupabaseUrl = String.fromEnvironment('SUPABASE_URL', defaultValue: _defaultSupabaseUrl);
const kSupabaseAnonKey = String.fromEnvironment('SUPABASE_ANON_KEY', defaultValue: _defaultSupabaseKey);
const kBackendOn = kSupabaseUrl != '' && kSupabaseAnonKey != '';

// ---------- إشعارات الجهاز وهو مقفول (Firebase Cloud Messaging) ----------
// دي مفاتيح مشروع Firebase (مش أسرار). من Firebase Console → Project settings → Your apps.
// لكل منصة (Android / iOS / Web) الـAPP_ID بيختلف، فمرّر اللي يخص المنصة اللي بتبنيها:
//   --dart-define=FIREBASE_API_KEY=... --dart-define=FIREBASE_APP_ID=... \
//   --dart-define=FIREBASE_SENDER_ID=... --dart-define=FIREBASE_PROJECT_ID=... \
//   --dart-define=FIREBASE_VAPID_KEY=...   (للويب بس: Cloud Messaging → Web Push certificates)
// لازم SUPABASE_* يكونوا متمرّرين كمان (التوكنات بتتسجّل في قاعدة البيانات).
const kFirebaseApiKey = String.fromEnvironment('FIREBASE_API_KEY', defaultValue: '');
const kFirebaseAppId = String.fromEnvironment('FIREBASE_APP_ID', defaultValue: '');
const kFirebaseSenderId = String.fromEnvironment('FIREBASE_SENDER_ID', defaultValue: '');
const kFirebaseProjectId = String.fromEnvironment('FIREBASE_PROJECT_ID', defaultValue: '');
const kFirebaseVapidKey = String.fromEnvironment('FIREBASE_VAPID_KEY', defaultValue: '');
const kPushOn = kBackendOn && kFirebaseApiKey != '' && kFirebaseAppId != '' && kFirebaseSenderId != '' && kFirebaseProjectId != '';

// ---------- روابط تنزيل التطبيق (صفحة «حمّل التطبيق» /download) ----------
// الكود ده بيتبني موقع وتطبيق أندرويد وتطبيق ويندوز، والصفحة بتعرض لكل نسخة الخيارات اللي تهمّها بس:
//   الموقع ← أندرويد + ويندوز  |  تطبيق أندرويد ← الموقع + ويندوز  |  تطبيق ويندوز ← الموقع + أندرويد
// ارفع ملف الـAPK وملف مثبّت ويندوز (Manzour-Setup.exe) في أي مكان يدّيك رابط تنزيل مباشر
// (GitHub Releases أو Supabase Storage أو استضافتك) والصق الروابط هنا (لازم تبدأ بـ https://).
// الأزرار دايمًا «تنزيل». أي رابط تسيبه فاضي: الزرار بينزّل الملف الوهمي اللي في web/downloads/
// (بيتقدّم من نفس الموقع على /downloads/اسم-الملف). لما الملف الحقيقي يجهز: استبدل الملف الوهمي بنفس الاسم،
// أو الصق رابط مباشر هنا، أو مرّرهم وقت البناء:
//   --dart-define=APK_URL=https://... --dart-define=WINDOWS_URL=https://... --dart-define=WEB_URL=https://...
// WEB_URL = عنوان الموقع بعد النشر (بيستخدمه زرار «افتح الموقع»، وبيتبني عليه رابط الملفات الوهمية في تطبيقات أندرويد وويندوز).
const _defaultApkUrl = '';
const _defaultWindowsUrl = '';
const _defaultWebUrl = '';
const kApkUrl = String.fromEnvironment('APK_URL', defaultValue: _defaultApkUrl);
const kWindowsUrl = String.fromEnvironment('WINDOWS_URL', defaultValue: _defaultWindowsUrl);
const kWebUrl = String.fromEnvironment('WEB_URL', defaultValue: _defaultWebUrl);

// أسماء الملفات اللي جوه web/downloads/ (لو غيّرت اسم ملف هناك، غيّره هنا كمان).
const kApkFile = 'Manzour.apk';
const kWindowsFile = 'Manzour-Setup.exe';

// ---------- تسجيل الدخول بجوجل وفيسبوك (Supabase OAuth) ----------
// لازم تفعّل المزوّدين في Supabase Dashboard ← Authentication ← Providers (جوجل وفيسبوك)،
// وتضيف الروابط دي في Authentication ← URL Configuration ← Redirect URLs (الشرح كامل في SOCIAL_LOGIN_SETUP.md):
//   الموبايل:  manzour://login-callback            (لازم نفس الـscheme يتسجّل في AndroidManifest.xml و Info.plist)
//   الويندوز:  http://localhost:54322/auth          (التطبيق بيفتح سيرفر محلي صغير على البورت ده يستقبل رد جوجل/فيسبوك)
//   الويب:     عنوان موقعك نفسه (مثلًا https://manzour.online) + http://localhost:* وقت التجربة
const kMobileRedirect = 'manzour://login-callback';

// ---------- جوجل جوه التطبيق من غير متصفح (أندرويد وآيفون) ----------
// بدل ما الزرار يفتح Chrome، بتظهر نافذة اختيار حساب جوجل بتاعة الجهاز نفسها، والدخول بيتم جوه التطبيق.
// الصق هنا الـWeb client ID (نفس اللي حاطه في Supabase ← Authentication ← Providers ← Google ← Client ID).
// فاضي = الزرار بيرجع يفتح المتصفح زي الأول (فمفيش حاجة بتتكسر قبل ما تظبط الإعداد).
// الخطوات كاملة في backend/GOOGLE_IN_APP_LOGIN.md. ملحوظة: Client ID مش سر، بيتحط في التطبيق عادي.
const _defaultGoogleWebClientId = '';
const kGoogleWebClientId = String.fromEnvironment('GOOGLE_WEB_CLIENT_ID', defaultValue: _defaultGoogleWebClientId);
const kGoogleIosClientId = String.fromEnvironment('GOOGLE_IOS_CLIENT_ID', defaultValue: ''); // للآيفون بس
const kDesktopRedirectPort = 54322;
