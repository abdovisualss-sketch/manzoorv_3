// الأنشطة (activities.html) + فورم «أضف نشاط جديد»
import '../services/analytics.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../data/content.dart';
import '../services/backend.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/fx.dart';
import '../widgets/page_hero.dart';

class ActivitiesScreen extends StatefulWidget {
  const ActivitiesScreen({super.key});
  @override
  State<ActivitiesScreen> createState() => _ActivitiesScreenState();
}

class _ActivitiesScreenState extends State<ActivitiesScreen> {
  int _cur = 0; // ٠ = الكل
  bool _open = false;
  int _issue = 1;
  String _code = '';
  ActivityKind _kind = ActivityKind.paper;
  final _t = TextEditingController(), _tm = TextEditingController(), _m = TextEditingController(), _s = TextEditingController(), _u = TextEditingController();

  @override
  void initState() {
    super.initState();
    Analytics.track('activities');
  }

  @override
  void dispose() {
    for (final c in [_t, _tm, _m, _s, _u]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    final interactive = _kind == ActivityKind.interactive;
    // التفاعلي: الخطوات اختيارية بس الرابط لازم. باقي الأنواع: الخطوات مطلوبة
    if ([_t, _tm, _m].any((c) => c.text.trim().isEmpty) || (!interactive && _s.text.trim().isEmpty)) {
      showToast(context, 'املا كل الحقول الأول.');
      return;
    }
    final link = _u.text.trim();
    if (interactive) {
      final uri = Uri.tryParse(link);
      if (uri == null || !(uri.scheme == 'https' || uri.scheme == 'http') || uri.host.isEmpty) {
        showToast(context, 'اكتب رابط صحيح يبدأ بـ https://');
        return;
      }
    }
    final app = context.app;
    final a = Activity(
      issue: _issue,
      title: _t.text.trim(),
      time: _tm.text.trim(),
      materials: _m.text.trim(),
      steps: _s.text.split('\n').map((x) => x.trim()).where((x) => x.isNotEmpty).toList(),
      kind: _kind,
      url: interactive ? link : null,
    );
    try {
      await app.addActivity(a);
      if (!mounted) return;
      if (app.backend.remote) {
        showToast(context, 'اتنشر النشاط، والمشتركين هيوصلهم إشعار وإيميل.');
      } else {
        setState(() => _code = a.toDartCode());
      }
    } catch (_) {
      if (mounted) showToast(context, 'مقدرناش ننشر النشاط. تأكد إنك مشرف وجرّب تاني.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    final all = context.app.activities;
    final issues = context.app.issues;
    final list = all.where((a) => _cur == 0 || a.issue == _cur).toList();
    final chips = <MapEntry<int, String>>[const MapEntry(0, 'الكل'), for (final i in issues) MapEntry(i.n, 'العدد ${arNum(i.n)}')];

    return SiteScaffold(
      page: 'activities',
      children: [
        const PageHero(
          kicker: 'جرّب بنفسك',
          title: 'أنشطة *منظور*',
          body: 'في كل عدد نشاط صغير تجرّبه بنفسك. اختار العدد وابدأ.',
          fan: ['assets/images/c3.jpg', 'assets/images/c5.jpg', 'assets/images/c6.jpg'],
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(0, 48, 0, 84),
          child: W(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Semantics(
                container: true,
                label: 'فلترة حسب العدد',
                child: Wrap(spacing: 10, runSpacing: 10, children: [
                  for (final c in chips)
                    Tap(
                      onTap: () => setState(() => _cur = c.key),
                      label: c.value,
                      selected: _cur == c.key,
                      builder: (ctx, s) => AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 5),
                        decoration: BoxDecoration(color: _cur == c.key ? pal.accent : pal.card, borderRadius: BorderRadius.circular(99), border: Border.all(color: _cur == c.key ? pal.accent : pal.line, width: 3)),
                        child: Text(c.value, style: bodyStyle(_cur == c.key ? pal.onAccent : pal.fg, 16, w: FontWeight.w700, height: 1.7)),
                      ),
                    ),
                ]),
              ),
              const SizedBox(height: 22),
              if (list.isEmpty)
                _Soon(issue: _cur == 0 ? null : issues.where((i) => i.n == _cur).firstOrNull)
              else
                AutoGrid(minWidth: 270, children: [for (var i = 0; i < list.length; i++) Reveal(delayMs: (i % 3) * 80, child: _ActivityCard(list[i]))]),
              const SizedBox(height: 44),
              if (context.app.canPublish) _addForm(pal),
            ]),
          ),
        ),
      ],
    );
  }

  // ===== فورم إضافة نشاط =====
  Widget _addForm(Pal pal) {
    InputDecoration deco() => InputDecoration(
          isDense: true,
          filled: true,
          fillColor: const Color(0xFFFFFAF0),
          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: kDeepGreen, width: 3)),
          enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: kDeepGreen, width: 3)),
          focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: kDeepGreen, width: 3)),
        );
    final inStyle = bodyStyle(const Color(0xFF12281F), 16, w: FontWeight.w500, height: 1.5);
    Widget lbl(String t, Widget f) => Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(t, style: bodyStyle(kDeepGreen, 16, w: FontWeight.w700, height: 1.6)),
            const SizedBox(height: 4),
            f,
          ]),
        );
    Widget pill(String t, VoidCallback f) => Tap(
          onTap: f,
          label: t,
          builder: (c, s) => AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 10),
            decoration: BoxDecoration(color: s.hover ? pal.g2 : kDeepGreen, borderRadius: BorderRadius.circular(99)),
            child: Text(t, style: bodyStyle(pal.y, 16, w: FontWeight.w700, height: 1.5)),
          ),
        );
    Widget kindPill(ActivityKind k) {
      final on = _kind == k;
      return Tap(
        onTap: () => setState(() => _kind = k),
        label: k.label,
        selected: on,
        builder: (c, s) => AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          decoration: BoxDecoration(color: on ? kDeepGreen : const Color(0xFFFFFAF0), borderRadius: BorderRadius.circular(99), border: Border.all(color: kDeepGreen, width: 3)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(k.icon, size: 18, color: on ? pal.y : kDeepGreen),
            const SizedBox(width: 6),
            Text(k.label, style: bodyStyle(on ? pal.y : kDeepGreen, 15.5, w: FontWeight.w700, height: 1.5)),
          ]),
        ),
      );
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
      decoration: BoxDecoration(color: pal.y, borderRadius: BorderRadius.circular(24)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Tap(
          onTap: () => setState(() => _open = !_open),
          label: 'أضف نشاط جديد',
          selected: _open,
          radius: 12,
          builder: (c, s) => Text('＋ أضف نشاط جديد', style: headStyle(kDeepGreen, 24, height: 1.6)),
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 300),
          curve: kEase,
          alignment: Alignment.topCenter,
          child: !_open
              ? const SizedBox(width: double.infinity)
              : ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 640),
                  child: Padding(
                    padding: const EdgeInsets.only(top: 16),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      lbl(
                        'العدد',
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                          decoration: BoxDecoration(color: const Color(0xFFFFFAF0), borderRadius: BorderRadius.circular(14), border: Border.all(color: kDeepGreen, width: 3)),
                          child: DropdownButtonHideUnderline(
                            child: DropdownButton<int>(
                              value: _issue,
                              isExpanded: true,
                              dropdownColor: const Color(0xFFFFFAF0),
                              style: inStyle,
                              items: [for (final i in context.app.issues) DropdownMenuItem(value: i.n, child: Text('العدد ${arNum(i.n)}', style: inStyle))],
                              onChanged: (v) => setState(() => _issue = v ?? 1),
                            ),
                          ),
                        ),
                      ),
                      lbl('نوع النشاط', Wrap(spacing: 10, runSpacing: 10, children: [for (final k in ActivityKind.values) kindPill(k)])),
                      lbl('اسم النشاط', TextField(controller: _t, style: inStyle, decoration: deco())),
                      if (_kind == ActivityKind.interactive)
                        lbl('رابط النشاط', Directionality(textDirection: TextDirection.ltr, child: TextField(controller: _u, keyboardType: TextInputType.url, style: inStyle, decoration: deco().copyWith(hintText: 'https://...')))),
                      lbl('المدة', TextField(controller: _tm, style: inStyle, decoration: deco().copyWith(hintText: '١٠ دقايق'))),
                      lbl('الأدوات', TextField(controller: _m, style: inStyle, decoration: deco().copyWith(hintText: _kind == ActivityKind.interactive ? 'متصفح وإنترنت' : 'ورقة وقلم'))),
                      lbl(_kind == ActivityKind.interactive ? 'وصف أو خطوات (اختياري)' : 'الخطوات (خطوة في كل سطر)', TextField(controller: _s, style: inStyle, minLines: 5, maxLines: 8, decoration: deco())),
                      Align(alignment: AlignmentDirectional.centerStart, child: pill(context.app.backend.remote ? 'انشر النشاط' : 'جهّز الكود', _submit)),
                      if (_code.isNotEmpty) ...[
                        const SizedBox(height: 14),
                        Text('اتضاف النشاط وهو ظاهر فوق. ولو عايزه يفضل في الكود نفسه، انسخ ده والصقه جوه kActivities في lib/data/content.dart:', style: bodyStyle(kDeepGreen, 15.2, w: FontWeight.w700, height: 1.7)),
                        const SizedBox(height: 8),
                        Directionality(
                          textDirection: TextDirection.ltr,
                          child: Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(color: const Color(0xFFFFFAF0), borderRadius: BorderRadius.circular(14), border: Border.all(color: kDeepGreen, width: 3)),
                            child: SelectableText(_code, style: const TextStyle(fontFamily: 'monospace', fontSize: 14, color: Color(0xFF12281F), height: 1.5)),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: pill('انسخ الكود', () async {
                            await Clipboard.setData(ClipboardData(text: _code));
                            if (mounted) showToast(context, 'اتنسخ الكود.');
                          }),
                        ),
                      ],
                    ]),
                  ),
                ),
        ),
      ]),
    );
  }
}

class _ActivityCard extends StatelessWidget {
  const _ActivityCard(this.a);
  final Activity a;

  /// بيفتح رابط النشاط التفاعلي برا التطبيق (http/https بس)
  Future<void> _open(BuildContext context) async {
    Analytics.track('activity_start', ref: '${a.id}');
    final uri = Uri.tryParse(a.url ?? '');
    var ok = false;
    if (uri != null && (uri.scheme == 'https' || uri.scheme == 'http') && uri.host.isNotEmpty) {
      try {
        ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
      } catch (_) {}
    }
    if (!ok && context.mounted) showToast(context, 'مقدرناش نفتح الرابط. جرّب تاني.');
  }

  /// حذف النشاط (للمشرف بس) بعد تأكيد
  Future<void> _delete(BuildContext context) async {
    final app = context.app;
    final pal = context.pal;
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          backgroundColor: pal.card,
          title: Text('حذف النشاط؟', style: headStyle(pal.fg, 24, height: 1.5)),
          content: Text('هيتمسح «${a.title}» من العدد ${arNum(a.issue)} لكل الزوار. مينفعش ترجّعه بعد كده.', style: bodyStyle(pal.fg, 17, height: 1.7)),
          actions: [
            TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: Text('إلغاء', style: bodyStyle(pal.fg, 16, w: FontWeight.w700, height: 1.5))),
            TextButton(onPressed: () => Navigator.of(ctx).pop(true), child: Text('احذف', style: bodyStyle(const Color(0xFFD64545), 16, w: FontWeight.w800, height: 1.5))),
          ],
        ),
      ),
    );
    if (yes != true) return;
    try {
      await app.deleteActivity(a);
      if (context.mounted) showToast(context, 'اتحذف النشاط.');
    } on BackendException catch (e) {
      if (!context.mounted) return;
      showToast(context, e.code == 'forbidden' ? 'مش مسموحلك تحذف. ادخل بحساب المشرف.' : 'مقدرناش نحذف النشاط. جرّب تاني.');
    } catch (_) {
      if (context.mounted) showToast(context, 'مقدرناش نحذف النشاط. جرّب تاني.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    final cover = context.app.issues.where((i) => i.n == a.issue && i.cover != null).map((i) => i.cover!).firstOrNull;
    Widget meta(IconData ic, String t) => Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(ic, size: 17, color: pal.muted),
          const SizedBox(width: 4),
          Text(t, style: bodyStyle(pal.muted, 17.6, height: 1.6)),
        ]);
    return NBox(
      radius: 22,
      padding: const EdgeInsets.all(22),
      shadowColor: pal.y,
      lift: 4,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (cover != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: ClipRRect(borderRadius: BorderRadius.circular(14), child: AspectRatio(aspectRatio: 16 / 9, child: coverImage(cover, fit: BoxFit.cover, alignment: Alignment.topCenter, excludeFromSemantics: true))),
          ),
        Kicker('العدد ${arNum(a.issue)}'),
        Text(a.title, style: headStyle(pal.fg, 26.4, height: 1.45)),
        const SizedBox(height: 6),
        Wrap(spacing: 10, runSpacing: 2, children: [meta(a.kind.icon, a.kind.label), meta(Icons.timer_outlined, a.time), meta(Icons.work_outline, a.materials)]),
        const SizedBox(height: 8),
        for (var i = 0; i < a.steps.length; i++)
          Padding(
            padding: const EdgeInsetsDirectional.only(start: 4),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              SizedBox(width: 26, child: Text('${arNum(i + 1)}.', style: bodyStyle(pal.fg, 17.6))),
              Expanded(child: Text(a.steps[i], style: bodyStyle(pal.fg, 17.6))),
            ]),
          ),
        if ((a.url != null && a.url!.isNotEmpty) || context.app.canDeleteActivity(a)) ...[
          const SizedBox(height: 14),
          Wrap(spacing: 12, runSpacing: 12, children: [
            if (a.url != null && a.url!.isNotEmpty) NBtn(label: 'ابدأ النشاط', icon: Icons.open_in_new, kind: BtnKind.accent, small: true, onTap: () => _open(context)),
            if (context.app.canDeleteActivity(a)) NBtn(label: 'احذف النشاط', icon: Icons.delete_outline, small: true, onTap: () => _delete(context)),
          ]),
        ],
      ]),
    );
  }
}

/// مفيش أنشطة للعدد ده لسه
class _Soon extends StatelessWidget {
  const _Soon({this.issue});
  final Issue? issue;

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    final i = issue;
    final String line;
    if (i == null) {
      line = 'أول نشاط جاي قريب.';
    } else if (i.title != 'قريبًا') {
      line = 'أنشطة العدد ${arNum(i.n)}: ${i.title} جاية قريب.';
    } else {
      line = 'أنشطة العدد ${arNum(i.n)} جاية قريب.';
    }
    return DashedBox(
      color: pal.line,
      fill: alpha(pal.card, .5),
      radius: 24,
      child: Container(
        width: double.infinity,
        constraints: const BoxConstraints(minHeight: 220),
        padding: const EdgeInsets.all(32),
        alignment: Alignment.center,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text('انتظرونا', textAlign: TextAlign.center, style: headStyle(pal.fg, 40, height: 1.5)),
          const SizedBox(height: 8),
          Text(line, textAlign: TextAlign.center, style: bodyStyle(pal.muted, 17.6)),
        ]),
      ),
    );
  }
}
