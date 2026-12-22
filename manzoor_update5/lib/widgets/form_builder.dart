// محرر الاستبيان بأسلوب Google Forms: كل سؤال في كارت
import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../theme.dart';
import 'common.dart';

const _types = {
  'choice': 'اختيار من متعدد',
  'check': 'مربعات اختيار',
  'short': 'إجابة قصيرة',
  'text': 'فقرة',
  'rate': 'مقياس خطي ١–٥',
  'likert': 'مقياس موافقة خماسي',
};

/// القوالب: «#» تقييم، «*» فقرة، «|» اختيارات، والباقي مقياس موافقة
const _platform = 'معايير جودة المنصة';

const _templates = {
  _platform: '@سهولة الاستخدام\nأصل للصفحة اللي عايزها بسرعة\nأسماء الأقسام والأزرار واضحة\nالبحث بيوصلني للنتيجة المطلوبة\nأقدر أستخدم المنصة من غير مساعدة\n'
      '@التصميم والواجهة\nتصميم المنصة متناسق وجذاب\nالخطوط مريحة في القراءة\nالألوان واضحة ومريحة للعين\nالشكل مناسب على الشاشة اللي بستخدمها\n'
      '@جودة المحتوى\nالمعلومات دقيقة وموثوقة\nاللغة بسيطة ومفهومة\nالمحتوى مرتبط بموضوع المجلة\nالمحتوى أضاف لي جديد\n'
      '@الإتاحة\nأدوات الإتاحة سهل أوصلها\nحجم النص والتباين مناسبين لي\nالمنصة مناسبة لذوي الإعاقة\nقاموس المصطلحات ساعدني على الفهم\n'
      '@الأداء التقني\nالصفحات بتفتح بسرعة\nالأزرار والروابط شغالة من غير أخطاء\nالمنصة ثابتة ومش بتقفل فجأة\nالإشعارات بتوصل في وقتها\n'
      '@التفاعل والأنشطة\nتعليمات الأنشطة واضحة\nالأنشطة ساعدتني أطبّق اللي قرأته\nالتفاعل مع المنصة ممتع\n'
      '@الرضا العام\nأنا راضي عن المنصة بشكل عام\nهرجع أستخدم المنصة تاني\nهرشّح المنصة لزمايلي\n'
      '@آراء مفتوحة\n* إيه أكتر حاجة عجبتك في المنصة؟\n* إيه المشكلة اللي قابلتك أو الاقتراح اللي عندك؟',
  'رضا عن المجلة': 'تصميم المجلة جذاب\nلغة المقالات واضحة\nالمحتوى أضاف لي معلومات جديدة\n* إيه اقتراحاتك للعدد الجاي؟',
  'تقييم من ١ إلى ٥': '# قيّم تصميم المجلة\n# قيّم جودة المحتوى\n# تقييمك العام\n* إيه أكتر حاجة عجبتك؟',
  'نعم / لا': 'هل قرأت العدد الأول؟|نعم|لا\nهل تحب تشارك في العدد الجاي؟|نعم|لا',
  'تقييم نشاط': 'أهداف النشاط كانت واضحة\nالوقت كان مناسب\n# تقييمك العام للنشاط\n* إيه اللي محتاج يتحسن؟',
};

Map<String, dynamic> _parse(String l) {
  if (l.startsWith('#') || l.startsWith('*')) return {'t': l[0] == '#' ? 'rate' : 'text', 'q': l.substring(1).trim(), 'r': l[0] == '#'};
  final p = l.split('|');
  return p.length > 1 ? {'t': 'choice', 'q': p.first, 'o': p.sublist(1), 'r': true} : {'t': 'likert', 'q': l, 'r': true};
}

List<Map<String, dynamic>> _fromText(String text) {
  var axis = '';
  final out = <Map<String, dynamic>>[];
  for (final l in text.split('\n')) {
    if (l.startsWith('@')) {
      axis = l.substring(1);
    } else {
      out.add({..._parse(l), if (axis.isNotEmpty) 'a': axis});
    }
  }
  return out;
}

/// نسخة مستقلة عشان التعديل في المحرر ميغيرش القالب المحفوظ
List<Map<String, dynamic>> _copy(List list) => [
      for (final q in list) {...(q as Map).cast<String, dynamic>(), if (q['o'] != null) 'o': [...q['o'] as List]},
    ];

Map<String, dynamic> _blank() => {'t': 'choice', 'q': '', 'o': ['خيار ١', 'خيار ٢'], 'r': false};

class FormBuilder extends StatefulWidget {
  const FormBuilder({super.key, required this.onPublish});
  final Future<bool> Function(String title, List<Map<String, dynamic>> questions) onPublish;
  @override
  State<FormBuilder> createState() => _F();
}

class _F extends State<FormBuilder> {
  final title = TextEditingController();
  var items = <Map<String, dynamic>>[_blank()];
  String error = '';
  bool saving = false;

  final saved = <String, List>{}; // القوالب اللي المشرفين حفظوها أو عدّلوها

  SupabaseQueryBuilder get _table => Supabase.instance.client.from('survey_templates');

  @override
  void initState() {
    super.initState();
    _loadTemplates();
  }

  Future<void> _loadTemplates() async {
    try {
      final rows = await _table.select();
      if (!mounted) return;
      setState(() {
        saved.clear();
        for (final r in rows) {
          saved[r['name'] as String] = r['questions'] as List;
        }
      });
    } catch (_) {
      if (mounted) setState(() => error = 'القوالب المحفوظة ما اتحملتش. اتأكد إنك شغّلت ملف SQL.');
    }
  }

  void _use(String name, List<Map<String, dynamic>> questions) => setState(() {
        title.text = name;
        items = questions;
        error = '';
      });

  Future<void> _saveTemplate() async {
    final name = title.text.trim();
    if (name.isEmpty || items.isEmpty) {
      setState(() => error = 'اكتب اسم القالب في خانة العنوان، وسيب فيه سؤال على الأقل');
      return;
    }
    try {
      await _table.upsert({'name': name, 'questions': items});
      await _loadTemplates();
      if (mounted) showToast(context, 'القالب اتحفظ');
    } catch (_) {
      if (mounted) setState(() => error = 'القالب ما اتحفظش. اتأكد من الصلاحية وملف SQL.');
    }
  }

  Future<void> _deleteTemplate(String name) async {
    try {
      await _table.delete().eq('name', name);
      await _loadTemplates();
    } catch (_) {
      if (mounted) setState(() => error = 'القالب ما اتمسحش');
    }
  }

  bool importing = false;

  /// بيقرا ملف Word بالذكاء الاصطناعي ويحط أسئلته في المحرر للمراجعة قبل النشر
  Future<void> _importWord() async {
    try {
      final f = await FilePicker.pickFile(type: FileType.custom, allowedExtensions: const ['docx']);
      if (f == null || !mounted) return;
      setState(() {
        importing = true;
        error = '';
      });
      final bytes = await f.readAsBytes();
      if (bytes.length > 2 * 1024 * 1024) {
        if (mounted) setState(() => error = 'الملف كبير. أقصى حجم ٢ ميجا.');
        return;
      }
      final r = await Supabase.instance.client.functions.invoke('import-survey', body: {'file': base64Encode(bytes)});
      final data = r.data as Map;
      if (!mounted) return;
      _use(data['title'] as String, _copy(data['questions'] as List));
      showToast(context, 'اتقرا الملف. راجع الأسئلة وبعدين انشر.');
    } catch (e) {
      if (mounted) setState(() => error = 'الملف ما اتقراش: $e');
    } finally {
      if (mounted) setState(() => importing = false);
    }
  }

  bool _hasOptions(Map q) => q['t'] == 'choice' || q['t'] == 'check';

  Future<void> publish() async {
    final bad = title.text.trim().isEmpty ||
        items.isEmpty ||
        items.any((q) => (q['q'] as String).trim().isEmpty || (_hasOptions(q) && ((q['o'] as List).length < 2 || (q['o'] as List).any((o) => (o as String).trim().isEmpty))));
    setState(() => error = bad ? 'اكتب العنوان وكل الأسئلة، والاختيارات اتنين على الأقل' : '');
    if (bad) return;
    setState(() => saving = true);
    final ok = await widget.onPublish(title.text.trim(), items);
    if (!mounted) return;
    setState(() {
      saving = false;
      if (ok) {
        title.clear();
        items = [_blank()];
      }
    });
  }

  Widget card(Pal pal, int i) {
    final q = items[i];
    final options = _hasOptions(q) ? q['o'] as List : const [];
    Widget icon(IconData ic, String tip, VoidCallback? f) => IconButton(icon: Icon(ic), tooltip: tip, onPressed: f);
    void move(int by) => setState(() => items.insert(i + by, items.removeAt(i)));
    return Padding(
      key: ObjectKey(q),
      padding: const EdgeInsets.only(top: 14),
      child: NBox(
        radius: 14,
        shadowColor: pal.y,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          TextFormField(initialValue: q['a'] as String? ?? '', onChanged: (v) => q['a'] = v.trim(), decoration: const InputDecoration(labelText: 'المحور (المعيار)')),
          TextFormField(initialValue: q['q'] as String, onChanged: (v) => q['q'] = v, decoration: const InputDecoration(labelText: 'السؤال', filled: true)),
          DropdownButton<String>(
            value: q['t'] as String,
            isExpanded: true,
            items: [for (final t in _types.entries) DropdownMenuItem(value: t.key, child: Text(t.value))],
            onChanged: (t) => setState(() {
              q['t'] = t;
              if (_hasOptions(q)) q['o'] ??= ['خيار ١', 'خيار ٢'];
            }),
          ),
          for (var j = 0; j < options.length; j++)
            Row(children: [
              Icon(q['t'] == 'check' ? Icons.check_box_outline_blank : Icons.radio_button_unchecked, color: pal.muted),
              const SizedBox(width: 8),
              Expanded(child: TextFormField(key: ValueKey('$j/${options.length}'), initialValue: options[j] as String, onChanged: (v) => options[j] = v)),
              icon(Icons.close, 'شيل الخيار', () => setState(() => options.removeAt(j))),
            ]),
          if (_hasOptions(q)) Align(alignment: AlignmentDirectional.centerStart, child: TextButton(onPressed: () => setState(() => options.add('خيار ${arNum(options.length + 1)}')), child: const Text('إضافة خيار'))),
          const Divider(),
          Wrap(alignment: WrapAlignment.end, crossAxisAlignment: WrapCrossAlignment.center, children: [
            icon(Icons.arrow_upward, 'لفوق', i == 0 ? null : () => move(-1)),
            icon(Icons.arrow_downward, 'لتحت', i == items.length - 1 ? null : () => move(1)),
            icon(Icons.copy_outlined, 'تكرار', () => setState(() => items.insert(i + 1, {...q, if (q['o'] != null) 'o': [...q['o'] as List]}))),
            icon(Icons.delete_outline, 'مسح السؤال', () => setState(() => items.removeAt(i))),
            const Text('مطلوب'),
            Switch(value: q['r'] == true, onChanged: (v) => setState(() => q['r'] = v)),
          ]),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const SizedBox(height: 32),
      Text('انشر استبيان جديد', style: headStyle(pal.fg, 22)),
      Wrap(spacing: 8, runSpacing: 8, children: [
        for (final t in _templates.entries)
          if (!saved.containsKey(t.key)) ActionChip(label: Text(t.key), onPressed: () => _use(t.key, _fromText(t.value))),
        for (final t in saved.entries)
          InputChip(label: Text(t.key), onPressed: () => _use(t.key, _copy(t.value)), onDeleted: () => _deleteTemplate(t.key), deleteButtonTooltipMessage: 'مسح القالب المحفوظ'),
      ]),
      const SizedBox(height: 12),
      NBtn(label: 'استيراد من ملف Word', icon: Icons.upload_file_outlined, kind: BtnKind.outline, loading: importing, onTap: importing ? null : _importWord),
      TextField(controller: title, style: headStyle(pal.fg, 24), decoration: const InputDecoration(labelText: 'عنوان النموذج')),
      for (var i = 0; i < items.length; i++) card(pal, i),
      const SizedBox(height: 12),
      NBtn(label: 'إضافة سؤال', icon: Icons.add_circle_outline, kind: BtnKind.outline, onTap: () => setState(() => items.add(_blank()))),
      if (error.isNotEmpty) Text(error, style: bodyStyle(pal.accent, 15, w: FontWeight.w700)),
      const SizedBox(height: 12),
      NBtn(label: 'حفظ كقالب', icon: Icons.bookmark_add_outlined, kind: BtnKind.outline, onTap: _saveTemplate),
      const SizedBox(height: 12),
      NBtn(label: 'نشر', loading: saving, onTap: saving ? null : publish),
    ]);
  }
}
