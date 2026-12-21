// مصطلحات قابلة للضغط: أي مصطلح من قاموس منظور جوه نص (الإتاحة الرقمية، التعليم المدمج، التكنولوجيا المساعدة…)
// بيتعرض بخط منقّط تحته، ولما تدوس عليه بيظهر شرحه في نافذة صغيرة ومعاها زرار يفتح القاموس كله.
import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

import '../data/content.dart';
import '../data/glossary.dart';
import '../theme.dart';
import 'common.dart';

/// بديل Text.rich بيلقط مصطلحات القاموس. كل مصطلح بيتربط أول مرة بس في الفقرة، عشان الكلام ميتملاش خطوط.
class GlossaryRich extends StatefulWidget {
  const GlossaryRich(this.span, {super.key, this.textAlign});
  final InlineSpan span;
  final TextAlign? textAlign;

  @override
  State<GlossaryRich> createState() => _GlossaryRichState();
}

class _GlossaryRichState extends State<GlossaryRich> {
  final List<TapGestureRecognizer> _recs = [];

  void _disposeRecs() {
    for (final r in _recs) {
      r.dispose();
    }
    _recs.clear();
  }

  @override
  void dispose() {
    _disposeRecs();
    super.dispose();
  }

  InlineSpan _link(InlineSpan s, Set<String> done) {
    if (s is! TextSpan) return s;
    final text = s.text;
    final hits = text == null ? const <GlossaryHit>[] : findGlossaryTerms(text, skip: done);
    final kids = s.children;
    if (hits.isEmpty && (kids == null || kids.isEmpty)) return s;

    final out = <InlineSpan>[];
    if (hits.isEmpty) {
      if (text != null && text.isNotEmpty) out.add(TextSpan(text: text));
    } else {
      var at = 0;
      for (final h in hits) {
        if (h.start > at) out.add(TextSpan(text: text!.substring(at, h.start)));
        done.add(h.term.id);
        final surface = text!.substring(h.start, h.end);
        final rec = TapGestureRecognizer()..onTap = () => showGlossaryTerm(context, h.term);
        _recs.add(rec);
        out.add(TextSpan(
          text: surface,
          recognizer: rec,
          mouseCursor: SystemMouseCursors.click,
          semanticsLabel: '$surface، مصطلح، اضغط لعرض شرحه',
          style: const TextStyle(decoration: TextDecoration.underline, decorationStyle: TextDecorationStyle.dotted, decorationThickness: 2),
        ));
        at = h.end;
      }
      if (at < text!.length) out.add(TextSpan(text: text.substring(at)));
    }
    for (final k in kids ?? const <InlineSpan>[]) {
      out.add(_link(k, done));
    }
    return TextSpan(style: s.style, recognizer: s.recognizer, mouseCursor: s.mouseCursor, semanticsLabel: s.semanticsLabel, children: out);
  }

  @override
  Widget build(BuildContext context) {
    context.app; // بيشترك في AppController: لما الأدمن يضيف مصطلح بيتلقط في النصوص فورًا
    _disposeRecs(); // بنعمل recognizers جداد مع كل بناء ونتخلص من القديمة
    return Text.rich(_link(widget.span, <String>{}), textAlign: widget.textAlign);
  }
}

/// نص عادي بمصطلحات قابلة للضغط (للكروت والفقرات اللي مش جوه Prose)
class GlossaryText extends StatelessWidget {
  const GlossaryText(this.text, {super.key, this.style, this.textAlign});
  final String text;
  final TextStyle? style;
  final TextAlign? textAlign;

  @override
  Widget build(BuildContext context) => GlossaryRich(TextSpan(text: text, style: style), textAlign: textAlign);
}

/// نافذة شرح المصطلح
Future<void> showGlossaryTerm(BuildContext context, GlossaryTerm term) => showDialog<void>(
      context: context,
      builder: (dc) => _TermDialog(term: term, page: context),
    );

class _TermDialog extends StatelessWidget {
  const _TermDialog({required this.term, required this.page});
  final GlossaryTerm term;
  final BuildContext page; // الصفحة اللي ورا النافذة (للتنقّل لصفحة القاموس)

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    final t = term;
    return Dialog(
      backgroundColor: const Color(0x00000000),
      elevation: 0,
      insetPadding: const EdgeInsets.fromLTRB(18, 24, 24, 30),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: SingleChildScrollView(
            child: NBox(
              radius: 24,
              shadowColor: pal.y,
              shadowOffset: const Offset(6, 6),
              padding: const EdgeInsets.fromLTRB(22, 18, 22, 22),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Row(children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(color: pal.bgAlt, borderRadius: BorderRadius.circular(99)),
                    child: Text('قاموس منظور · ${t.group.label}', style: bodyStyle(pal.fg, 13.5, w: FontWeight.w700, height: 1.8)),
                  ),
                  const Spacer(),
                  IconButton(tooltip: 'إغلاق', icon: Icon(Icons.close, color: pal.fg), onPressed: () => Navigator.of(context).pop()),
                ]),
                Text(t.term, style: headStyle(pal.fg, 30, height: 1.5)),
                if (t.english != null) Directionality(textDirection: TextDirection.ltr, child: Text(t.english!, style: bodyStyle(pal.muted, 14.5, height: 1.6))),
                const SizedBox(height: 10),
                if (t.imageUrl != null) ...[
                  ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: AspectRatio(aspectRatio: 16 / 10, child: coverImage(t.imageUrl!, width: double.infinity, fit: BoxFit.cover, semanticLabel: t.imageAlt ?? t.term)),
                  ),
                  const SizedBox(height: 12),
                ],
                Text(t.body, style: bodyStyle(pal.fg, 17.4, height: 1.9)),
                if (t.example != null) ...[
                  const SizedBox(height: 14),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                    decoration: BoxDecoration(color: pal.bgAlt, borderRadius: BorderRadius.circular(16)),
                    child: Text.rich(
                      TextSpan(style: bodyStyle(pal.fg, 16.2, height: 1.85), children: [
                        const TextSpan(text: 'مثال: ', style: TextStyle(fontWeight: FontWeight.w800)),
                        TextSpan(text: t.example),
                      ]),
                    ),
                  ),
                ],
                const SizedBox(height: 18),
                Wrap(spacing: 10, runSpacing: 10, children: [
                  NBtn(
                    label: 'افتح القاموس',
                    icon: Icons.menu_book_outlined,
                    kind: BtnKind.outline,
                    small: true,
                    onTap: () {
                      Navigator.of(context).pop();
                      goTo(page, '/glossary', args: t.id);
                    },
                  ),
                  NBtn(label: 'تمام', icon: Icons.check, small: true, onTap: () => Navigator.of(context).pop()),
                ]),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
