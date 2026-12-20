// صفحة «الفريق» (كانت قسم في الرئيسية)

import 'package:material_ui/material_ui.dart';

import '../data/content.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/fx.dart';
import '../widgets/page_hero.dart';

class TeamScreen extends StatelessWidget {
  const TeamScreen({super.key});

  @override
  Widget build(BuildContext context) => const SiteScaffold(
        page: 'team',
        children: [
          PageHero(
            kicker: 'فريق العمل',
            title: 'ناس ورا *المنظور*',
            body: 'طلاب الفرقة الرابعة، قسم تكنولوجيا التعليم، كلية التربية، تحت إشراف الأستاذة الدكتورة ماجدة أنور · ٢٠٢٦/٢٠٢٧',
            fan: ['assets/images/c2.jpg', 'assets/images/cover.jpg', 'assets/images/c7.jpg'],
          ),
          _Team(),
        ],
      );
}

class _Team extends StatelessWidget {
  const _Team();
  @override
  Widget build(BuildContext context) {
    final w = context.vw;
    final cols = w >= 1000 ? 6 : (w <= 520 ? 2 : 3);
    final gap = w >= 1000 ? 18.0 : (w <= 520 ? 16.0 : 22.0);
    return Section(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        AutoGrid(minWidth: 100, gap: gap, cols: cols, children: [
          for (var i = 0; i < kTeam.length; i++) Reveal(delayMs: (i % cols) * 80, child: _MemberCard(kTeam[i])),
        ]),
      ]),
    );
  }
}

class _MemberCard extends StatelessWidget {
  const _MemberCard(this.m);
  final Member m;
  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    final small = context.vw <= 520;
    return HoverBuilder(
      builder: (c, hover) => AnimatedContainer(
        duration: const Duration(milliseconds: 350),
        curve: kSpring,
        transform: Matrix4.translationValues(0, hover ? -6 : 0, 0),
        padding: EdgeInsets.fromLTRB(small ? 8 : 12, small ? 18 : 22, small ? 8 : 12, small ? 14 : 18),
        decoration: BoxDecoration(color: pal.card, borderRadius: BorderRadius.circular(24), border: Border.all(color: pal.line, width: 3), boxShadow: [BoxShadow(color: pal.shadow, offset: hover ? const Offset(7, 9) : const Offset(5, 5))]),
        child: Column(children: [
          // IntrinsicHeight (في الشبكة) مبيقبلش LayoutBuilder، فبنحسب الحجم بنسبة من عرض الكارت
          FractionallySizedBox(
            widthFactor: .82,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 128),
              child: AspectRatio(
                aspectRatio: 1,
                child: AnimatedScale(
                  scale: hover ? 1.07 : 1,
                  duration: const Duration(milliseconds: 450),
                  curve: kSpring,
                  child: AnimatedRotation(
                    turns: hover ? -4 / 360 : 0,
                    duration: const Duration(milliseconds: 450),
                    curve: kSpring,
                    child: Container(
                      clipBehavior: Clip.antiAlias,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(shape: BoxShape.circle, color: m.color),
                      child: Stack(fit: StackFit.expand, alignment: Alignment.center, children: [
                        Center(child: Text(m.name.substring(0, 1), style: headStyle(kDeepGreen, 48, height: 1))),
                        // لو الصورة مش موجودة بيفضل حرف أول الاسم
                        Image.asset(m.photo, fit: BoxFit.cover, semanticLabel: 'صورة ${m.name}', errorBuilder: (_, __, ___) => const SizedBox.shrink()),
                      ]),
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text(m.name, textAlign: TextAlign.center, style: bodyStyle(pal.fg, 19.2, w: FontWeight.w700, height: 1.6)),
          const SizedBox(height: 2),
          Text(m.role, textAlign: TextAlign.center, style: bodyStyle(pal.muted, 15.7, height: 1.6)),
        ]),
      ),
    );
  }
}
