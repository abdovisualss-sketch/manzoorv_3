// فورم مصطلحات القاموس: إضافة مصطلح جديد أو تعديل واحد اتضاف قبل كده، ومعاه صورة اختيارية.
// بيظهر للمشرف والرئيس بس (AppController.canManageGlossary)، والتحقق الحقيقي في قاعدة البيانات
// (backend/admin_glossary.sql)، فحتى لو حد فتح الفورم بالعافية السيرفر هيرفض الحفظ.
import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../data/content.dart';
import '../data/glossary.dart';
import '../services/backend.dart';
import '../theme.dart';
import 'common.dart';

/// نافذة تعديل مصطلح (نفس شكل نافذة تعديل المعتقدات)
Future<void> showGlossaryEditor(BuildContext context, GlossaryTerm initial) {
  final pal = context.pal;
  return showDialog<void>(
    context: context,
    builder: (ctx) => Directionality(
      textDirection: TextDirection.rtl,
      child: Dialog(
        backgroundColor: pal.y,
        insetPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 24),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('عدّل المصطلح', style: headStyle(kDeepGreen, 24, height: 1.6)),
              const SizedBox(height: 12),
              GlossaryForm(initial: initial, onDone: () => Navigator.of(ctx).pop()),
            ]),
          ),
        ),
      ),
    ),
  );
}

/// سطر واحد من أول الشرح، لو المشرف سيّب خانة «الملخص» فاضية
String _autoShort(String body) {
  final one = body.replaceAll(RegExp(r'\s+'), ' ').trim();
  final dot = one.indexOf(RegExp(r'[.!؟?]'));
  final first = dot > 0 && dot < 140 ? one.substring(0, dot + 1) : one;
  return first.length <= 140 ? first : '${first.substring(0, 137).trimRight()}…';
}

/// الفورم: بيتستخدم للإضافة (initial = null) وللتعديل (initial = المصطلح)
class GlossaryForm extends StatefulWidget {
  const GlossaryForm({super.key, required this.onDone, this.initial});
  final GlossaryTerm? initial;
  final VoidCallback onDone;
  @override
  State<GlossaryForm> createState() => _GlossaryFormState();
}

class _GlossaryFormState extends State<GlossaryForm> {
  late final TextEditingController _term = TextEditingController(text: widget.initial?.term ?? '');
  late final TextEditingController _english = TextEditingController(text: widget.initial?.english ?? '');
  late final TextEditingController _short = TextEditingController(text: widget.initial?.short ?? '');
  late final TextEditingController _body = TextEditingController(text: widget.initial?.body ?? '');
  late final TextEditingController _example = TextEditingController(text: widget.initial?.example ?? '');
  late final TextEditingController _aliases = TextEditingController(text: (widget.initial?.aliases ?? const <String>[]).join('، '));
  late final TextEditingController _imageAlt = TextEditingController(text: widget.initial?.imageAlt ?? '');
  late GlossaryGroup _group = widget.initial?.group ?? GlossaryGroup.access;
  late String? _image = widget.initial?.imageUrl; // الصورة الحالية (رابط)
  UploadFile? _picked; // صورة جديدة لسه ما اترفعتش
  bool _removed = false, _busy = false;

  @override
  void dispose() {
    for (final c in [_term, _english, _short, _body, _example, _aliases, _imageAlt]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _pickImage() async {
    try {
      // file_picker 12 وما بعده: دوال static (من غير .platform)، والمحتوى بيتقري بـreadAsBytes
      final f = await FilePicker.pickFile(type: FileType.custom, allowedExtensions: const ['jpg', 'jpeg', 'png', 'webp']);
      if (f == null || !mounted) return;
      final bytes = await f.readAsBytes();
      if (!mounted) return;
      setState(() {
        _picked = UploadFile(f.name, bytes);
        _removed = false;
      });
    } catch (_) {
      if (mounted) showToast(context, 'مقدرناش نفتح اختيار الملفات.');
    }
  }

  Future<void> _submit() async {
    final app = context.app;
    final term = _term.text.trim(), body = _body.text.trim();
    if (term.isEmpty || body.isEmpty) {
      showToast(context, 'اكتب المصطلح وشرحه الأول.');
      return;
    }
    String? opt(TextEditingController c) {
      final s = c.text.trim();
      return s.isEmpty ? null : s;
    }

    final short = _short.text.trim().isEmpty ? _autoShort(body) : _short.text.trim();
    final aliases = _aliases.text.split(RegExp(r'[,،\n]')).map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
    final init = widget.initial;
    final t = GlossaryTerm(
      id: init?.id ?? '',
      term: term,
      english: opt(_english),
      group: _group,
      short: short,
      body: body,
      example: opt(_example),
      aliases: aliases,
      imageUrl: _removed ? null : _image,
      imageAlt: opt(_imageAlt),
      custom: true,
    );
    setState(() => _busy = true);
    try {
      await app.saveGlossaryTerm(t, newImage: _picked, removeImage: _removed);
      if (!mounted) return;
      showToast(context, init == null ? 'اتضاف المصطلح.' : 'اتحفظ التعديل.');
      if (init == null) {
        setState(() {
          for (final c in [_term, _english, _short, _body, _example, _aliases, _imageAlt]) {
            c.clear();
          }
          _picked = null;
          _image = null;
          _removed = false;
        });
      }
      widget.onDone();
    } on BackendException catch (e) {
      if (mounted) {
        showToast(
          context,
          switch (e.code) {
            'type' => 'الصورة لازم تكون jpg أو png أو webp.',
            'size' => 'الصورة كبيرة: الحد الأقصى ١٠ ميجا.',
            'forbidden' => 'مش مسموحلك تعدّل. ادخل بحساب المشرف أو الرئيس (وسجّل خروج ودخول تاني لو لسه مدّي الصلاحية دلوقتي).',
            'unsupported' => 'الحفظ محتاج ربط Supabase.',
            _ => 'مقدرناش نحفظ المصطلح. اتأكد من الاتصال وإنك شغّلت admin_glossary.sql وجرّب تاني.',
          },
        );
      }
    } catch (_) {
      if (mounted) showToast(context, 'مقدرناش نحفظ المصطلح. جرّب تاني.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    final editing = widget.initial != null;

    InputDecoration deco({String? hint}) => InputDecoration(
          isDense: true,
          filled: true,
          fillColor: const Color(0xFFFFFAF0),
          hintText: hint,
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
    Widget pill(String t, VoidCallback? f, {IconData? icon, bool outlined = false}) => Tap(
          onTap: f,
          label: t,
          builder: (c, s) => AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 10),
            decoration: BoxDecoration(
              color: outlined ? const Color(0xFFFFFAF0) : (f == null ? pal.muted : (s.hover ? pal.g2 : kDeepGreen)),
              borderRadius: BorderRadius.circular(99),
              border: outlined ? Border.all(color: kDeepGreen, width: 3) : null,
            ),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              if (icon != null) ...[Icon(icon, size: 18, color: outlined ? kDeepGreen : pal.y), const SizedBox(width: 6)],
              Text(t, style: bodyStyle(outlined ? kDeepGreen : pal.y, 16, w: FontWeight.w700, height: 1.5)),
            ]),
          ),
        );

    // معاينة الصورة: الجديدة اللي اتختارت، أو الحالية، أو مفيش
    final Widget? preview = _picked != null
        ? Image.memory(_picked!.bytes, fit: BoxFit.cover, width: double.infinity)
        : (!_removed && _image != null ? coverImage(_image!, width: double.infinity, fit: BoxFit.cover, excludeFromSemantics: true) : null);
    final hasImage = preview != null;

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      lbl('المصطلح', TextField(controller: _term, enabled: !_busy, style: inStyle, decoration: deco(hint: 'مثلًا: التصميم الشامل'))),
      lbl(
        'المقابل الإنجليزي (اختياري)',
        TextField(controller: _english, enabled: !_busy, style: inStyle, textDirection: TextDirection.ltr, decoration: deco(hint: 'Universal Design')),
      ),
      lbl(
        'المجال',
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(color: const Color(0xFFFFFAF0), borderRadius: BorderRadius.circular(14), border: Border.all(color: kDeepGreen, width: 3)),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<GlossaryGroup>(
              value: _group,
              isExpanded: true,
              dropdownColor: const Color(0xFFFFFAF0),
              style: inStyle,
              items: [for (final g in GlossaryGroup.values) DropdownMenuItem(value: g, child: Text(g.label, style: inStyle))],
              onChanged: _busy ? null : (v) => setState(() => _group = v ?? _group),
            ),
          ),
        ),
      ),
      lbl('الشرح', TextField(controller: _body, enabled: !_busy, style: inStyle, minLines: 4, maxLines: 10, decoration: deco())),
      lbl(
        'الملخص في سطر (اختياري)',
        TextField(controller: _short, enabled: !_busy, style: inStyle, minLines: 1, maxLines: 3, decoration: deco(hint: 'لو سيبته فاضي هنأخده من أول الشرح')),
      ),
      lbl('مثال (اختياري)', TextField(controller: _example, enabled: !_busy, style: inStyle, minLines: 2, maxLines: 5, decoration: deco())),
      lbl(
        'صيغ تانية للمصطلح (اختياري)',
        TextField(controller: _aliases, enabled: !_busy, style: inStyle, decoration: deco(hint: 'افصل بينها بفاصلة. بتتلقط في الكلام وتبقى قابلة للضغط')),
      ),
      lbl(
        'صورة المصطلح (اختياري)',
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(
            constraints: const BoxConstraints(maxWidth: 320),
            decoration: BoxDecoration(color: const Color(0xFFFFFAF0), borderRadius: BorderRadius.circular(14), border: Border.all(color: kDeepGreen, width: 3)),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(11),
              child: AspectRatio(
                aspectRatio: 16 / 10,
                child: hasImage
                    ? preview
                    : Center(
                        child: Column(mainAxisSize: MainAxisSize.min, children: [
                          const Icon(Icons.image_outlined, size: 34, color: kDeepGreen),
                          const SizedBox(height: 4),
                          Text('من غير صورة', style: bodyStyle(kDeepGreen, 14.5, w: FontWeight.w600, height: 1.5)),
                        ]),
                      ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Wrap(spacing: 12, runSpacing: 8, children: [
            pill(hasImage ? 'غيّر الصورة' : 'اختار صورة', _busy ? null : _pickImage, icon: Icons.upload_file_outlined, outlined: true),
            if (hasImage)
              pill(
                'شيل الصورة',
                _busy
                    ? null
                    : () => setState(() {
                          _picked = null;
                          _removed = true;
                        }),
                outlined: true,
              ),
          ]),
        ]),
      ),
      if (hasImage)
        lbl(
          'وصف الصورة لقارئ الشاشة (مهم للإتاحة)',
          TextField(controller: _imageAlt, enabled: !_busy, style: inStyle, minLines: 1, maxLines: 3, decoration: deco(hint: 'لو فاضي هنستخدم اسم المصطلح')),
        ),
      const SizedBox(height: 4),
      Align(alignment: AlignmentDirectional.centerStart, child: pill(_busy ? 'جاري الحفظ...' : (editing ? 'احفظ التعديل' : 'أضف المصطلح'), _busy ? null : _submit)),
      const SizedBox(height: 10),
      Text(
        editing ? 'التعديل بيظهر لكل الزوار فورًا.' : 'المصطلح بيظهر لكل الزوار فورًا في القاموس، وبيتلقط في أي نص فيه الكلمة دي.',
        style: bodyStyle(kDeepGreen, 14.5, w: FontWeight.w600, height: 1.7),
      ),
    ]);
  }
}
