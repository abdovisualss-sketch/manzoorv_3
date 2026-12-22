// صفحة «ليه منظور؟» (كانت قسم في الرئيسية)
import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../data/content.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/glossary_text.dart';
import '../widgets/fx.dart';
import '../widgets/page_hero.dart';

class WhyScreen extends StatelessWidget {
  const WhyScreen({super.key});

  @override
  Widget build(BuildContext context) => const SiteScaffold(
        page: 'why',
        children: [
          PageHero(
            kicker: 'ليه نقرأ منظور؟',
            title: 'مش مجلة معلومات *وخلاص*، دي تجربة.',
            body: 'كلنا سمعنا جمل زي «مش هيعرف يتعلم» و«التكنولوجيا صعبة عليه». بنقولها بحسن نية، لكن هل فكرنا ولو مرة: هي صح ولا لأ؟ «منظور» جاية نراجع الأفكار دي مع بعض، مش عشان نلوم حد، لكن عشان نفهم صح.',
            fan: ['assets/images/c1.jpg', 'assets/images/cover.jpg', 'assets/images/c2.jpg'],
          ),
          _Why(),
        ],
      );
}

class _Why extends StatelessWidget {
  const _Why();
  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    Widget box(String t, String body) => Reveal(
          dir: RevealDir.scale,
          child: NBox(
            lift: 4,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(t, style: headStyle(pal.fg, 26.4, height: 1.45)),
              const SizedBox(height: 6),
              GlossaryText(body, style: bodyStyle(pal.fg, 17.6)),
            ]),
          ),
        );
    const steps = ['فكرة شائعة', 'حقيقتها العلمية', 'قصة حقيقية', 'نشاط صغير تجرّبه بنفسك'];
    return Section(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        AutoGrid(minWidth: 280, fit: true, children: [
          box('رؤيتنا', 'الاختلاف لا يعني العجز.'),
          box('رسالتنا', 'نقدّم المعلومة الصح بأسلوب بسيط وقريب، وبنسمع لأصحاب التجربة نفسهم، عشان نبص صح ونفهم صح.'),
        ]),
        const SizedBox(height: 28),
        Reveal(
          dir: RevealDir.scale,
          child: Transform.rotate(
            angle: 1 * pi / 180,
            child: Container(
              width: double.infinity,
              padding: EdgeInsets.symmetric(horizontal: context.vw <= 760 ? 22 : 34, vertical: 28),
              decoration: BoxDecoration(color: pal.accent, borderRadius: BorderRadius.circular(28)),
              child: Text('المشكلة أوقات كتير مش في الشخص ذي الإعاقة، المشكلة في البيئة اللي حواليه والتصميم اللي مش معمول ليه.', style: headStyle(pal.onAccent, (context.vw * .03).clamp(22.4, 32.0), height: 1.8)),
            ),
          ),
        ),
        const Padding(padding: EdgeInsets.only(top: 30), child: Reveal(child: _Bold('في كل عدد هتلاقي:'))),
        const SizedBox(height: 20),
        Reveal(
          child: AutoGrid(minWidth: 190, gap: 14, fit: true, children: [
            for (var i = 0; i < steps.length; i++) _Step(i + 1, steps[i]),
          ]),
        ),
      ]),
    );
  }
}

class _Bold extends StatelessWidget {
  const _Bold(this.t);
  final String t;
  @override
  Widget build(BuildContext context) => Text(t, style: bodyStyle(context.pal.fg, 17.6, w: FontWeight.w700));
}

class _Step extends StatelessWidget {
  const _Step(this.n, this.t);
  final int n;
  final String t;
  @override
  Widget build(BuildContext context) => HoverBuilder(
        builder: (c, hover) => AnimatedContainer(
          duration: const Duration(milliseconds: 300),
          curve: kSpring,
          transform: Matrix4.translationValues(0, hover ? -5 : 0, 0),
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
          decoration: BoxDecoration(color: context.pal.y, borderRadius: BorderRadius.circular(20)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Container(
              width: 34,
              height: 34,
              alignment: Alignment.center,
              decoration: const BoxDecoration(color: kDeepGreen, shape: BoxShape.circle),
              child: Text(arNum(n), style: bodyStyle(context.pal.y, 16, w: FontWeight.w700, height: 1)),
            ),
            const SizedBox(height: 6),
            Text(t, style: bodyStyle(kDeepGreen, 17.6, w: FontWeight.w700, height: 1.7)),
          ]),
        ),
      );
}

