// الاستبانات: الطالب يجاوب، والرئيس بس ينشر ويشوف النتايج والإحصاء وتحليل الذكاء الاصطناعي
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../config.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/form_builder.dart';

const _scale = ['غير موافق بشدة', 'غير موافق', 'محايد', 'موافق', 'موافق بشدة'];

class SurveysScreen extends StatefulWidget {
  const SurveysScreen({super.key});
  @override
  State<SurveysScreen> createState() => _S();
}

class _S extends State<SurveysScreen> {
  SupabaseClient get db => Supabase.instance.client;
  List<Map<String, dynamic>> list = [], rows = [];
  Map<String, dynamic>? open;
  final answers = <String, dynamic>{};
  bool results = false, busy = false;
  String msg = '', ai = '';

  @override
  void initState() {
    super.initState();
    if (kBackendOn) run(load);
  }

  Future<void> run(Future<void> Function() f) async {
    setState(() {
      busy = true;
      msg = '';
    });
    try {
      await f();
    } catch (e) {
      msg = 'حصلت مشكلة: $e';
    }
    if (mounted) setState(() => busy = false);
  }

  Future<void> load() async => list = await db.from('surveys').select().order('created_at', ascending: false);

  Future<bool> publish(String title, List<Map<String, dynamic>> qs) async {
    var ok = false;
    await run(() async {
      await db.from('surveys').insert({'title': title, 'questions': qs});
      ok = true;
      await load();
      msg = 'اتنشر الاستبيان';
    });
    return ok;
  }

  Future<void> remove(Map<String, dynamic> s) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('مسح الاستبيان؟'),
        content: Text('هيتمسح «${s['title']}» بكل الردود اللي عليه، ومش هينفع ترجّعه.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('إلغاء')),
          TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('امسح')),
        ],
      ),
    );
    if (ok != true) return;
    await db.from('surveys').delete().eq('id', s['id']);
    await load();
    msg = 'اتمسح الاستبيان';
  }

  Future<void> send() async {
    final qs = open!['questions'] as List;
    for (var i = 0; i < qs.length; i++) {
      final v = answers['$i'];
      if ((qs[i]['r'] ?? qs[i]['t'] != 'text') == true && (v == null || (v is String && v.trim().isEmpty) || (v is List && v.isEmpty))) {
        msg = 'جاوب على السؤال رقم ${arNum(i + 1)}';
        return;
      }
    }
    final key = 'survey_${open!['id']}_${context.app.user?.email}';
    await db.from('survey_responses').insert({'survey_id': open!['id'], 'answers': answers});
    final p = await SharedPreferences.getInstance();
    await p.setBool(key, true);
    open = null;
    msg = 'شكرًا، إجابتك وصلت';
  }

  Future<void> start(Map<String, dynamic> s) async {
    // الإجابة للمسجّلين بس: الزائر يروح يسجّل ويرجع للاستبيانات
    if (context.app.user == null) {
      goTo(context, '/login', args: '/surveys');
      return;
    }
    final key = 'survey_${s['id']}_${context.app.user!.email}';
    final p = await SharedPreferences.getInstance();
    if (p.getBool(key) ?? false) {
      msg = 'أنت جاوبت على الاستبيان ده قبل كده';
      return;
    }
    answers.clear();
    results = false;
    open = s;
  }

  Future<void> showResults(Map<String, dynamic> s) async {
    rows = await db.from('survey_responses').select().eq('survey_id', s['id']).limit(1000);
    ai = '';
    results = true;
    open = s;
  }

  Future<void> analyze() async {
    final r = await db.functions.invoke('analyze-survey', body: {'survey_id': open!['id']});
    ai = (r.data as Map)['analysis'] as String;
  }

  double _var(List<num> x) {
    final m = x.reduce((a, b) => a + b) / x.length;
    return x.fold<double>(0, (s, v) => s + (v - m) * (v - m)) / (x.length - 1);
  }

  /// معامل ألفا كرونباخ لأسئلة المقياس (ثبات الاستبيان)
  double? alphaCronbach(List qs) {
    final ids = [for (var i = 0; i < qs.length; i++) if (qs[i]['t'] == 'likert') '$i'];
    final full = rows.map((r) => r['answers'] as Map).where((a) => ids.every((i) => a[i] != null)).toList();
    if (ids.length < 2 || full.length < 2) return null;
    final total = _var([for (final a in full) ids.fold<num>(0, (s, i) => s + (a[i] as num))]);
    if (total == 0) return null;
    final items = ids.fold<double>(0, (s, i) => s + _var([for (final a in full) a[i] as num]));
    return ids.length / (ids.length - 1) * (1 - items / total);
  }

  /// متوسط كل محور (معيار) من أسئلة مقياس الموافقة
  List<Widget> axisMeans(Pal pal, List qs) {
    final byAxis = <String, List<num>>{};
    for (var i = 0; i < qs.length; i++) {
      final axis = qs[i]['a'] as String? ?? '';
      if (axis.isEmpty || qs[i]['t'] != 'likert') continue;
      for (final r in rows) {
        final v = (r['answers'] as Map)['$i'];
        if (v is num) byAxis.putIfAbsent(axis, () => []).add(v);
      }
    }
    return [
      for (final e in byAxis.entries)
        Text('${e.key}: المتوسط ${(e.value.reduce((a, b) => a + b) / e.value.length).toStringAsFixed(2)} من ٥', style: bodyStyle(pal.fg, 16, w: FontWeight.w700)),
    ];
  }

  /// أقل ٣ بنود في المتوسط: ابدأ التظبيط بيها
  List<Widget> weakest(Pal pal, List qs) {
    final m = <MapEntry<String, double>>[];
    for (var i = 0; i < qs.length; i++) {
      if (qs[i]['t'] != 'likert' && qs[i]['t'] != 'rate') continue;
      final x = [for (final r in rows) if ((r['answers'] as Map)['$i'] is num) (r['answers'] as Map)['$i'] as num];
      if (x.isNotEmpty) m.add(MapEntry(qs[i]['q'] as String, x.reduce((a, b) => a + b) / x.length));
    }
    m.sort((a, b) => a.value.compareTo(b.value));
    return [
      if (m.isNotEmpty) Text('أقل ٣ بنود (ابدأ بيها)', style: headStyle(pal.fg, 20)),
      for (final e in m.take(3)) Text('• ${e.key}: ${e.value.toStringAsFixed(2)} من ٥', style: bodyStyle(pal.fg, 15)),
    ];
  }

  /// اللي جاوبوا (الاسم والإيميل بيتسجلوا من backend/survey_people.sql)
  List<Widget> people(Pal pal) => [
        if (rows.isNotEmpty) Text('اللي جاوبوا', style: headStyle(pal.fg, 20)),
        for (final r in rows)
          SelectableText('• ${r['user_name'] ?? 'زائر'}  ${r['user_email'] ?? ''}  ${'${r['created_at'] ?? ''}'.split('T').first}', style: bodyStyle(pal.fg, 15)),
      ];

  Widget bar(Pal pal, String label, int n, int all) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('$label: ${arNum(n)} (${arNum((all == 0 ? 0 : n * 100 / all).round())}٪)', style: bodyStyle(pal.fg, 15)),
        LinearProgressIndicator(value: all == 0 ? 0 : n / all, minHeight: 10, color: pal.coral, backgroundColor: pal.bgAlt),
      ]);

  List<Widget> question(Pal pal, int i, Map q) {
    final axis = q['a'] as String? ?? '';
    final qs = open!['questions'] as List;
    final newAxis = axis.isNotEmpty && (i == 0 || (qs[i - 1]['a'] ?? '') != axis);
    final head = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (newAxis) Padding(padding: const EdgeInsets.only(top: 28), child: Text(axis, style: headStyle(pal.fg, 22))),
      Padding(padding: const EdgeInsets.only(top: 22, bottom: 8), child: Text('${arNum(i + 1)}. ${q['q']}', style: bodyStyle(pal.fg, 18, w: FontWeight.w700))),
    ]);
    final numeric = q['t'] == 'likert' || q['t'] == 'rate';
    final options = q['t'] == 'likert'
        ? _scale
        : q['t'] == 'rate'
            ? [for (var n = 1; n <= 5; n++) arNum(n)]
            : (q['o'] as List? ?? []).cast<String>();
    if (!results) {
      return [
        head,
        if (q['t'] == 'text' || q['t'] == 'short')
          TextField(maxLines: q['t'] == 'short' ? 1 : 3, maxLength: 500, onChanged: (v) => answers['$i'] = v, decoration: const InputDecoration(border: OutlineInputBorder()))
        else
          Wrap(spacing: 8, runSpacing: 8, children: [
            if (q['t'] == 'check')
              for (final o in options)
                FilterChip(
                  label: Text(o),
                  selected: (answers['$i'] as List? ?? []).contains(o),
                  onSelected: (on) => setState(() => answers['$i'] = [...(answers['$i'] as List? ?? []).where((x) => x != o), if (on) o]),
                )
            else
            for (var j = 0; j < options.length; j++)
              ChoiceChip(
                label: Text(options[j]),
                selected: answers['$i'] == (numeric ? j + 1 : options[j]),
                onSelected: (_) => setState(() => answers['$i'] = numeric ? j + 1 : options[j]),
              ),
          ]),
      ];
    }
    final got = [for (final r in rows) if ((r['answers'] as Map)['$i'] != null) (r['answers'] as Map)['$i']];
    if (q['t'] == 'text' || q['t'] == 'short') {
      return [head, for (final t in got) Text('• $t', style: bodyStyle(pal.fg, 15))];
    }
    String stats = '';
    if (numeric && got.isNotEmpty) {
      final x = got.cast<num>();
      final m = x.reduce((a, b) => a + b) / x.length;
      final sd = x.length < 2 ? 0.0 : math.sqrt(_var(x));
      stats = 'المتوسط ${m.toStringAsFixed(2)} | الانحراف المعياري ${sd.toStringAsFixed(2)} | الوزن النسبي ${(m * 20).round()}٪ ';
      if (q['t'] == 'likert') stats += ' | الاتجاه: ${_scale[((m - 1) / .8).floor().clamp(0, 4)]}';
    }
    return [
      head,
      if (stats.isNotEmpty) Text(stats, style: bodyStyle(pal.muted, 14)),
      for (var j = 0; j < options.length; j++) bar(pal, options[j], got.where((a) => a is List ? a.contains(options[j]) : a == (numeric ? j + 1 : options[j])).length, got.length),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    final owner = context.app.isStaff; // الإدارة والنتايج للرئيس والمشرفين، والباقي يجاوب بس
    final s = open;
    final showing = results && owner;
    final a = s != null && showing ? alphaCronbach(s['questions'] as List) : null;
    return SiteScaffold(page: 'surveys', children: [
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 44),
        child: W(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text(s?['title'] as String? ?? 'استبانات منظور', style: headStyle(pal.fg, 28)),
                if (!kBackendOn) Text('الاستبانات محتاجة اتصال Supabase', style: bodyStyle(pal.fg, 16)),
                if (msg.isNotEmpty) Text(msg, style: bodyStyle(pal.accent, 16, w: FontWeight.w700)),
                if (busy) const LinearProgressIndicator(),
                if (s == null) ...[
                  Text('الفرقة الرابعة، تكنولوجيا التعليم، جامعة العاصمة ٢٠٢٦/٢٠٢٧', style: bodyStyle(pal.muted, 15)),
                  for (final x in list)
                    Padding(
                      padding: const EdgeInsets.only(top: 14),
                      child: NBox(
                        radius: 18,
                        shadowColor: pal.y,
                        child: Wrap(spacing: 12, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
                          Text(x['title'] as String, style: bodyStyle(pal.fg, 18, w: FontWeight.w700)),
                          if (x['is_open'] != true) Text('(الردود مقفولة)', style: bodyStyle(pal.muted, 14)),
                          if (owner) NBtn(label: 'مسح', icon: Icons.delete_outline, small: true, kind: BtnKind.outline, onTap: busy ? null : () => run(() => remove(x))),
                          if (x['is_open'] == true) NBtn(label: context.app.user == null ? 'سجّل دخولك وجاوب' : 'ابدأ', small: true, onTap: busy ? null : () => run(() => start(x))),
                          if (owner) NBtn(label: 'النتائج', small: true, kind: BtnKind.outline, onTap: busy ? null : () => run(() => showResults(x))),
                          if (owner)
                            NBtn(label: x['is_open'] == true ? 'قفل الردود' : 'فتح الردود', small: true, kind: BtnKind.outline, onTap: () => run(() async {
                                  await db.from('surveys').update({'is_open': x['is_open'] != true}).eq('id', x['id']);
                                  await load();
                                })),
                        ]),
                      ),
                    ),
                  if (owner) FormBuilder(onPublish: publish),
                ] else ...[
                  if (showing) Text('عدد الردود: ${arNum(rows.length)}${a == null ? '' : ' | ألفا كرونباخ: ${a.toStringAsFixed(2)}'}', style: bodyStyle(pal.fg, 16)),
                  if (showing) ...axisMeans(pal, s['questions'] as List),
                  if (showing) ...weakest(pal, s['questions'] as List),
                  if (showing) ...people(pal),
                  if (!results && context.app.user != null) Text('اسمك وإيميلك بيتسجلوا مع إجابتك', style: bodyStyle(pal.muted, 14)),
                  for (var i = 0; i < (s['questions'] as List).length; i++) ...question(pal, i, (s['questions'] as List)[i] as Map),
                  const SizedBox(height: 24),
                  if (!results) NBtn(label: 'إرسال إجابتي', loading: busy, onTap: busy ? null : () => run(send)),
                  if (showing) NBtn(label: 'حلّل الإجابات بالذكاء الاصطناعي', loading: busy, onTap: busy || rows.isEmpty ? null : () => run(analyze)),
                  if (ai.isNotEmpty && showing) SelectableText(ai, style: bodyStyle(pal.fg, 16)),
                  const SizedBox(height: 12),
                  NBtn(label: 'رجوع', kind: BtnKind.outline, small: true, onTap: () => setState(() {
                        open = null;
                        results = false;
                        msg = '';
                      })),
                ],
              ]),
            ),
          ),
        ),
      ),
    ]);
  }
}
