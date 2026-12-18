# ربط «منظور» بقاعدة بيانات (Supabase) + إشعارات + اشتراك بالإيميل + إشعارات وهو مقفول

التطبيق بيشتغل بطريقتين من نفس الكود:

| الوضع | امتى | بيعمل إيه |
|---|---|---|
| **محلي** (الافتراضي) | من غير أي إعداد | حسابات وإعدادات واشتراك على الجهاز بس. الإشعارات من `kNotices` في `lib/data/content.dart`. **مفيش إيميل ولا إشعار جهاز بيتبعت.** |
| **متوصّل بقاعدة بيانات** | لما تمرّر `SUPABASE_URL` و`SUPABASE_ANON_KEY` | حسابات حقيقية، إشعارات لحظية، أنشطة من الداتابيز، وإيميل للمشتركين. |
| **+ إشعارات الجهاز** | لما تمرّر كمان مفاتيح `FIREBASE_*` | إشعار على الجهاز حتى والموقع/التطبيق مقفول (Android وiOS والويب). |

اخترنا **Supabase** (Postgres + حسابات + Realtime + Edge Functions) و**Firebase Cloud Messaging** للإشعارات وهو مقفول. كل الاتصال في `lib/services/` (`backend.dart` الواجهة، `supabase_backend.dart` التنفيذ، `push.dart` الإشعارات).

> ⚠ الكود ده اتكتب واتراجع لكن **ما اتجرّبش على مشروع Supabase/Firebase حقيقي ولا اتبنى بـFlutter** في بيئة الكتابة. جرّبه بالترتيب اللي تحت خطوة خطوة، وأي خطأ هيظهر بسرعة.

**الإيميل المستخدم للإرسال:** `contact@abdovisuals.com` (متظبط كقيمة افتراضية لـ`MAIL_FROM` و`reply_to`).

---

## الخطوات

### ١) اعمل مشروع Supabase
1. سجّل على [supabase.com](https://supabase.com) واعمل **New project**.
2. من **Project Settings → API** خد: **Project URL** و**anon public key** (الاتنين آمنين يتحطوا في التطبيق). **ممنوع** تحط `service_role key` في التطبيق أبدًا.

### ٢) اعمل الجداول والسياسات
افتح **SQL Editor** والصق محتوى [`backend/schema.sql`](backend/schema.sql) كله واضغط **Run**. بيعمل:
- `notices` (الإشعارات) و`activities` (الأنشطة) و`subscribers` (مشتركين الإيميل) و`push_tokens` (أجهزة إشعارات الجهاز).
- `rate_events` + دالة `rate_check` (حدود الطلبات).
- سياسات RLS: الكل يقرأ الإشعارات والأنشطة، **المشرف بس** ينشر، والباقي (المشتركين والأجهزة) من الـEdge Functions بس.
- trigger: لما يتضاف نشاط بيتعمله إشعار لوحده. وتفعيل Realtime على `notices`.

### ٣) خلّي حسابك مشرف
اعمل حساب من التطبيق، وبعدين من SQL Editor:
```sql
update auth.users
   set raw_app_meta_data = coalesce(raw_app_meta_data, '{}'::jsonb) || '{"role":"admin"}'
 where email = 'contact@abdovisuals.com';   -- أو أي إيميل حسابك
```
اعمل تسجيل خروج ودخول من التطبيق. وقتها فورم «أضف نشاط جديد» بيظهر ليك إنت بس.

### ٤) شغّل التطبيق متوصّل
```bash
flutter pub get
flutter run -d chrome \
  --dart-define=SUPABASE_URL=https://xxxx.supabase.co \
  --dart-define=SUPABASE_ANON_KEY=eyJ...
```
نفس الـ`--dart-define` في `flutter build web` وأي build تاني. من غيرهم التطبيق بيرجع للوضع المحلي لوحده.

**إعدادات الحسابات (Authentication):**
- **Providers → Email**: مفعّل. لو «Confirm email» شغّال، التطبيق بيقول للمستخدم يأكّد الإيميل قبل أول دخول (الأأمن).
- **URL Configuration**: حط الـSite URL بتاعك (بيتستخدم في لينك «نسيت كلمة السر»).

### ٥) الإيميل (Edge Functions + Resend)

#### أ) فعّل الإرسال من `contact@abdovisuals.com`
Resend (وأغلب المزوّدين) مش بيبعت لحد غير صاحب الحساب إلا لو **الدومين متأكّد**:
1. في Resend: **Domains → Add Domain** → اكتب `abdovisuals.com`.
2. هيديك سجلات DNS (SPF و DKIM، وممكن DMARC). ضيفها عند الشركة اللي مسجّل عندها الدومين بالظبط زي ما هي مكتوبة.
3. دوس **Verify** واستنى لحد ما الدومين يبقى Verified (ممكن ياخد من دقايق لساعات).
4. اعمل **API Key** من Resend وخليه عندك للخطوة الجاية.

> لو الصندوق `contact@abdovisuals.com` نفسه شغّال على مزوّد تاني (Google Workspace / Zoho...) فسجلات الإرسال بتتضاف جنب سجلات الاستقبال، ومتمسحش اللي موجود. راجع حدود الخطة المجانية عند المزوّد قبل الاعتماد عليها.

#### ب) انشر الدوال
محتاج **Supabase CLI**:
```bash
npm i -g supabase            # أو أي طريقة تثبيت من وثائق Supabase
supabase login
supabase link --project-ref <PROJECT_REF>

# انسخ backend/supabase/functions جوه مجلد supabase/ في مشروعك، وبعدين:
supabase functions deploy subscribe
supabase functions deploy push-register
supabase functions deploy confirm     --no-verify-jwt
supabase functions deploy unsubscribe --no-verify-jwt
supabase functions deploy notify      --no-verify-jwt

# الأسرار (SUPABASE_URL و SUPABASE_SERVICE_ROLE_KEY بيتضافوا لوحدهم)
supabase secrets set \
  RESEND_API_KEY=re_xxx \
  MAIL_FROM="منظور <contact@abdovisuals.com>" \
  MAIL_REPLY_TO=contact@abdovisuals.com \
  SITE_URL=https://your-site.com \
  WEBHOOK_SECRET=<نص عشوائي طويل>
```
- `SITE_URL` عنوان الموقع بتاعك (من غير `/` في الآخر). لينكات التأكيد والإلغاء بتوديّ المستخدم لصفحة `/#/subscribed`.
- `WEBHOOK_SECRET` اعمله بأي مولّد نصوص عشوائية، وهتحطه في الخطوة الجاية.

### ٦) وصّل إشعارات الداتابيز بالإيميل والجهاز (Database Webhook)
من **Dashboard → Database → Webhooks → Create a new hook**:
- **Table**: `notices` — **Events**: `Insert`
- **Type**: Supabase Edge Functions → الدالة `notify`
- **HTTP Headers**: أضف `x-webhook-secret` = نفس قيمة `WEBHOOK_SECRET`.

كده أي صف يتضاف في `notices` بيحصل بسببه: **إشعار لحظي جوه التطبيق** + **إيميل** لكل مشترك مفعّل مختار النوع ده + **إشعار جهاز** لكل جهاز مسجّل (الخطوة ٨). والدالة بتحجز كل إشعار بـ`notified_at`، فلو الـwebhook اتبعت مرتين مش هيتبعت إيميل مرتين.

---

## حدود الطلبات (اخترتها أنا، وتقدر تغيّرها)

الحدود بتتطبّق في الـEdge Functions وبتتخزّن في `rate_events` (الـIP والإيميل متخزّنين كـhash مش كقيمة حقيقية). لو حد عدّى الحد بياخد `429` والتطبيق بيعرض «طلبات كتير، استنى شوية».

| إيه | الحد | ليه |
|---|---|---|
| طلبات الاشتراك لكل IP | **٥ كل ١٠ دقايق** | يمنع تجربة إيميلات كتير من نفس المكان |
| طلبات إلغاء الاشتراك لكل IP | **١٠ كل ١٠ دقايق** | |
| إيميل التأكيد لنفس العنوان | **واحد كل دقيقة، و٣ كل ٢٤ ساعة** | يمنع إغراق صندوق شخص بإيميلات |
| إجمالي إيميلات التأكيد على الموقع | **٢٠٠ كل ٢٤ ساعة** (سر `MAX_CONFIRM_PER_DAY`) | يحمي حصة الإرسال عند المزوّد من الاستنزاف |
| تسجيل جهاز للإشعارات لكل IP | **٢٠ كل ١٠ دقايق** | |
| مهلة في التطبيق نفسه بين محاولات الاشتراك | **١٥ ثانية** | |
| نفس الإشعار | **يتبعت مرة واحدة بس** | حماية من تكرار الـwebhook |

لتغيير رقم: افتح الدالة (`subscribe/index.ts` أو `push-register/index.ts`) وعدّل الرقم في سطر `limit(...)`، أو لرقم الموقع الكلي اعمل `supabase secrets set MAX_CONFIRM_PER_DAY=500`. ارفع الرقم الكلي بس لو خطة المزوّد بتسمح.

لو الموقع اتفتح لجمهور كبير: أضف كمان captcha (مثلًا Cloudflare Turnstile) قدّام دالة `subscribe`.

---

### ٧) الإشعارات وهو مقفول: جهّز Firebase
1. من [console.firebase.google.com](https://console.firebase.google.com) اعمل مشروع (أو استخدم موجود) وضيف تطبيقات **Web** و/أو **Android** و/أو **iOS** حسب اللي هتنشره.
2. من **Project settings → General** خد لكل تطبيق: `apiKey` و`appId` و`messagingSenderId` و`projectId`.
3. **الويب بس**: **Project settings → Cloud Messaging → Web Push certificates → Generate key pair**، والمفتاح العام ده هو `FIREBASE_VAPID_KEY`.
4. **iOS بس**: ارفع **APNs Authentication Key** (ملف `.p8` من حسابك في Apple Developer) في **Project settings → Cloud Messaging → Apple app configuration**.
5. **مفتاح الخادم**: **Project settings → Service accounts → Generate new private key** هينزّل ملف JSON. ده سر: متحطوش في التطبيق ولا في Git. ارفعه كسر لـSupabase:
   ```bash
   supabase secrets set FCM_SERVICE_ACCOUNT="$(jq -c . firebase-service-account.json)"
   ```
   وتأكد إن **Firebase Cloud Messaging API (V1)** متفعّلة للمشروع.

### ٨) شغّل التطبيق بمفاتيح Firebase
```bash
flutter run -d chrome \
  --dart-define=SUPABASE_URL=https://xxxx.supabase.co \
  --dart-define=SUPABASE_ANON_KEY=eyJ... \
  --dart-define=FIREBASE_API_KEY=... \
  --dart-define=FIREBASE_APP_ID=... \
  --dart-define=FIREBASE_SENDER_ID=... \
  --dart-define=FIREBASE_PROJECT_ID=... \
  --dart-define=FIREBASE_VAPID_KEY=...
```
`FIREBASE_VAPID_KEY` للويب بس.
الـ`appId` بيختلف لكل منصة (Android / iOS / Web)، فمرّر اللي يخص اللي بتبنيه. المستخدم بعد كده يفتح **الإعدادات → إشعارات الجهاز وهو مقفول** ويوافق على الإذن، والجهاز بيتسجّل في `push_tokens` وبيحترم الأنواع اللي اختارها.

**إعداد كل منصة (بعد `flutter create .`):**
- **الويب**: انسخ `web_push/firebase-messaging-sw.js` إلى `web/firebase-messaging-sw.js` وحط قيم تطبيق الويب جواه (الـservice worker مش بيقرأ `--dart-define`). لازم الموقع على **HTTPS** (أو `localhost` للتجربة). لو التوكن مطلعش، راجع وثائق FlutterFire عن تحميل الـservice worker في نسختك من Flutter.
- **Android**: ضيف في `android/app/src/main/AndroidManifest.xml` السطر `<uses-permission android:name="android.permission.POST_NOTIFICATIONS"/>` (مطلوب من Android 13).
- **iOS**: في Xcode فعّل **Push Notifications** و**Background Modes → Remote notifications**، وجرّب على جهاز حقيقي (المحاكي مش بيستقبل Push). ولو بتستخدم الويب على iPhone: الإشعارات شغّالة بس للموقع المضاف على الشاشة الرئيسية (PWA).
- **ويندوز/لينكس (تطبيق ديسكتوب)**: FCM مش مدعوم هناك، والزرار بيظهر معطّل ومكتوب جنبه السبب. الإيميل بيغطّيهم.

---

## إزاي تنشر حاجة جديدة؟

| عايز تنشر | اعمل إيه |
|---|---|
| **عدد جديد** | حط الـPDF والصفحات في `assets/` زي ما في الـREADME وانشر نسخة جديدة، وبعدها من SQL Editor: `insert into notices (kind,title,body,route,issue) values ('issue','العدد الثاني نزل','اقرأه جوه الموقع','/read',2);` |
| **نشاط جديد** | سجّل دخول بحساب المشرف وافتح صفحة الأنشطة → «أضف نشاط جديد» → «انشر النشاط». الـtrigger بيعمل الإشعار لوحده. |
| **تحديث في الموقع** | `insert into notices (kind,title,body,route) values ('update','عنوان','تفاصيل','/');` |

قيمة `route` بتحدد الصفحة اللي الإشعار بيفتحها: `/read` أو `/issues` أو `/activities` أو `/why` أو `/myths` أو `/team` أو `/settings` أو `/`.

---

## إزاي كل ده بيشتغل
**الاشتراك بالإيميل:** الزائر يكتب إيميله ويختار الأنواع → `subscribe` بتسجّله `pending` وتبعتله إيميل **تأكيد** (double opt-in) → دوسة على اللينك تفعّله `active` وتوديه لصفحة «اشتراكك اتأكّد» → كل إشعار جديد بيتبعت لكل `active` مختار النوع، وفي آخر كل إيميل لينك **إلغاء الاشتراك** وهيدر `List-Unsubscribe`.

**إشعارات الجهاز:** المستخدم يفعّلها من الإعدادات → التطبيق بياخد توكن FCM ويسجّله عن طريق `push-register` → صف جديد في `notices` يخلّي `notify` تبعت رسالة FCM لكل جهاز مسجّل مختار النوع ده → النظام (أو المتصفح) بيعرضها حتى والتطبيق مقفول، والضغط عليها بيفتح الصفحة المناسبة. الأجهزة اللي اتمسح منها التطبيق أو الإذن بتتشال من الجدول تلقائيًا.

## ملاحظات أمان وتشغيل
- الحماية الحقيقية للبيانات هي سياسات RLS في `schema.sql`، مش إخفاء الـanon key. `FCM_SERVICE_ACCOUNT` و`RESEND_API_KEY` و`WEBHOOK_SECRET` أسرار: بتتحط في `supabase secrets` بس.
- مفتاح `FIREBASE_*` اللي في الـ`--dart-define` ومفتاح الـVAPID العام مش أسرار (بيتحطوا في تطبيق العميل).
- الأجهزة اللي مفتحتش التطبيق من فترة طويلة ممكن تتنضّف من `push_tokens` حسب `last_seen_at` (مثلًا أقدم من ٦٠ يوم).
- لو غيّرت `kNotices`/الأنشطة المحلية بعد الربط: المحتوى الأساسي في الكود بيفضل، والداتابيز بتضيف عليه.

## اللي لسه مش موجود
- **نقل الأعداد نفسها للداتابيز**: دلوقتي الأعداد وصفحاتها جوه `assets/`. لو عايزها تنزل من غير ما تنشر نسخة جديدة، ارفع الصفحات على **Supabase Storage** واعمل جدول `issues` بنفس فكرة `notices`.
- **حذف الحساب**: محتاج Edge Function بصلاحية service role، مش مضاف.
- **إشعارات الديسكتوب (ويندوز/لينكس)**: FCM مش بيدعمها؛ الإيميل بيغطّيها.

## اختبار سريع بعد الربط
1. اعمل حساب → لو «Confirm email» مفعّل، أكّد من الإيميل وادخل. افتح **الإعدادات** وغيّر الثيم وأغلق وافتح: لازم يفتكره.
2. اشترك بإيميلك → توصلك رسالة تأكيد من `contact@abdovisuals.com` → دوس اللينك → تظهر صفحة «اشتراكك اتأكّد». جرّب تاني بعد أقل من دقيقة: لازم يرفض (حد الطلبات).
3. من SQL Editor أضف صف في `notices` → الجرس في الهيدر يتحدّث **لحظيًا** + يوصلك إيميل.
4. فعّل **إشعارات الجهاز** من الإعدادات، **اقفل التبويب أو التطبيق**، وأضف صف تاني في `notices` → لازم يظهر إشعار على جهازك، والضغط عليه يفتح الصفحة.
5. افتح التطبيق من جهاز تاني بنفس الحساب: نفس الاسم وحالة الاشتراك.
