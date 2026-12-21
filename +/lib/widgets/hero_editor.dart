// نافذة تعديل غلاف الصفحة الرئيسية (للأدمن بس)
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../services/hero_store.dart';

Future<void> showHeroEditor(BuildContext context) => showDialog<void>(context: context, barrierDismissible: false, builder: (_) => const _HeroEditor());

class _HeroEditor extends StatefulWidget {
  const _HeroEditor();
  @override
  State<_HeroEditor> createState() => _HeroEditorState();
}

class _HeroEditorState extends State<_HeroEditor> {
  late final TextEditingController _badge, _title, _subtitle, _cover;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final c = HeroStore.instance.content.value;
    _badge = TextEditingController(text: c.badge);
    _title = TextEditingController(text: c.title);
    _subtitle = TextEditingController(text: c.subtitle);
    _cover = TextEditingController(text: c.coverUrl);
  }

  @override
  void dispose() {
    _badge.dispose();
    _title.dispose();
    _subtitle.dispose();
    _cover.dispose();
    super.dispose();
  }

  Future<void> _pickCover() async {
    setState(() => _error = null);
    try {
      final x = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 1600, imageQuality: 88);
      if (x == null) return;
      setState(() => _busy = true);
      final bytes = await x.readAsBytes();
      final dot = x.name.lastIndexOf('.');
      final url = await HeroStore.instance.uploadCover(bytes, dot == -1 ? 'jpg' : x.name.substring(dot + 1));
      if (!mounted) return;
      setState(() {
        _cover.text = url;
        _busy = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = 'رفع الصورة فشل: $e';
      });
    }
  }

  void _resetAll() {
    const d = HeroContent.defaults;
    setState(() {
      _badge.text = d.badge;
      _title.text = d.title;
      _subtitle.text = d.subtitle;
      _cover.text = '';
    });
  }

  Future<void> _save() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await HeroStore.instance.save(HeroContent(badge: _badge.text, title: _title.text, subtitle: _subtitle.text, coverUrl: _cover.text));
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = 'الحفظ فشل. اتأكد إنك مسجّل دخول كأدمن.\n$e';
      });
    }
  }

  Widget _field(TextEditingController c, String label, {String? hint, int lines = 1, ValueChanged<String>? onChanged}) => Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: TextField(
          controller: c,
          enabled: !_busy,
          minLines: lines,
          maxLines: lines,
          onChanged: onChanged,
          decoration: InputDecoration(labelText: label, hintText: hint, border: const OutlineInputBorder()),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final url = _cover.text.trim();
    return AlertDialog(
      title: const Text('تعديل غلاف الصفحة الرئيسية'),
      content: SizedBox(
        width: 520,
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            _field(_badge, 'الشارة (فوق العنوان)'),
            _field(_title, 'العنوان', hint: 'الكلمة اللي بين نجمتين بتتلوّن: الاختلاف *لا يعني* العجز.'),
            _field(_subtitle, 'الوصف', lines: 4),
            _field(_cover, 'رابط صورة الغلاف (سيبه فاضي لصورة المجلة الأصلية)', onChanged: (_) => setState(() {})),
            if (url.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 180),
                    child: Image.network(url, fit: BoxFit.contain, errorBuilder: (_, __, ___) => const Text('مش قادر أعرض الصورة دي. اتأكد من الرابط.')),
                  ),
                ),
              ),
            Wrap(spacing: 10, runSpacing: 10, children: [
              OutlinedButton.icon(onPressed: _busy ? null : _pickCover, icon: const Icon(Icons.upload_outlined), label: const Text('ارفع صورة غلاف')),
              TextButton(onPressed: _busy ? null : () => setState(() => _cover.clear()), child: const Text('استخدم صورة المجلة الأصلية')),
            ]),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 14),
                child: Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
              ),
            if (_busy) const Padding(padding: EdgeInsets.only(top: 14), child: LinearProgressIndicator()),
          ]),
        ),
      ),
      actions: [
        TextButton(onPressed: _busy ? null : _resetAll, child: const Text('رجّع الافتراضي')),
        TextButton(onPressed: _busy ? null : () => Navigator.of(context).pop(), child: const Text('إلغاء')),
        FilledButton(onPressed: _busy ? null : _save, child: const Text('حفظ')),
      ],
    );
  }
}
