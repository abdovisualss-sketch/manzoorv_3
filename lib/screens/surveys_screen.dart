// الاستبانات: الطالب يجاوب، والرئيس بس ينشر ويشوف النتايج والإحصاء وتحليل الذكاء الاصطناعي
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../config.dart';
import '../theme.dart';
import '../widgets/common.dart';

const _scale = ['غير موافق بشدة', 'غير موافق', 'محايد', 'موافق', 'موافق بشدة'];

/// قوالب جاهزة: اضغط على القالب وعدّل الأسئلة قبل النشر
const _templates = {
  'رضا عن المجلة (موافقة)': 'تصميم المجلة جذاب\nلغة المقالات واضحة وسهلة\nالمحتوى أضاف لي معلومات جديدة عن الإعاقة\nالتنقل بين الصفحات سهل\nأنصح زملائي بقراءتها\n* إيه اقتراحاتك للعدد الجاي؟',
  'تقييم من ١ إلى ٥': '# قيّم تصميم المجلة\n# قيّم جودة المحتوى\n# قيّم سهولة الاستخدام\n# تقييمك العام\n* إيه أكتر حاجة عجبتك؟',
  'نعم / لا': 'هل قرأت العدد الأول؟ | نعم | لا\nهل غيّرت المجلة نظرتك للإعاقة؟ | نعم | إلى حد ما | لا\nهل تحب تشارك في العدد الجاي؟ | نعم | لا',
  'تقييم نشاط أو محاضرة': 'أهداف النشاط كانت واضحة\nالوقت كان مناسب\nاستفدت من النشاط\n# تقييمك العام للنشاط\n* إيه اللي محتاج يتحسن؟',
};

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
  final title = TextEditingController(), questions = TextEditingController();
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

  Future<void> publish() async {
    final qs = [
      for (final line in questions.text.split('\n').map((l) => l.trim()).where((l) => l.isNotEmpty))
        if (line.startsWith('*'))
          {'t': 'text', 'q': line.substring(1).trim()}
        else if (line.startsWith('#'))
          {'t': 'rate', 'q': line.substring(1).trim()}
        else if (line.contains('|'))
          {'t': 'choice', 'q': line.split('|').first.trim(), 'o': line.split('|').skip(1).map((o) => o.trim()).toList()}
        else
          {'t': 'likert', 'q': line}
    ];
    if (title.text.trim().isEmpty || qs.isEmpty) {
      msg = 'اكتب عنوان وسؤال واحد على الأقل';
      return;
    }
    await db.from('surveys').insert({'title': title.text.trim(), 'questions': qs});
    title.clear();
    questions.clear();
    await load();
    msg = 'اتنشر الاستبيان';
  }

  Future<void> send() async {
    final qs = open!['questions'] as List;
    for (var i = 0; i < qs.length; i++) {
      if (qs[i]['t'] != 'text' && answers['$i'] == null) {
        msg = 'جاوب على السؤال رقم ${arNum(i + 1)}';
        return;
      }
    }
    await db.from('survey_responses').insert({'survey_id': open!['id'], 'answers': answers});
    final p = await SharedPreferences.getInstance();
    await p.setBool('survey_${open!['id']}', true);
    open = null;
    msg = 'شكرًا، إجابتك وصلت';
  }

  Future<void> start(Map<String, dynamic> s) async {
    final p = await SharedPreferences.getInstance();
    if (p.getBool('survey_${s['id']}') ?? false) {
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

  Widget bar(Pal pal, String label, int n, int all) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('$label: ${arNum(n)} (${arNum((all == 0 ? 0 : n * 100 / all).round())}٪)', style: bodyStyle(pal.fg, 15)),
        LinearProgressIndicator(value: all == 0 ? 0 : n / all, minHeight: 10, color: pal.coral, backgroundColor: pal.bgAlt),
      ]);

  List<Widget> question(Pal pal, int i, Map q) {
    final head = Padding(padding: const EdgeInsets.only(top: 22, bottom: 8), child: Text('${arNum(i + 1)}. ${q['q']}', style: bodyStyle(pal.fg, 18, w: FontWeight.w700)));
    final numeric = q['t'] == 'likert' || q['t'] == 'rate';
    final options = q['t'] == 'likert'
        ? _scale
        : q['t'] == 'rate'
            ? [for (var n = 1; n <= 5; n++) arNum(n)]
            : (q['o'] as List? ?? []).cast<String>();
    if (!results) {
      return [
        head,
        if (q['t'] == 'text')
          TextField(maxLines: 3, maxLength: 500, onChanged: (v) => answers['$i'] = v, decoration: const InputDecoration(border: OutlineInputBorder()))
        else
          Wrap(spacing: 8, runSpacing: 8, children: [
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
    if (q['t'] == 'text') {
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
      for (var j = 0; j < options.length; j++) bar(pal, options[j], got.where((a) => a == (numeric ? j + 1 : options[j])).length, got.length),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    final owner = context.app.isOwner;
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
                  Text('الفرقة الأولى، تكنولوجيا التعليم، جامعة العاصمة ٢٠٢٦', style: bodyStyle(pal.muted, 15)),
                  for (final x in list)
                    Padding(
                      padding: const EdgeInsets.only(top: 14),
                      child: NBox(
                        radius: 18,
                        shadowColor: pal.y,
                        child: Wrap(spacing: 12, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
                          Text(x['title'] as String, style: bodyStyle(pal.fg, 18, w: FontWeight.w700)),
                          if (x['is_open'] == true) NBtn(label: 'ابدأ', small: true, onTap: busy ? null : () => run(() => start(x))),
                          if (owner) NBtn(label: 'النتائج', small: true, kind: BtnKind.outline, onTap: busy ? null : () => run(() => showResults(x))),
                          if (owner)
                            NBtn(label: x['is_open'] == true ? 'قفل الردود' : 'فتح الردود', small: true, kind: BtnKind.outline, onTap: () => run(() async {
                                  await db.from('surveys').update({'is_open': x['is_open'] != true}).eq('id', x['id']);
                                  await load();
                                })),
                        ]),
                      ),
                    ),
                  if (owner) ...[
                    const SizedBox(height: 32),
                    Text('انشر استبيان جديد', style: headStyle(pal.fg, 22)),
                    Wrap(spacing: 8, runSpacing: 8, children: [
                      for (final t in _templates.entries)
                        ActionChip(
                          label: Text(t.key),
                          onPressed: () {
                            title.text = t.key;
                            questions.text = t.value;
                          },
                        ),
                    ]),
                    TextField(controller: title, decoration: const InputDecoration(labelText: 'عنوان الاستبيان')),
                    const SizedBox(height: 12),
                    TextField(controller: questions, minLines: 6, maxLines: 14, decoration: const InputDecoration(border: OutlineInputBorder(), alignLabelWithHint: true, labelText: 'كل سؤال في سطر', helperText: 'عادي = مقياس خماسي، «سؤال | نعم | لا» = اختيارات، «# سؤال» = تقييم ١–٥، «* سؤال» = مقالي', helperMaxLines: 2)),
                    const SizedBox(height: 12),
                    NBtn(label: 'نشر', loading: busy, onTap: busy ? null : () => run(publish)),
                  ],
                ] else ...[
                  if (showing) Text('عدد الردود: ${arNum(rows.length)}${a == null ? '' : ' | ألفا كرونباخ: ${a.toStringAsFixed(2)}'}', style: bodyStyle(pal.fg, 16)),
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
