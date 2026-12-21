// قاموس منظور: كل المصطلحات الصعبة بشرح بسيط. بحث، وفلتر بالمجال، ودوس على أي مصطلح يتفتح شرحه.
// ولما تدوس على كلمة منقّطة في أي صفحة وتختار «افتح القاموس» بتيجي هنا والمصطلح مفتوح.
// + للمشرف والرئيس بس: إضافة مصطلح جديد بصورته، وتعديل وحذف اللي اتضاف (محتاج Supabase: backend/admin_glossary.sql)
import 'package:material_ui/material_ui.dart';

import '../data/content.dart';
import '../data/glossary.dart';
import '../services/backend.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/forms.dart';
import '../widgets/glossary_form.dart';
import '../widgets/page_hero.dart';

class GlossaryScreen extends StatefulWidget {
  const GlossaryScreen({super.key, this.focus});
  final String? focus; // id مصطلح يتفتح ويتعمله سكرول أول ما الصفحة تفتح
  @override
  State<GlossaryScreen> createState() => _GlossaryScreenState();
}

class _GlossaryScreenState extends State<GlossaryScreen> {
  final _search = TextEditingController();
  late final Set<String> _open = {if (widget.focus != null) widget.focus!};
  final Map<String, GlobalKey> _keys = {}; // بتتعمل لكل مصطلح أول ما يظهر (المصطلحات المضافة من الأدمن بتتغيّر)
  GlossaryGroup? _group; // null = الكل
  String _q = '';

  GlobalKey _keyFor(String id) => _keys.putIfAbsent(id, () => GlobalKey());

  @override
  void initState() {
    super.initState();
    final f = widget.focus;
    if (f != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final ctx = _keys[f]?.currentContext;
        if (ctx != null) Scrollable.ensureVisible(ctx, alignment: .12, duration: context.reduceMotion ? Duration.zero : const Duration(milliseconds: 450), curve: kEase);
      });
    }
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  /// حذف مصطلح اتضاف من الأدمن بعد تأكيد
  Future<void> _delete(GlossaryTerm t) async {
    final app = context.app;
    final pal = context.pal;
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          backgroundColor: pal.card,
          title: Text('حذف المصطلح؟', style: headStyle(pal.fg, 24, height: 1.5)),
          content: Text('هيتشال «${t.term}» من القاموس لكل الزوار.', style: bodyStyle(pal.fg, 17, height: 1.7)),
          actions: [
            TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: Text('إلغاء', style: bodyStyle(pal.fg, 16, w: FontWeight.w700, height: 1.5))),
            TextButton(onPressed: () => Navigator.of(ctx).pop(true), child: Text('احذف', style: bodyStyle(const Color(0xFFD64545), 16, w: FontWeight.w800, height: 1.5))),
          ],
        ),
      ),
    );
    if (yes != true || !mounted) return;
    try {
      await app.deleteGlossaryTerm(t);
      if (mounted) showToast(context, 'اتحذف المصطلح.');
    } on BackendException catch (e) {
      if (mounted) showToast(context, e.code == 'forbidden' ? 'مش مسموحلك تحذف. ادخل بحساب المشرف أو الرئيس.' : 'مقدرناش نحذف المصطلح. جرّب تاني.');
    } catch (_) {
      if (mounted) showToast(context, 'مقدرناش نحذف المصطلح. جرّب تاني.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    final app = context.app;
    final all = app.glossary;
    final list = [
      for (final t in all)
        if ((_group == null || t.group == _group) && glossaryMatches(t, _q)) t,
    ];
    int count(GlossaryGroup g) => all.where((t) => t.group == g).length;
    final canManage = app.canManageGlossary;

    return SiteScaffold(
      page: 'glossary',
      children: [
        const PageHero(
          kicker: 'قاموس منظور',
          title: 'المصطلحات الصعبة، *بشرح بسيط*',
          body: 'كلمات بنسمعها كتير في عالم الإتاحة والتعليم والتكنولوجيا المساعدة، وساعات بنكتفي إننا نهزّ راسنا. هنا كل مصطلح بشرحه ومثال عليه. ولو لقيت كلمة تحتها خط منقّط في أي صفحة، دوس عليها وهيظهر لك شرحها.',
          fan: ['assets/images/c1.jpg', 'assets/images/cover.jpg', 'assets/images/c2.jpg'],
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(0, 44, 0, 84),
          child: W(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 860),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  if (canManage) ...[
                    const _AddTermPanel(),
                    const SizedBox(height: 26),
                  ],
                  TextField(
                    controller: _search,
                    onChanged: (v) => setState(() => _q = v),
                    style: fieldText(pal),
                    decoration: fieldDeco(pal, hint: 'دوّر عن مصطلح، مثلًا: التوحد أو الإتاحة').copyWith(prefixIcon: Icon(Icons.search, color: pal.muted)),
                  ),
                  const SizedBox(height: 14),
                  Wrap(spacing: 10, runSpacing: 10, children: [
                    NChip(label: 'الكل (${arNum(all.length)})', selected: _group == null, onTap: () => setState(() => _group = null)),
                    for (final g in GlossaryGroup.values) NChip(label: '${g.label} (${arNum(count(g))})', selected: _group == g, onTap: () => setState(() => _group = g)),
                  ]),
                  const SizedBox(height: 22),
                  if (list.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 24),
                      child: Text('مفيش مصطلح بالاسم ده لسه. جرّب كلمة تانية.', style: bodyStyle(pal.muted, 17.6)),
                    )
                  else
                    for (final t in list) ...[
                      _TermCard(
                        key: _keyFor(t.id),
                        term: t,
                        open: _open.contains(t.id),
                        onToggle: () => setState(() => _open.contains(t.id) ? _open.remove(t.id) : _open.add(t.id)),
                      ),
                      // أزرار المشرف تحت الكارت (برا منطقة الضغط عشان الضغط عليها ميفتحش ويقفل الشرح)
                      if (canManage && t.custom) ...[
                        const SizedBox(height: 12),
                        Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: Wrap(spacing: 10, runSpacing: 10, children: [
                            NBtn(label: 'عدّل', icon: Icons.edit_outlined, kind: BtnKind.yellow, small: true, onTap: () => showGlossaryEditor(context, t)),
                            NBtn(label: 'احذف', icon: Icons.delete_outline, small: true, onTap: () => _delete(t)),
                          ]),
                        ),
                      ],
                      const SizedBox(height: 16),
                    ],
                ]),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

// ===== إضافة مصطلح جديد (للمشرف والرئيس بس) =====
class _AddTermPanel extends StatefulWidget {
  const _AddTermPanel();
  @override
  State<_AddTermPanel> createState() => _AddTermPanelState();
}

class _AddTermPanelState extends State<_AddTermPanel> {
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
          label: 'أضف مصطلح جديد',
          selected: _open,
          radius: 12,
          builder: (c, s) => Text('＋ أضف مصطلح جديد', style: headStyle(kDeepGreen, 24, height: 1.6)),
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
                    child: GlossaryForm(onDone: () {}),
                  ),
                ),
        ),
      ]),
    );
  }
}

class _TermCard extends StatelessWidget {
  const _TermCard({super.key, required this.term, required this.open, required this.onToggle});
  final GlossaryTerm term;
  final bool open;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    final t = term;
    return Tap(
      onTap: onToggle,
      label: '${t.term}، ${open ? 'اضغط لإخفاء الشرح' : 'اضغط لعرض الشرح'}',
      selected: open,
      radius: 22,
      builder: (c, st) => NBox(
        radius: 22,
        lift: st.hover ? 3 : 0,
        shadowColor: open ? pal.y : pal.bgAlt,
        shadowOffset: const Offset(5, 5),
        padding: const EdgeInsets.fromLTRB(20, 16, 18, 16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(t.term, style: headStyle(pal.fg, 23, height: 1.55)),
                if (t.english != null) Align(alignment: AlignmentDirectional.centerStart, child: Directionality(textDirection: TextDirection.ltr, child: Text(t.english!, style: bodyStyle(pal.muted, 14, height: 1.6)))),
                if (!open) Text(t.short, style: bodyStyle(pal.muted, 16, height: 1.75)),
              ]),
            ),
            const SizedBox(width: 10),
            AnimatedRotation(turns: open ? .5 : 0, duration: const Duration(milliseconds: 220), child: Icon(Icons.expand_more, size: 28, color: pal.fg)),
          ]),
          AnimatedSize(
            duration: const Duration(milliseconds: 240),
            curve: kEase,
            alignment: Alignment.topCenter,
            child: !open
                ? const SizedBox(width: double.infinity)
                : Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      if (t.imageUrl != null) ...[
                        // نحجز مساحة الصورة قبل ما تنزل عشان الكارت ميقفزش
                        ClipRRect(
                          borderRadius: BorderRadius.circular(14),
                          child: AspectRatio(aspectRatio: 16 / 10, child: coverImage(t.imageUrl!, width: double.infinity, fit: BoxFit.cover, semanticLabel: t.imageAlt ?? t.term)),
                        ),
                        const SizedBox(height: 12),
                      ],
                      Text(t.body, style: bodyStyle(pal.fg, 17, height: 1.9)),
                      if (t.example != null) ...[
                        const SizedBox(height: 12),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
                          decoration: BoxDecoration(color: pal.bgAlt, borderRadius: BorderRadius.circular(14)),
                          child: Text.rich(TextSpan(style: bodyStyle(pal.fg, 15.8, height: 1.85), children: [
                            const TextSpan(text: 'مثال: ', style: TextStyle(fontWeight: FontWeight.w800)),
                            TextSpan(text: t.example),
                          ])),
                        ),
                      ],
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        decoration: BoxDecoration(color: pal.y, borderRadius: BorderRadius.circular(99)),
                        child: Text(t.group.label, style: bodyStyle(kDeepGreen, 13.5, w: FontWeight.w700, height: 1.8)),
                      ),
                    ]),
                  ),
          ),
        ]),
      ),
    );
  }
}
