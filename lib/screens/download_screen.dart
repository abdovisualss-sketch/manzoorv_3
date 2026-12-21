// صفحة «حمّل التطبيق»: ٣ خيارات (أندرويد / الموقع / ويندوز) + خطوات التثبيت، كلها بالعربي وعلى ستايل منظور.
//
// الكود ده نفسه بيتبني موقع وتطبيق أندرويد وتطبيق ويندوز، والصفحة بتفكّر حسب اللي إنت شغّال عليه:
//   الموقع          ← بيعرض أندرويد + ويندوز (والأنسب لجهازك بيطلع الأول)
//   تطبيق أندرويد   ← بيعرض افتح الموقع + ويندوز
//   تطبيق ويندوز    ← بيعرض افتح الموقع + أندرويد
// يعني الخيار اللي إنت عليه أصلًا بيتخبّى، وخطواته كمان. الروابط بتتظبط في lib/config.dart.
import '../services/analytics.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show TargetPlatform, defaultTargetPlatform, kIsWeb;
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../config.dart';
import '../data/content.dart';
import '../services/backend.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/forms.dart';
import '../widgets/fx.dart';
import '../widgets/page_hero.dart';

/// النسخة اللي الصفحة بتتكلم عنها
enum AppTarget { android, web, windows }

/// النسخة اللي الكود شغّال عليها دلوقتي (null = آيفون / ماك / لينكس: مفيش حاجة نخبّيها)
AppTarget? get _here {
  if (kIsWeb) return AppTarget.web;
  return switch (defaultTargetPlatform) {
    TargetPlatform.android => AppTarget.android,
    TargetPlatform.windows => AppTarget.windows,
    _ => null,
  };
}

/// نظام جهاز الزائر (على الموقع بيبقى نظام المتصفح): عشان نرشّح له النسخة الأنسب
AppTarget? get _device => switch (defaultTargetPlatform) {
      TargetPlatform.android => AppTarget.android,
      TargetPlatform.windows => AppTarget.windows,
      _ => null,
    };

class _Target {
  const _Target(this.id, this.kicker, this.title, this.body, this.cta, this.icon, this.url);
  final AppTarget id;
  final String kicker, title, body, cta;
  final IconData icon;
  final String url;
}

const _android = _Target(AppTarget.android, 'أندرويد', 'منظور للأندرويد', 'ثبّت الـAPK على موبايلك مباشرة.', 'نزّل الـAPK', Icons.phone_android_outlined, kApkUrl);
const _web = _Target(AppTarget.web, 'ويب', 'افتحه في المتصفح', 'من غير تثبيت: ادخل بحسابك واقرأ من أي متصفح.', 'افتح الموقع', Icons.language, kWebUrl);
const _windows = _Target(AppTarget.windows, 'كمبيوتر · ويندوز', 'منظور للكمبيوتر', 'تطبيق لويندوز بنفس الحساب ونفس الأعداد.', 'نزّل لويندوز', Icons.desktop_windows_outlined, kWindowsUrl);

/// رابط التنزيل الفعلي: أحدث نسخة حطّها الرئيس (من الصفحة دي) أولًا، وبعدها الرابط اللي في config.dart لو متحط،
/// وإلا الملف اللي في web/downloads/ (بيتقدّم من نفس الموقع على /downloads/اسم-الملف). في تطبيقات أندرويد وويندوز لازم WEB_URL يكون متحط.
String _urlFor(BuildContext context, _Target t) {
  final rel = t.id == AppTarget.web ? null : context.app.release(t.id.name);
  if (rel != null && rel.url.isNotEmpty) return rel.url;
  if (t.url.isNotEmpty) return t.url;
  final file = switch (t.id) {
    AppTarget.android => kApkFile,
    AppTarget.windows => kWindowsFile,
    AppTarget.web => '',
  };
  if (file.isEmpty) return '';
  if (kWebUrl.isNotEmpty) return '${kWebUrl.replaceFirst(RegExp(r'/+$'), '')}/downloads/$file';
  if (kIsWeb) return Uri.base.resolve('downloads/$file').toString();
  return '';
}

/// بيفتح الرابط برا التطبيق (المتصفح هو اللي بينزّل الملف). http/https بس.
Future<void> _openLink(BuildContext context, String url) async {
  final uri = Uri.tryParse(url);
  var ok = false;
  if (uri != null && (uri.scheme == 'https' || uri.scheme == 'http') && uri.host.isNotEmpty) {
    try {
      ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {}
  }
  if (!ok && context.mounted) showToast(context, 'مقدرناش نفتح الرابط. جرّب تاني.');
}

class DownloadScreen extends StatelessWidget {
  const DownloadScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final here = _here;
    // نخبّي النسخة اللي إنت عليها، وعلى الموقع نطلّع النسخة الأنسب لجهازك الأول
    var cards = <_Target>[_android, _web, _windows].where((t) => t.id != here).toList();
    final best = here == AppTarget.web ? _device : null;
    if (best != null) {
      cards = [...cards.where((t) => t.id == best), ...cards.where((t) => t.id != best)];
    }
    final steps = [for (final t in cards) if (t.id != AppTarget.web) t.id];

    final heroBody = switch (here) {
      AppTarget.web => 'اختار الأنسب ليك: تطبيق للموبايل أو للكمبيوتر، بنفس الحساب ونفس الأعداد.',
      AppTarget.android => 'إنت على تطبيق أندرويد دلوقتي. تقدر تفتح الموقع من أي متصفح، أو تنزّل نسخة الكمبيوتر.',
      AppTarget.windows => 'إنت على تطبيق ويندوز دلوقتي. تقدر تفتح الموقع من أي متصفح، أو تنزّل نسخة الموبايل.',
      null => 'اختار النسخة اللي تناسبك، وكلها بنفس الحساب ونفس الأعداد.',
    };

    return SiteScaffold(
      page: 'download',
      children: [
        PageHero(
          kicker: 'نسخ منظور',
          title: 'حمّل *منظور* معاك',
          body: heroBody,
          fan: const ['assets/images/c1.jpg', 'assets/images/cover.jpg', 'assets/images/c4.jpg'],
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(0, 48, 0, 84),
          child: W(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              if (context.app.isOwner) ...[
                const Reveal(child: _ReleaseAdmin()),
                const SizedBox(height: 40),
              ],
              AutoGrid(minWidth: 280, gap: 24, fit: true, children: [
                for (var i = 0; i < cards.length; i++) Reveal(delayMs: i * 80, child: _TargetCard(t: cards[i], best: cards[i].id == best)),
              ]),
              if (steps.isNotEmpty) ...[
                const SizedBox(height: 64),
                const Reveal(child: Heading('ثبّتها *خطوة بخطوة*', size: 36)),
                const SizedBox(height: 22),
                for (final id in steps) ...[
                  Reveal(child: _StepsSection(id)),
                  const SizedBox(height: 44),
                ],
              ],
            ]),
          ),
        ),
      ],
    );
  }
}

class _TargetCard extends StatelessWidget {
  const _TargetCard({required this.t, required this.best});
  final _Target t;
  final bool best;

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    final isWeb = t.id == AppTarget.web;
    final rel = isWeb ? null : context.app.release(t.id.name); // أحدث نسخة حطّها الرئيس
    return NBox(
      radius: 24,
      padding: const EdgeInsets.all(26),
      shadowColor: best ? pal.coral : pal.y,
      lift: 6,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(color: pal.accent, shape: BoxShape.circle),
            child: Icon(t.icon, size: 30, color: pal.onAccent),
          ),
          const Spacer(),
          if (best)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
              decoration: BoxDecoration(color: pal.y, borderRadius: BorderRadius.circular(99)),
              child: Text('الأنسب لجهازك', style: bodyStyle(kDeepGreen, 14, w: FontWeight.w700, height: 1.7)),
            ),
        ]),
        const SizedBox(height: 16),
        Kicker(t.kicker),
        Text(t.title, style: headStyle(pal.fg, 28, height: 1.45)),
        const SizedBox(height: 6),
        Text(t.body, style: bodyStyle(pal.muted, 17, height: 1.8)),
        if (rel != null && rel.version.isNotEmpty) ...[
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
            decoration: BoxDecoration(color: pal.bgAlt, borderRadius: BorderRadius.circular(99), border: Border.all(color: pal.line, width: 2)),
            child: Directionality(textDirection: TextDirection.ltr, child: Text('v${rel.version}${rel.updatedAt == null ? '' : '  ·  ${_d(rel.updatedAt!)}'}', style: bodyStyle(pal.fg, 14.5, w: FontWeight.w700, height: 1.7))),
          ),
        ],
        const Spacer(),
        const SizedBox(height: 22),
        NBtn(
          label: t.cta,
          icon: isWeb ? Icons.open_in_new : Icons.file_download_outlined,
          kind: best ? BtnKind.coral : BtnKind.accent,
          full: true,
          onTap: () {
            if (!isWeb) Analytics.track('download', platform: t.id.name);
            _openLink(context, _urlFor(context, t));
          },
        ),
      ]),
    );
  }
}

// ===================== للرئيس: تحديث أحدث نسخة =====================
// الرئيس بس بيشوف الكارت ده. بيرفع APK / مثبّت ويندوز (أو يلصق رابط تنزيل مباشر) ويكتب رقم الإصدار،
// والصفحة بتعرض النسخة دي لكل الزوّار فورًا. الصلاحية في قاعدة البيانات (backend/app_releases.sql).
class _ReleaseAdmin extends StatelessWidget {
  const _ReleaseAdmin();

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    return NCard(
      title: 'للرئيس: حدّث نسخ التطبيق',
      icon: Icons.system_update_alt_outlined,
      shadowColor: pal.coral,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(
          'اكتب رقم الإصدار، وارفع الملف أو الصق رابط التنزيل المباشر. أول ما تحفظ، زرار التنزيل عند كل الزوّار بيبقى على النسخة الجديدة.',
          style: bodyStyle(pal.muted, 16, height: 1.8),
        ),
        const SizedBox(height: 18),
        AutoGrid(minWidth: 300, gap: 22, children: const [
          _ReleaseForm(platform: 'android', title: 'تطبيق أندرويد', icon: Icons.phone_android_outlined, exts: ['apk']),
          _ReleaseForm(platform: 'windows', title: 'تطبيق الكمبيوتر (ويندوز)', icon: Icons.desktop_windows_outlined, exts: ['exe', 'msi', 'zip']),
        ]),
      ]),
    );
  }
}

class _ReleaseForm extends StatefulWidget {
  const _ReleaseForm({required this.platform, required this.title, required this.icon, required this.exts});
  final String platform, title;
  final IconData icon;
  final List<String> exts;
  @override
  State<_ReleaseForm> createState() => _ReleaseFormState();
}

class _ReleaseFormState extends State<_ReleaseForm> {
  final _version = TextEditingController(), _link = TextEditingController();
  UploadFile? _file;
  bool _filled = false, _busy = false, _ok = false;
  String? _msg;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // النسخة الحالية بتوصل من السيرفر بعد ما الصفحة تفتح، فبنملا الحقول أول ما توصل (مرة واحدة)
    final r = context.app.release(widget.platform);
    if (_filled || r == null) return;
    _filled = true;
    _version.text = r.version;
    _link.text = r.fileName == null ? r.url : '';
  }

  @override
  void dispose() {
    _version.dispose();
    _link.dispose();
    super.dispose();
  }

  String _err(String code) => switch (code) {
        'type' => widget.platform == 'android' ? 'لازم ملف بامتداد .apk' : 'لازم ملف بامتداد .exe أو .msi أو .zip',
        'size' => 'الملف أكبر من ٥٠ ميجا (حد Supabase المجاني). ارفعه في GitHub Releases مثلًا والصق الرابط المباشر هنا.',
        'link' => 'الرابط لازم يبدأ بـ https:// ويكون رابط تنزيل مباشر.',
        'empty' => 'اختار ملف أو الصق رابط التنزيل.',
        'forbidden' => 'مش مسموحلك. ده للرئيس بس (وسجّل خروج ودخول تاني لو لسه مشغّل admin_users.sql).',
        'unsupported' => 'لازم تشغّل backend/app_releases.sql في Supabase الأول.',
        _ => 'مقدرناش نحفظ النسخة. اتأكد من الاتصال وجرّب تاني.',
      };

  Future<void> _pick() async {
    try {
      // file_picker 12 وما بعده: دوال static (من غير .platform)، والمحتوى بيتقري بـreadAsBytes
      final f = await FilePicker.pickFile(type: FileType.custom, allowedExtensions: widget.exts);
      if (f == null) return;
      final bytes = await f.readAsBytes();
      if (!mounted) return;
      setState(() {
        _file = UploadFile(f.name, bytes);
        _msg = null;
      });
    } catch (_) {
      if (mounted) showToast(context, 'مقدرناش نفتح اختيار الملفات.');
    }
  }

  Future<void> _save() async {
    final app = context.app;
    final version = _version.text.trim();
    final link = _link.text.trim();
    if (version.isEmpty) {
      setState(() {
        _ok = false;
        _msg = 'اكتب رقم الإصدار (مثلًا 1.2.0).';
      });
      return;
    }
    if (_file == null && link.isEmpty && app.release(widget.platform) == null) {
      setState(() {
        _ok = false;
        _msg = _err('empty');
      });
      return;
    }
    setState(() {
      _busy = true;
      _msg = null;
    });
    try {
      final saved = await app.saveRelease(platform: widget.platform, version: version, url: link, file: _file);
      if (!mounted) return;
      setState(() {
        _file = null;
        _link.text = saved.fileName == null ? saved.url : '';
        _ok = true;
        _msg = 'اتحفظت النسخة ${saved.version}. الزوّار هيشوفوها في صفحة التنزيل فورًا.';
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _ok = false;
          _msg = _err(e is BackendException ? e.code : 'unknown');
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    final r = context.app.release(widget.platform);
    final ltr = fieldText(pal);
    final status = r == null
        ? 'لسه ما اتحطّتش نسخة (بيتنزّل الملف الوهمي أو الرابط اللي في config.dart).'
        : 'الحالي: ${r.version.isEmpty ? 'من غير رقم' : r.version}${r.updatedAt == null ? '' : ' · اتحدّث ${_d(r.updatedAt!)}'}${r.fileName == null ? ' · رابط خارجي' : ' · ملف مرفوع'}';
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Icon(widget.icon, size: 22, color: pal.accent),
        const SizedBox(width: 8),
        Expanded(child: Text(widget.title, style: headStyle(pal.accent, 22, height: 1.5))),
      ]),
      Text(status, style: bodyStyle(pal.muted, 14.8, height: 1.7)),
      const SizedBox(height: 12),
      Directionality(
        textDirection: TextDirection.ltr,
        child: TextField(controller: _version, style: ltr, decoration: fieldDeco(pal, hint: 'رقم الإصدار، مثلًا 1.2.0')),
      ),
      const SizedBox(height: 10),
      Wrap(spacing: 10, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
        NBtn(label: _file == null ? 'اختار ملف (${widget.exts.map((e) => '.$e').join(' / ')})' : 'غيّر الملف', icon: Icons.upload_file_outlined, kind: BtnKind.outline, small: true, onTap: _busy ? null : _pick),
        if (_file != null) Text('${_file!.name} · ${(_file!.bytes.lengthInBytes / 1048576).toStringAsFixed(1)} MB', style: bodyStyle(pal.fg, 14.8, w: FontWeight.w700, height: 1.6)),
      ]),
      const SizedBox(height: 10),
      Directionality(
        textDirection: TextDirection.ltr,
        child: TextField(controller: _link, enabled: _file == null && !_busy, style: ltr, decoration: fieldDeco(pal, hint: 'أو الصق رابط تنزيل مباشر https://...')),
      ),
      if (_file != null) Text('الملف المختار هو اللي هيترفع (الرابط متجاهَل).', style: bodyStyle(pal.muted, 14, height: 1.7)),
      const SizedBox(height: 14),
      NBtn(label: 'احفظ أحدث نسخة', icon: Icons.check, kind: BtnKind.yellow, small: true, loading: _busy, onTap: _save),
      if (_msg != null) FormMsg(_msg!, ok: _ok),
    ]);
  }
}

String _d(DateTime t) => '${arNum(t.day)}/${arNum(t.month)}/${arNum(t.year)}';

// ===================== خطوات التثبيت =====================
enum _Shot { aDownload, aAllow, aInstall, wRun, wMore, wAnyway, wShortcut, wInstall, wFinish }

class _Step {
  const _Step(this.title, this.body, this.shot);
  final String title, body;
  final _Shot shot;
}

const _androidSteps = <_Step>[
  _Step('نزّل ملف التطبيق', 'دوس «نزّل الـAPK» فوق. الملف بيتحفظ في مجلد التنزيلات.', _Shot.aDownload),
  _Step('اسمح بالتثبيت من المتصفح', 'لو الموبايل سألك، فعّل «السماح من هذا المصدر» للمتصفح اللي نزّلت منه.', _Shot.aAllow),
  _Step('افتح الملف ودوس تثبيت', 'افتح Manzour.apk من التنزيلات، دوس «تثبيت» وبعدين «فتح».', _Shot.aInstall),
];

const _windowsSteps = <_Step>[
  _Step('شغّل المثبّت', 'افتح مجلد التنزيلات واضغط مرتين على Manzour-Setup.exe.', _Shot.wRun),
  _Step('دوس «مزيد من المعلومات»', 'لو ويندوز حذّرك إن التطبيق مش معروف (لأنه مش موقّع)، دوس «مزيد من المعلومات».', _Shot.wMore),
  _Step('وبعدين «تشغيل على أي حال»', 'دوس «تشغيل على أي حال» وهيفتح معالج التثبيت.', _Shot.wAnyway),
  _Step('اختار اختصار سطح المكتب', 'علّم على «إنشاء اختصار على سطح المكتب» لو عايزه، وبعدها دوس «التالي».', _Shot.wShortcut),
  _Step('دوس «تثبيت»', 'دوس «تثبيت» واستنى لحد ما التثبيت يخلّص.', _Shot.wInstall),
  _Step('دوس «إنهاء»', 'سيب «تشغيل منظور» متعلّم ودوس «إنهاء»، والتطبيق هيفتح.', _Shot.wFinish),
];

class _StepsSection extends StatelessWidget {
  const _StepsSection(this.id);
  final AppTarget id;

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    final android = id == AppTarget.android;
    final list = android ? _androidSteps : _windowsSteps;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Icon(android ? Icons.phone_android_outlined : Icons.desktop_windows_outlined, size: 22, color: pal.accent),
        const SizedBox(width: 8),
        Text(android ? 'أندرويد' : 'كمبيوتر · ويندوز', style: headStyle(pal.accent, 24, height: 1.5)),
      ]),
      const SizedBox(height: 16),
      AutoGrid(minWidth: 260, gap: 24, children: [for (var i = 0; i < list.length; i++) _StepCard(n: i + 1, step: list[i])]),
    ]);
  }
}

class _StepCard extends StatelessWidget {
  const _StepCard({required this.n, required this.step});
  final int n;
  final _Step step;

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _StepShot(step.shot),
      const SizedBox(height: 14),
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Container(
          width: 34,
          height: 34,
          alignment: Alignment.center,
          decoration: BoxDecoration(color: pal.accent, shape: BoxShape.circle),
          child: Text(arNum(n), style: headStyle(pal.onAccent, 18, height: 1.2)),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(step.title, style: bodyStyle(pal.accent, 18.5, w: FontWeight.w800, height: 1.6)),
            Text(step.body, style: bodyStyle(pal.muted, 16, height: 1.8)),
          ]),
        ),
      ]),
    ]);
  }
}

/// دايرة كورال حوالين العنصر اللي المفروض تدوس عليه (زي الدايرة الحمرا في الموقع القديم)
class _Ping extends StatelessWidget {
  const _Ping({required this.child, this.radius = 10});
  final Widget child;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    return Stack(clipBehavior: Clip.none, children: [
      Container(
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(radius + 3), border: Border.all(color: pal.coral, width: 2.5)),
        child: child,
      ),
      PositionedDirectional(
        bottom: -5,
        end: -5,
        child: Container(width: 14, height: 14, decoration: BoxDecoration(shape: BoxShape.circle, color: pal.coral, border: Border.all(color: pal.card, width: 2))),
      ),
    ]);
  }
}

/// رسمة توضيحية لكل خطوة، متبنية بعناصر Flutter عادية (مفيش صور) وبتتغيّر مع الوضع الفاتح والداكن
class _StepShot extends StatelessWidget {
  const _StepShot(this.shot);
  final _Shot shot;

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    final ink = pal.fg;
    final soft = alpha(pal.fg, .16);
    const blue = Color(0xFF0067C0);
    const grey = Color(0xFFD9D9D9);
    const white = Color(0xFFFFFFFF);
    const dark = Color(0xDD000000);

    Widget text(String t, {double size = 10, Color? color, FontWeight weight = FontWeight.w600, TextAlign align = TextAlign.center, bool ltr = false, bool underline = false}) {
      final w = Text(
        t,
        textAlign: align,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: bodyStyle(color ?? ink, size, w: weight, height: 1.4).copyWith(decoration: underline ? TextDecoration.underline : null, decorationColor: color ?? ink),
      );
      return ltr ? Directionality(textDirection: TextDirection.ltr, child: w) : w;
    }

    Widget line(double w) => Container(width: w, height: 5, margin: const EdgeInsets.symmetric(vertical: 2), decoration: BoxDecoration(color: soft, borderRadius: BorderRadius.circular(99)));

    Widget btn(String t, {required Color bg, required Color fg, bool ping = false, double width = 80}) {
      final b = Container(
        width: width,
        padding: const EdgeInsets.symmetric(vertical: 4),
        alignment: Alignment.center,
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(7)),
        child: text(t, size: 9.5, color: fg, weight: FontWeight.w700),
      );
      return ping ? _Ping(radius: 7, child: b) : b;
    }

    // موبايل: إطار بشاشة صغيرة بتتصغّر لو المحتوى زاد
    Widget phone(Widget screen) => Center(
          child: Container(
            width: 124,
            height: 168,
            padding: const EdgeInsets.fromLTRB(9, 16, 9, 10),
            decoration: BoxDecoration(color: pal.card, borderRadius: BorderRadius.circular(20), border: Border.all(color: ink, width: 3)),
            child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.topCenter, child: SizedBox(width: 100, child: screen)),
          ),
        );

    // نافذة ويندوز
    Widget win(String title, Widget body) => Center(
          child: Container(
            width: 230,
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(color: pal.card, borderRadius: BorderRadius.circular(8), border: Border.all(color: ink, width: 2.5)),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Container(
                width: double.infinity,
                color: soft,
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                child: Row(children: [
                  Expanded(child: text(title, size: 9.5, align: TextAlign.start)),
                  Icon(Icons.close, size: 12, color: ink),
                ]),
              ),
              Padding(padding: const EdgeInsets.all(10), child: body),
            ]),
          ),
        );

    // تحذير SmartScreen: شريط أزرق وجسم أبيض
    Widget smart(Widget body) => Center(
          child: Container(
            width: 230,
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(color: pal.card, borderRadius: BorderRadius.circular(4), border: Border.all(color: soft, width: 2)),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Container(color: blue, padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7), child: text('حمى Windows جهاز الكمبيوتر', size: 10.5, color: white, weight: FontWeight.w700, align: TextAlign.start)),
              Padding(padding: const EdgeInsets.all(10), child: body),
            ]),
          ),
        );

    Widget fileRow(String name, {bool hot = false}) {
      final row = Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
        decoration: BoxDecoration(color: hot ? alpha(pal.accent, .14) : null, borderRadius: BorderRadius.circular(5)),
        child: Row(children: [
          Container(width: 10, height: 12, decoration: BoxDecoration(color: hot ? ink : soft, borderRadius: BorderRadius.circular(2))),
          const SizedBox(width: 6),
          Expanded(child: text(name, size: 9.5, align: TextAlign.start, ltr: true, weight: hot ? FontWeight.w800 : FontWeight.w500)),
        ]),
      );
      return Padding(padding: const EdgeInsets.symmetric(vertical: 2), child: hot ? _Ping(radius: 6, child: row) : row);
    }

    Widget check(String label, {required bool on, bool ping = false}) {
      final r = Row(children: [
        Icon(on ? Icons.check_box : Icons.check_box_outline_blank, size: 15, color: blue),
        const SizedBox(width: 5),
        Expanded(child: text(label, size: 9.5, align: TextAlign.start)),
      ]);
      return ping ? _Ping(radius: 6, child: r) : r;
    }

    final Widget mock = switch (shot) {
      _Shot.aDownload => phone(Column(children: [
          Container(height: 11, width: double.infinity, decoration: BoxDecoration(color: soft, borderRadius: BorderRadius.circular(99))),
          const SizedBox(height: 8),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 8),
            decoration: BoxDecoration(border: Border.all(color: ink, width: 1.5), borderRadius: BorderRadius.circular(6)),
            child: Column(children: [
              Icon(Icons.phone_android_outlined, size: 20, color: ink),
              text('منظور للأندرويد', size: 8.5, weight: FontWeight.w700),
              const SizedBox(height: 4),
              line(54),
              line(40),
              const SizedBox(height: 8),
              btn('نزّل الـAPK', bg: ink, fg: pal.card, ping: true, width: 74),
            ]),
          ),
        ])),
      _Shot.aAllow => phone(Column(children: [
          text('تثبيت تطبيقات غير معروفة', size: 8.5, weight: FontWeight.w700),
          const SizedBox(height: 10),
          Container(width: 26, height: 26, decoration: BoxDecoration(shape: BoxShape.circle, color: soft), child: Icon(Icons.public, size: 14, color: ink)),
          text('المتصفح', size: 9),
          const SizedBox(height: 8),
          text('السماح من هذا المصدر', size: 8.5),
          const SizedBox(height: 6),
          _Ping(
            radius: 99,
            child: Container(
              width: 40,
              height: 20,
              padding: const EdgeInsets.all(2),
              alignment: AlignmentDirectional.centerEnd,
              decoration: BoxDecoration(color: pal.accent, borderRadius: BorderRadius.circular(99)),
              child: Container(width: 16, height: 16, decoration: BoxDecoration(shape: BoxShape.circle, color: pal.onAccent)),
            ),
          ),
        ])),
      _Shot.aInstall => phone(Container(
          width: double.infinity,
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(color: pal.card, borderRadius: BorderRadius.circular(10), border: Border.all(color: soft, width: 1.5)),
          child: Column(children: [
            Container(width: 28, height: 28, alignment: Alignment.center, decoration: BoxDecoration(color: kDeepGreen, borderRadius: BorderRadius.circular(8)), child: StarShape(size: 16, color: pal.y)),
            const SizedBox(height: 4),
            text('منظور', size: 10, weight: FontWeight.w700),
            text('تثبيت هذا التطبيق؟', size: 8),
            const SizedBox(height: 10),
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              text('إلغاء', size: 8.5),
              btn('تثبيت', bg: ink, fg: pal.card, ping: true, width: 42),
            ]),
          ]),
        )),
      _Shot.wRun => win(
          'التنزيلات',
          Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            fileRow('report.pdf'),
            fileRow('photo.jpg'),
            fileRow('Manzour-Setup.exe', hot: true),
            fileRow('notes.txt'),
            const SizedBox(height: 4),
            text('اضغط مرتين', size: 9.5, color: pal.muted),
          ]),
        ),
      _Shot.wMore => smart(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          line(190),
          line(150),
          const SizedBox(height: 8),
          _Ping(radius: 4, child: Padding(padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2), child: text('مزيد من المعلومات', size: 10, color: blue, underline: true, weight: FontWeight.w700))),
          const SizedBox(height: 10),
          Align(alignment: AlignmentDirectional.centerEnd, child: btn('عدم التشغيل', bg: grey, fg: dark, width: 70)),
        ])),
      _Shot.wAnyway => smart(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          text('التطبيق: Manzour-Setup.exe', size: 9.5, align: TextAlign.start),
          text('الناشر: ناشر غير معروف', size: 9.5, align: TextAlign.start),
          line(170),
          const SizedBox(height: 8),
          Row(mainAxisAlignment: MainAxisAlignment.end, children: [
            btn('تشغيل على أي حال', bg: blue, fg: white, ping: true, width: 96),
            const SizedBox(width: 8),
            btn('عدم التشغيل', bg: grey, fg: dark, width: 66),
          ]),
        ])),
      _Shot.wShortcut => win(
          'إعداد - منظور',
          Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            text('اختيار مهام إضافية', size: 10, weight: FontWeight.w700, align: TextAlign.start),
            line(150),
            const SizedBox(height: 6),
            check('إنشاء اختصار على سطح المكتب', on: false, ping: true),
            const SizedBox(height: 10),
            Row(mainAxisAlignment: MainAxisAlignment.end, children: [
              btn('التالي', bg: blue, fg: white, width: 52),
              const SizedBox(width: 6),
              btn('إلغاء', bg: grey, fg: dark, width: 52),
            ]),
          ]),
        ),
      _Shot.wInstall => win(
          'إعداد - منظور',
          Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            text('جاهز للتثبيت', size: 10, weight: FontWeight.w700, align: TextAlign.start),
            line(170),
            line(120),
            const SizedBox(height: 12),
            Row(mainAxisAlignment: MainAxisAlignment.end, children: [
              btn('رجوع', bg: grey, fg: dark, width: 46),
              const SizedBox(width: 6),
              btn('تثبيت', bg: blue, fg: white, ping: true, width: 46),
              const SizedBox(width: 6),
              btn('إلغاء', bg: grey, fg: dark, width: 46),
            ]),
          ]),
        ),
      _Shot.wFinish => win(
          'إعداد - منظور',
          Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            text('إكمال معالج إعداد منظور', size: 10, weight: FontWeight.w700, align: TextAlign.start),
            line(170),
            const SizedBox(height: 6),
            check('تشغيل منظور', on: true),
            const SizedBox(height: 10),
            Align(alignment: AlignmentDirectional.centerEnd, child: btn('إنهاء', bg: blue, fg: white, ping: true, width: 52)),
          ]),
        ),
    };

    return Container(
      height: 190,
      width: double.infinity,
      decoration: BoxDecoration(color: pal.bgAlt, borderRadius: BorderRadius.circular(18), border: Border.all(color: pal.line, width: 3)),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(15),
        // الرسمة مصمّمة على عرض ٢٥٠ وبتتصغّر لوحدها لو الكارت أضيق أو الخط اتكبّر
        child: FittedBox(fit: BoxFit.scaleDown, child: Padding(padding: const EdgeInsets.all(12), child: SizedBox(width: 250, child: mock))),
      ),
    );
  }
}
