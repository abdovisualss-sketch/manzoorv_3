// صفحة «خدعولك فقالوا» (كانت قسم في الرئيسية)
// + للمشرف: إضافة معتقد وحقيقته وصورته، وتعديله، وحذفه (محتاج Supabase: backend/admin_myths.sql)
import 'dart:math';

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../data/content.dart';
import '../services/backend.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/fx.dart';
import '../widgets/page_hero.dart';

class MythsScreen extends StatelessWidget {
  const MythsScreen({super.key});

  @override
  Widget build(BuildContext context) => const SiteScaffold(
        page: 'myths',
        children: [
          PageHero(
            kicker: 'الباب الثالث',
            title: '*خدعولك* فقالوا',
            body: 'في كل عدد خمس جمل بنسمعها كتير. اختار العدد، دوس على الكارت واقلبه تعرف الحقيقة.',
            fan: ['assets/images/c3.jpg', 'assets/images/c4.jpg', 'assets/images/c5.jpg'],
          ),
          _Myths(),
        ],
      );
}

class _Myths extends StatefulWidget {
  const _Myths();
  @override
  State<_Myths> createState() => _MythsState();
}

class _MythsState extends State<_Myths> {
  int _issue = 1; // العدد المعروض (الأول أول ما تفتح الصفحة)

  // الكارت بيتشال من الشاشة أول ما المعتقد يتحذف، فالرسالة بتطلع من هنا (الصفحة نفسها لسه موجودة)
  void _toast(String t) {
    if (mounted) showToast(context, t);
  }

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    final issues = app.issues;
    final myths = app.mythsFor(_issue);
    final issue = issues.firstWhere((i) => i.n == _issue, orElse: () => issues.first);
    return Section(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _IssuePicker(issues: issues, selected: _issue, onPick: (n) => setState(() => _issue = n)),
        const SizedBox(height: 32),
        // الـ key بيخلّي الكروت تتبني من جديد (وتتكرّر حركة الظهور) لما تبدّل العدد
        KeyedSubtree(
          key: ValueKey(_issue),
          child: myths.isEmpty
              ? _Soon(issue: issue)
              : AutoGrid(minWidth: 250, gap: 22, fit: true, children: [
                  for (var i = 0; i < myths.length; i++)
                    Reveal(
                      // الـ key بيمنع كارت يورّث حالة «مقلوب» لكارت تاني بعد الحذف أو التعديل
                      key: ValueKey('${myths[i].slot ?? myths[i].id ?? i}|${myths[i].claim}|${myths[i].image}'),
                      delayMs: (i % 3) * 80,
                      child: _FlipCard(myths[i], toast: _toast),
                    ),
                ]),
        ),
        // الإضافة والتعديل والحذف للمشرف بس (ومع Supabase بس). الحماية الحقيقية في سياسات RLS مش هنا.
        if (app.canManageMyths) ...[
          const SizedBox(height: 44),
          _AddMythPanel(issue: _issue),
        ],
      ]),
    );
  }
}

/// أزرار اختيار العدد
class _IssuePicker extends StatelessWidget {
  const _IssuePicker({required this.issues, required this.selected, required this.onPick});
  final List<Issue> issues;
  final int selected;
  final ValueChanged<int> onPick;

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    return Wrap(spacing: 10, runSpacing: 10, children: [
      for (final i in issues)
        Tap(
          onTap: () => onPick(i.n),
          label: 'العدد ${arNum(i.n)}',
          selected: i.n == selected,
          builder: (c, s) {
            final on = i.n == selected;
            return AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
              decoration: BoxDecoration(
                color: on ? pal.accent : (s.hover ? alpha(pal.fg, .08) : const Color(0x00000000)),
                borderRadius: BorderRadius.circular(99),
                border: Border.all(color: on ? pal.accent : pal.line, width: 2.5),
              ),
              child: Text('العدد ${arNum(i.n)}', style: bodyStyle(on ? pal.onAccent : pal.fg, 16, w: FontWeight.w700, height: 1.5)),
            );
          },
        ),
    ]);
  }
}

/// العدد اللي لسه مفاهيمه ماطلعتش
class _Soon extends StatelessWidget {
  const _Soon({required this.issue});
  final Issue issue;

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    final named = issue.title != 'قريبًا';
    final where = named ? 'العدد ${arNum(issue.n)}: ${issue.title}' : 'العدد ${arNum(issue.n)}';
    return Reveal(
      delayMs: 0,
      child: DashedBox(
        color: pal.line,
        fill: alpha(pal.card, .5),
        radius: 24,
        child: Container(
          width: double.infinity,
          constraints: const BoxConstraints(minHeight: 260),
          padding: const EdgeInsets.all(32),
          alignment: Alignment.center,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text('انتظرونا', textAlign: TextAlign.center, style: headStyle(pal.fg, 44, height: 1.5)),
            const SizedBox(height: 8),
            Text('خمس جمل جديدة بنفكّكها في $where.', textAlign: TextAlign.center, style: bodyStyle(pal.muted, 17.6)),
          ]),
        ),
      ),
    );
  }
}

class _FlipCard extends StatefulWidget {
  const _FlipCard(this.m, {required this.toast});
  final Myth m;
  final void Function(String) toast;
  @override
  State<_FlipCard> createState() => _FlipCardState();
}

class _FlipCardState extends State<_FlipCard> {
  bool _flipped = false;

  /// تعديل المعتقد في نافذة (نفس فورم الإضافة، بس معبّي ببياناته)
  Future<void> _edit(BuildContext context) async {
    final pal = context.pal;
    await showDialog<void>(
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
                Text('عدّل المعتقد', style: headStyle(kDeepGreen, 24, height: 1.6)),
                const SizedBox(height: 12),
                _MythForm(issue: widget.m.issue, initial: widget.m, onDone: () => Navigator.of(ctx).pop()),
              ]),
            ),
          ),
        ),
      ),
    );
  }

  /// حذف المعتقد بعد تأكيد
  Future<void> _delete(BuildContext context) async {
    final app = context.app;
    final pal = context.pal;
    final m = widget.m;
    final toast = widget.toast;
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          backgroundColor: pal.card,
          title: Text('حذف المعتقد؟', style: headStyle(pal.fg, 24, height: 1.5)),
          content: Text('هيتشال «${m.claim}» من العدد ${arNum(m.issue)} لكل الزوار.', style: bodyStyle(pal.fg, 17, height: 1.7)),
          actions: [
            TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: Text('إلغاء', style: bodyStyle(pal.fg, 16, w: FontWeight.w700, height: 1.5))),
            TextButton(onPressed: () => Navigator.of(ctx).pop(true), child: Text('احذف', style: bodyStyle(const Color(0xFFD64545), 16, w: FontWeight.w800, height: 1.5))),
          ],
        ),
      ),
    );
    if (yes != true) return;
    try {
      await app.deleteMyth(m);
      toast('اتحذف المعتقد.');
    } on BackendException catch (e) {
      toast(e.code == 'forbidden' ? 'مش مسموحلك تحذف. ادخل بحساب المشرف.' : 'مقدرناش نحذف المعتقد. جرّب تاني.');
    } catch (_) {
      toast('مقدرناش نحذف المعتقد. جرّب تاني.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    final m = widget.m;
    final img = m.image;
    Widget face(Color bg, Widget child) => Container(
          constraints: const BoxConstraints(minHeight: 290),
          padding: const EdgeInsets.all(26),
          alignment: Alignment.centerRight,
          decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(24), border: Border.all(color: pal.line, width: 3)),
          child: child,
        );
    final front = face(
      pal.accent,
      Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (img != null) ...[
          // نحجز مساحة الصورة قبل ما تنزل عشان الكارت ميقفزش
          ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: AspectRatio(aspectRatio: 16 / 10, child: coverImage(img, width: double.infinity, fit: BoxFit.cover, excludeFromSemantics: true)),
          ),
          const SizedBox(height: 16),
        ],
        Text('«${m.claim}»', style: headStyle(pal.onAccent, 27.2, height: 1.6)),
        const SizedBox(height: 14),
        Text('دوس واقلب ↻', style: bodyStyle(pal.onAccent, 15.2, w: FontWeight.w700, height: 1.6)),
      ]),
    );
    final back = face(
      pal.y,
      Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('الحقيقة', style: headStyle(kDeepGreen, 27.2, height: 1.45)),
        Text(m.truth, style: bodyStyle(kDeepGreen, 17.3, w: FontWeight.w500, height: 1.85)),
      ]),
    );
    final card = Tap(
      onTap: () => setState(() => _flipped = !_flipped),
      label: m.claim,
      selected: _flipped,
      radius: 24,
      builder: (c, s) => Stack(children: [
        // بنحجز مكان أطول وجه عشان الكارت ما يتغيّرش حجمه وقت القلب
        Opacity(opacity: 0, child: ExcludeSemantics(child: IgnorePointer(child: front))),
        Opacity(opacity: 0, child: ExcludeSemantics(child: IgnorePointer(child: back))),
        Positioned.fill(
          child: TweenAnimationBuilder<double>(
            tween: Tween(end: _flipped ? 1.0 : 0.0),
            duration: context.reduceMotion ? Duration.zero : const Duration(milliseconds: 700),
            curve: Curves.ease,
            builder: (c, t, _) {
              final angle = t * pi;
              return Transform(
                alignment: Alignment.center,
                transform: Matrix4.identity()
                  ..setEntry(3, 2, .001)
                  ..rotateY(angle),
                child: t < .5 ? front : Transform(alignment: Alignment.center, transform: Matrix4.rotationY(pi), child: back),
              );
            },
          ),
        ),
      ]),
    );
    if (!context.app.canManageMyths) return card;
    // أزرار المشرف تحت الكارت (برا منطقة القلب عشان الضغط عليها ميقلبش الكارت)
    return Column(children: [
      Expanded(child: card),
      const SizedBox(height: 14),
      Align(
        alignment: AlignmentDirectional.centerStart,
        child: Wrap(spacing: 10, runSpacing: 10, children: [
          NBtn(label: 'عدّل', icon: Icons.edit_outlined, kind: BtnKind.yellow, small: true, onTap: () => _edit(context)),
          NBtn(label: 'احذف', icon: Icons.delete_outline, small: true, onTap: () => _delete(context)),
        ]),
      ),
    ]);
  }
}

// ===== إضافة معتقد جديد (للمشرف بس) =====
class _AddMythPanel extends StatefulWidget {
  const _AddMythPanel({required this.issue});
  final int issue;
  @override
  State<_AddMythPanel> createState() => _AddMythPanelState();
}

class _AddMythPanelState extends State<_AddMythPanel> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
      decoration: BoxDecoration(color: pal.y, borderRadius: BorderRadius.circular(24)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Tap(
          onTap: () => setState(() => _open = !_open),
          label: 'أضف معتقد جديد',
          selected: _open,
          radius: 12,
          builder: (c, s) => Text('＋ أضف معتقد جديد', style: headStyle(kDeepGreen, 24, height: 1.6)),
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
                    // الـ key بيخلّي خانة العدد تمشي مع العدد المختار فوق
                    child: _MythForm(key: ValueKey('add-${widget.issue}'), issue: widget.issue, onDone: () {}),
                  ),
                ),
        ),
      ]),
    );
  }
}

/// فورم المعتقد: بيتستخدم للإضافة (initial = null) وللتعديل (initial = المعتقد)
class _MythForm extends StatefulWidget {
  const _MythForm({super.key, required this.issue, required this.onDone, this.initial});
  final int issue;
  final Myth? initial;
  final VoidCallback onDone;
  @override
  State<_MythForm> createState() => _MythFormState();
}

class _MythFormState extends State<_MythForm> {
  late int _n = widget.initial?.issue ?? widget.issue;
  late final TextEditingController _claim = TextEditingController(text: widget.initial?.claim ?? '');
  late final TextEditingController _truth = TextEditingController(text: widget.initial?.truth ?? '');
  late String? _image = widget.initial?.image; // الصورة الحالية (رابط أو asset)
  UploadFile? _picked; // صورة جديدة لسه ما اترفعتش
  bool _removed = false, _busy = false;

  @override
  void dispose() {
    _claim.dispose();
    _truth.dispose();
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
    final claim = _claim.text.trim(), truth = _truth.text.trim();
    if (claim.isEmpty || truth.isEmpty) {
      showToast(context, 'اكتب المعتقد والحقيقة الأول.');
      return;
    }
    final init = widget.initial;
    final m = Myth(claim, truth, id: init?.id, issue: _n, image: _removed ? null : _image, slot: init?.slot);
    setState(() => _busy = true);
    try {
      await app.saveMyth(m, newImage: _picked, removeImage: _removed);
      if (!mounted) return;
      showToast(context, init == null ? 'اتضاف المعتقد.' : 'اتحفظ التعديل.');
      if (init == null) {
        setState(() {
          _claim.clear();
          _truth.clear();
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
            'forbidden' => 'مش مسموحلك تعدّل. ادخل بحساب المشرف (وسجّل خروج ودخول تاني لو لسه مشغّل admin_setup.sql).',
            'unsupported' => 'الحفظ محتاج ربط Supabase.',
            _ => 'مقدرناش نحفظ المعتقد. اتأكد من الاتصال وإنك شغّلت admin_myths.sql وجرّب تاني.',
          },
        );
      }
    } catch (_) {
      if (mounted) showToast(context, 'مقدرناش نحفظ المعتقد. جرّب تاني.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    final editing = widget.initial != null;
    // معتقد جوه الكود مربوط بعدده (slot)، فمينفعش يتنقل لعدد تاني
    final lockIssue = widget.initial?.slot != null;
    final issues = context.app.issues;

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
      lbl(
        'العدد',
        Opacity(
          opacity: lockIssue ? .6 : 1,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(color: const Color(0xFFFFFAF0), borderRadius: BorderRadius.circular(14), border: Border.all(color: kDeepGreen, width: 3)),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<int>(
                value: issues.any((i) => i.n == _n) ? _n : issues.first.n,
                isExpanded: true,
                dropdownColor: const Color(0xFFFFFAF0),
                style: inStyle,
                items: [for (final i in issues) DropdownMenuItem(value: i.n, child: Text('العدد ${arNum(i.n)}', style: inStyle))],
                onChanged: _busy || lockIssue ? null : (v) => setState(() => _n = v ?? _n),
              ),
            ),
          ),
        ),
      ),
      lbl('المعتقد (الجملة اللي بيقولوها)', TextField(controller: _claim, enabled: !_busy, style: inStyle, minLines: 1, maxLines: 3, decoration: deco().copyWith(hintText: 'حرام ربنا يعوضه!'))),
      lbl('الحقيقة', TextField(controller: _truth, enabled: !_busy, style: inStyle, minLines: 4, maxLines: 8, decoration: deco())),
      lbl(
        'صورة المعتقد (اختياري)',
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
            if (hasImage) pill('شيل الصورة', _busy ? null : () => setState(() { _picked = null; _removed = true; }), outlined: true),
          ]),
        ]),
      ),
      const SizedBox(height: 4),
      Align(alignment: AlignmentDirectional.centerStart, child: pill(_busy ? 'جاري الحفظ...' : (editing ? 'احفظ التعديل' : 'أضف المعتقد'), _busy ? null : _submit)),
      const SizedBox(height: 10),
      Text(
        editing ? 'التعديل بيظهر لكل الزوار فورًا.' : 'المعتقد بيظهر لكل الزوار فورًا في العدد اللي اخترته.',
        style: bodyStyle(kDeepGreen, 14.5, w: FontWeight.w600, height: 1.7),
      ),
    ]);
  }
}
