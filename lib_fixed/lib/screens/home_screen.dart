// الصفحة الرئيسية (index.html)
import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../app_state.dart';
import '../data/content.dart';
import '../services/hero_store.dart';
import '../services/pdf.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/glossary_text.dart';
import '../widgets/fx.dart';
import '../widgets/hero_editor.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _sc = ScrollController();
  final _keys = <String, GlobalKey>{'issue': GlobalKey()};
  AppController? _app;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_app == null) {
      _app = context.app;
      _app!.sectionRequest.addListener(_onRequest);
      WidgetsBinding.instance.addPostFrameCallback((_) => _onRequest());
    }
  }

  @override
  void dispose() {
    _app?.sectionRequest.removeListener(_onRequest);
    _sc.dispose();
    super.dispose();
  }

  void _onRequest() {
    final id = _app?.sectionRequest.value;
    if (id == null || !mounted) return;
    _app!.sectionRequest.value = null;
    _scrollTo(id);
  }

  void _scrollTo(String id) {
    if (id == 'top') {
      if (_sc.hasClients) _sc.animateTo(0, duration: const Duration(milliseconds: 600), curve: kEase);
      return;
    }
    final ctx = _keys[id]?.currentContext;
    if (ctx != null) Scrollable.ensureVisible(ctx, duration: const Duration(milliseconds: 650), curve: kEase);
  }

  @override
  Widget build(BuildContext context) {
    return SiteScaffold(
      page: 'home',
      controller: _sc,
      onSection: _scrollTo,
      children: [
        _Hero(onWhy: () => goTo(context, '/why')),
        const _QuickLinks(),
        KeyedSubtree(key: _keys['issue'], child: const _IssueChapters()),
        const _Heroes(),
        const _Sanad(),
        const _Wider(),
        const _Next(),
      ],
    );
  }
}

// ===================== الغلاف (hero) =====================
class _Hero extends StatefulWidget {
  const _Hero({required this.onWhy});
  final VoidCallback onWhy;
  @override
  State<_Hero> createState() => _HeroState();
}

class _HeroState extends State<_Hero> {
  final _tilt = ValueNotifier<Offset>(Offset.zero);
  final _store = HeroStore.instance;

  @override
  void initState() {
    super.initState();
    _store.content.addListener(_refresh);
    _store.admin.addListener(_refresh);
    _store.load(); // من الكاش الأول وبعدين من قاعدة البيانات
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  /// الجزء اللي بين نجمتين في العنوان بياخد اللون المميّز: الاختلاف *لا يعني* العجز.
  List<InlineSpan> _titleSpans(String t, Color hi) {
    final parts = t.split('*');
    return [
      for (var i = 0; i < parts.length; i++)
        if (parts[i].isNotEmpty) TextSpan(text: parts[i], style: i.isOdd ? TextStyle(color: hi) : null),
    ];
  }

  static const _coverAsset = 'assets/images/cover.jpg';
  static const _coverAlt = 'غلاف العدد الأول من مجلة منظور: شباب وطلاب في مكتبة مليانة ألوان';

  /// صورة الغلاف: المرفوعة من الأدمن، ولو فاضية أو فشلت بنرجع لصورة المجلة الأصلية
  Widget _coverImage(String url) {
    final fallback = Image.asset(_coverAsset, fit: BoxFit.fitWidth, semanticLabel: _coverAlt);
    if (url.isEmpty) return fallback;
    return Image.network(url, fit: BoxFit.fitWidth, semanticLabel: 'غلاف مجلة منظور', errorBuilder: (_, __, ___) => fallback);
  }

  /// الوضع الفاتح: لوح زجاج (blur + أبيض شفاف) ورا محتوى الهيرو. هو طبقة خلفية بس،
  /// فالغلاف المايل وظله ما بيتقصّوش.
  Widget _glassPanel(bool wide, Widget child) => Stack(children: [
        Positioned.fill(
          child: Glass(radius: 36, border: Border.all(color: alpha(const Color(0xFFFFFFFF), .75), width: 1.5), child: const SizedBox.shrink()),
        ),
        Padding(padding: EdgeInsets.symmetric(horizontal: wide ? 44 : 20, vertical: wide ? 44 : 28), child: child),
      ]);

  @override
  void dispose() {
    _store.content.removeListener(_refresh);
    _store.admin.removeListener(_refresh);
    _tilt.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    final w = context.vw;
    final wide = w > 760;
    final h1 = (w * .07).clamp(43.2, 80.0);
    // الوضع الفاتح: الهيرو زجاج شفاف بنص غامق. الداكن والتباين العالي: أخضر غامق زي ما كان
    final glass = pal.glass;
    final ink = glass ? pal.fg : pal.cr;
    final hero = _store.content.value;

    final text = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Rise(index: 0, child: Kicker(hero.badge)),
      Rise(
        index: 1,
        child: Padding(
          padding: const EdgeInsets.only(top: 8, bottom: 14),
          child: Text.rich(TextSpan(style: headStyle(ink, h1, height: 1.3), children: _titleSpans(hero.title, glass ? pal.accent : const Color(0xFFFF8A6B)))),
        ),
      ),
      Rise(index: 2, child: Prose(hero.subtitle, size: 19.2, color: ink, maxWidth: 544)),
      Rise(
        index: 3,
        child: Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Wrap(spacing: 14, runSpacing: 14, children: [
            NBtn(label: 'ليه منظور؟', icon: Icons.lightbulb_outline, kind: BtnKind.yellow, onTap: widget.onWhy),
            NBtn(label: 'خدعوك فقالوا', icon: Icons.flip_outlined, kind: BtnKind.coral, onTap: () => goTo(context, '/myths')),
            NBtn(label: 'الأنشطة', kind: BtnKind.outline, outlineColor: ink, onTap: () => goTo(context, '/activities')),
            NBtn(label: 'الفريق', kind: BtnKind.outline, outlineColor: ink, onTap: () => goTo(context, '/team')),
          ]),
        ),
      ),
    ]);

    final coverW = min(380.0, w * .82);
    final cover = Center(
      child: Rise(
        delayMs: 250,
        ms: 1100,
        dy: 70,
        child: Bob(
          seconds: 5,
          child: HoverBuilder(
            builder: (c, hover) => ValueListenableBuilder<Offset>(
              valueListenable: _tilt,
              builder: (c, t, _) => AnimatedScale(
                scale: hover ? 1.03 : 1,
                duration: const Duration(milliseconds: 350),
                curve: kEase,
                child: Transform(
                  alignment: Alignment.center,
                  transform: Matrix4.identity()
                    ..setEntry(3, 2, 1 / 900)
                    ..rotateZ((hover ? -1 : -4) * pi / 180)
                    ..rotateX(t.dy)
                    ..rotateY(t.dx),
                  child: Container(
                    width: coverW,
                    decoration: BoxDecoration(borderRadius: BorderRadius.circular(18), boxShadow: [BoxShadow(color: pal.coral, offset: const Offset(-14, 14))]),
                    child: ClipRRect(borderRadius: BorderRadius.circular(18), child: _coverImage(hero.coverUrl)),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );

    final content = wide
        ? Row(crossAxisAlignment: CrossAxisAlignment.center, children: [Expanded(flex: 11, child: text), const SizedBox(width: 36), Expanded(flex: 9, child: cover)])
        : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [text, const SizedBox(height: 36), cover]);

    return ClipRect(
      child: MouseRegion(
        onHover: (e) {
          final sz = context.size;
          if (sz == null || sz.isEmpty) return;
          final x = e.localPosition.dx / sz.width - .5, y = e.localPosition.dy / sz.height - .5;
          _tilt.value = Offset(x * 12 * pi / 180, -y * 9 * pi / 180);
        },
        onExit: (_) => _tilt.value = Offset.zero,
        child: Container(
          decoration: glass ? null : BoxDecoration(gradient: RadialGradient(center: const Alignment(-.6, -.6), radius: 1.1, colors: [pal.g2, pal.g], stops: const [0, .65])),
          padding: EdgeInsets.only(top: glass ? 32 : 56),
          child: Stack(children: [
            if (wide) Positioned(top: 90, right: w * .46, child: Bob(seconds: 4, child: StarShape(size: 48, color: pal.y, points: 8, inner: .55))),
            if (wide) Positioned(bottom: 140, left: w * .06, child: Bob(seconds: 4, phase: .5, child: StarShape(size: 48, color: pal.coral, points: 4, inner: .32))),
            Column(children: [
              W(child: glass ? _glassPanel(wide, content) : content),
              const SizedBox(height: 64),
              Transform(
                alignment: Alignment.center,
                transform: Matrix4.rotationZ(-1.2 * pi / 180)..scaleByDouble(1.03, 1.03, 1.03, 1),
                child: Container(
                  height: 62,
                  color: pal.y,
                  child: ExcludeSemantics(child: ClipRect(child: Marquee(unit: const _MarqueeUnit()))),
                ),
              ),
              const SizedBox(height: 34),
            ]),
            if (_store.admin.value)
              Positioned(
                top: 12,
                left: 16,
                child: NBtn(label: 'تعديل الغلاف', icon: Icons.edit_outlined, kind: BtnKind.yellow, onTap: () => showHeroEditor(context)),
              ),
          ]),
        ),
      ),
    );
  }
}

class _MarqueeUnit extends StatelessWidget {
  const _MarqueeUnit();
  @override
  Widget build(BuildContext context) {
    const labels = ['فكرة شائعة', 'الحقيقة العلمية', 'قصة حقيقية', 'نشاط تجرّبه بنفسك'];
    return Row(children: [
      for (final l in labels) ...[
        Text(l, style: bodyStyle(kDeepGreen, 21.6, w: FontWeight.w900, height: 1.95)),
        const SizedBox(width: 14),
        const StarShape(size: 22, color: kDeepGreen, points: 8, inner: .55),
        const SizedBox(width: 14),
      ],
    ]);
  }
}

// ===================== روابط سريعة للصفحات =====================
class _QuickLinks extends StatelessWidget {
  const _QuickLinks();
  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    Widget card(IconData ic, String title, String body, String route, int i) => Reveal(
          delayMs: i * 80,
          child: Tap(
            onTap: () => goTo(context, route),
            label: title,
            radius: 24,
            builder: (c, s) => NBox(
              lift: 4,
              radius: 24,
              shadowColor: pal.y,
              padding: const EdgeInsets.fromLTRB(22, 22, 22, 20),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Container(width: 46, height: 46, decoration: BoxDecoration(color: pal.accent, shape: BoxShape.circle), child: Icon(ic, size: 24, color: pal.onAccent)),
                const SizedBox(height: 12),
                Text(title, style: headStyle(pal.fg, 26, height: 1.45)),
                const SizedBox(height: 2),
                Text(body, style: bodyStyle(pal.fg, 16.5, height: 1.8)),
                const SizedBox(height: 10),
                Row(children: [
                  Text('افتح الصفحة', style: bodyStyle(pal.link, 16, w: FontWeight.w700, height: 1.5)),
                  const SizedBox(width: 6),
                  Icon(Icons.arrow_back, size: 18, color: pal.link),
                ]),
              ]),
            ),
          ),
        );
    return Section(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Kicker('ابدأ من هنا'),
        const Heading('اتفرّج على *منظور*'),
        const Prose('كل صفحة بتحكي جزء من الحكاية: الفكرة، والأوهام اللي بنفكّكها، والأنشطة، وناس الفريق.'),
        const SizedBox(height: 14),
        AutoGrid(minWidth: 240, gap: 22, fit: true, children: [
          card(Icons.lightbulb_outline, 'ليه منظور؟', 'الفكرة والرؤية والرسالة في دقيقة.', '/why', 0),
          card(Icons.flip_outlined, 'خدعوك فقالوا', 'خمس جمل شائعة بنفكّكها واحدة واحدة.', '/myths', 1),
          card(Icons.extension_outlined, 'الأنشطة', 'نشاط صغير في كل عدد تجرّبه بنفسك.', '/activities', 2),
          card(Icons.groups_outlined, 'الفريق', 'ناس ورا المنظور.', '/team', 3),
        ]),
      ]),
    );
  }
}

// ===================== ٧ أبواب =====================

class _IssueChapters extends StatelessWidget {
  const _IssueChapters();
  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    return Section(
      alt: true,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Kicker('العدد الأول'),
        const Heading('٧ أبواب *تستاهل تقلبها*'),
        Prose('دوس على أي باب يفتحلك صفحته في القارئ.', color: pal.muted),
        const SizedBox(height: 14),
        AutoGrid(minWidth: 235, gap: 26, children: [
          for (var i = 0; i < kChapters.length; i++) Reveal(delayMs: (i % 4) * 80, child: _ChapterCard(kChapters[i], i)),
        ]),
        const SizedBox(height: 40),
        Reveal(dir: RevealDir.scale, child: const _GetBand()),
      ]),
    );
  }
}

class _ChapterCard extends StatelessWidget {
  const _ChapterCard(this.c, this.i);
  final Chapter c;
  final int i;
  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    final base = i.isEven ? -1.2 : 1.2;
    return Tap(
      onTap: () => goTo(context, '/read', args: ReaderArgs(issue: 1, page: c.readerPage)),
      label: 'باب ${c.title}',
      radius: 22,
      builder: (ctx, s) {
        final hot = s.hover || s.focus;
        return TweenAnimationBuilder<double>(
          tween: Tween(end: hot ? 1.0 : 0.0),
          duration: const Duration(milliseconds: 300),
          curve: kEase,
          builder: (cx, t, ch) => Transform.translate(offset: Offset(0, -8 * t), child: Transform.rotate(angle: base * (1 - t) * pi / 180, child: ch)),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 300),
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: pal.card,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: pal.line, width: 3),
              boxShadow: hot ? [BoxShadow(color: pal.coral, offset: const Offset(0, 12))] : const [],
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              AspectRatio(
                aspectRatio: 3 / 4,
                child: ClipRect(child: AnimatedScale(scale: hot ? 1.06 : 1, duration: const Duration(milliseconds: 800), curve: kEase, child: Image.asset(c.image, fit: BoxFit.cover, semanticLabel: 'غلاف باب ${c.title}'))),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 14, 18, 18),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Container(
                      width: 34,
                      height: 34,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(color: pal.accent, shape: BoxShape.circle),
                      child: Text(arNum(i + 1), style: bodyStyle(pal.onAccent, 16, w: FontWeight.w700, height: 1)),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(c.title, style: headStyle(pal.fg, 20.8, height: 1.45)),
                      ]),
                    ),
                  ]),
                  const SizedBox(height: 6),
                  Text(c.desc, style: bodyStyle(pal.fg, 16.3, height: 1.8)),
                ]),
              ),
            ]),
          ),
        );
      },
    );
  }
}

class _GetBand extends StatelessWidget {
  const _GetBand();
  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    final narrow = context.vw <= 760;
    final app = context.app;
    final resume = app.user != null && (app.lastPage(1) ?? 0) > 0;
    final img = Transform.rotate(angle: -3 * pi / 180, child: ClipRRect(borderRadius: BorderRadius.circular(12), child: Image.asset('assets/images/cover.jpg', width: 150, fit: BoxFit.fitWidth, excludeFromSemantics: true)));
    final txt = Column(crossAxisAlignment: narrow ? CrossAxisAlignment.center : CrossAxisAlignment.start, children: [
      Text('خد العدد معاك', style: headStyle(pal.cr, 32, height: 1.45)),
      const SizedBox(height: 6),
      Text('اقرأه جوه ${kIsApp ? 'التطبيق' : 'الموقع'} صفحة صفحة، أو نزّله PDF واقرأه في أي وقت من غير إنترنت.', textAlign: narrow ? TextAlign.center : TextAlign.start, style: bodyStyle(pal.cr, 17.6)),
      const SizedBox(height: 14),
      Wrap(alignment: narrow ? WrapAlignment.center : WrapAlignment.start, spacing: 14, runSpacing: 14, children: [
        NBtn(label: 'يلا نشوف الأعداد', kind: BtnKind.yellow, onTap: () => goTo(context, '/issues')),
        // بيظهر للمسجّل دخوله بس، ولو كان وصل لصفحة بعد الأولى (القارئ بيكمّل من آخر صفحة لوحده)
        if (resume) NBtn(label: 'تابع من حيث وقفت', icon: Icons.menu_book_outlined, kind: BtnKind.coral, onTap: () => goTo(context, '/read', args: const ReaderArgs(issue: 1))),
      ]),
    ]);
    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(horizontal: narrow ? 20 : 36, vertical: narrow ? 26 : 34),
      decoration: BoxDecoration(color: pal.g, borderRadius: BorderRadius.circular(32), border: Border.all(color: pal.y, width: 3), boxShadow: [BoxShadow(color: pal.coral, offset: const Offset(8, 8))]),
      child: narrow ? Column(children: [img, const SizedBox(height: 34), txt]) : Row(children: [img, const SizedBox(width: 34), Expanded(child: txt)]),
    );
  }
}


// ===================== شخصية العدد =====================

class _Heroes extends StatelessWidget {
  const _Heroes();
  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    Widget person(String asset, String alt, String name, String story, String lesson) => Reveal(
          child: HoverBuilder(
            builder: (c, hover) => Container(
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(color: pal.card, borderRadius: BorderRadius.circular(26), border: Border.all(color: pal.line, width: 3), boxShadow: [BoxShadow(color: pal.y, offset: const Offset(8, 8))]),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                AspectRatio(aspectRatio: 1, child: ClipRect(child: AnimatedScale(scale: hover ? 1.06 : 1, duration: const Duration(milliseconds: 800), curve: kEase, child: Image.asset(asset, fit: BoxFit.cover, semanticLabel: alt)))),
                Padding(
                  padding: const EdgeInsets.fromLTRB(26, 22, 26, 14),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(name, style: headStyle(pal.fg, 32, height: 1.45)),
                    const SizedBox(height: 6),
                    Text(story, style: bodyStyle(pal.fg, 17.6)),
                    const SizedBox(height: 17),
                    Text.rich(TextSpan(style: bodyStyle(pal.fg, 17.6), children: [
                      TextSpan(text: 'حكايته تعلمنا:', style: TextStyle(fontWeight: FontWeight.w700, color: pal.link)),
                      TextSpan(text: ' $lesson'),
                    ])),
                  ]),
                ),
              ]),
            ),
          ),
        );
    return Section(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Kicker('الباب الرابع'),
        const Heading('شخصية العدد'),
        const SizedBox(height: 30),
        AutoGrid(minWidth: 290, gap: 30, fit: true, children: [
          person('assets/images/taha.jpg', 'رسم لطه حسين وهو بيقرأ كتاب', 'طه حسين', 'فقد بصره وهو طفل صغير، لكن ده ما منعهوش يتعلم ويبدع ويبقى من أهم أدباء ومفكري مصر. كان مؤمن إن المعرفة حق للجميع وإن التعليم لازم يكون مجاني.', 'إن قيمة الإنسان في أفكاره وإنجازاته مش في قدراته الجسدية.'),
          person('assets/images/maari.jpg', 'رسم لأبو العلاء المعري وهو ماسك كتاب', 'أبو العلاء المعري', 'فقد بصره وهو طفل، وقدر يثبت نفسه كشاعر ومفكر مميز. اختار العزلة وعُرف بـ«رهين المحبسين»، لكنه ما توقفش عن الكتابة؛ ومن أشهر أعماله «اللزوميات» و«رسالة الغفران».', 'إن الظروف الصعبة مش شرط تمنع الإنسان إنه يسيب أثر.'),
        ]),
      ]),
    );
  }
}


// ===================== مفيش حدود (تابات) =====================

class _Sanad extends StatefulWidget {
  const _Sanad();
  @override
  State<_Sanad> createState() => _SanadState();
}

class _SanadState extends State<_Sanad> {
  int _sel = 0;

  KeyEventResult _key(FocusNode n, KeyEvent e) {
    if (e is! KeyDownEvent) return KeyEventResult.ignored;
    final k = e.logicalKey == LogicalKeyboardKey.arrowLeft ? 1 : (e.logicalKey == LogicalKeyboardKey.arrowRight ? -1 : 0);
    if (k == 0) return KeyEventResult.ignored;
    setState(() => _sel = (_sel + k + kSolutions.length) % kSolutions.length);
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    final sol = kSolutions[_sel];
    return Section(
      alt: true,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SplitLayout(
          flexFirst: 75,
          flexSecond: 125,
          first: const Reveal(dir: RevealDir.fromRight, child: PicFrame(asset: 'assets/images/c5.jpg', alt: 'الباب الخامس: شباب بيستخدموا أجهزة مساعدة ولوحات مفاتيح بديلة', rotate: -2)),
          second: const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Kicker('الباب الخامس'),
            Heading('مفيش *حدود*'),
            Prose('التكنولوجيا المساعدة مش مجرد «أجهزة حديثة»، لكنها منظومة كاملة بتشتغل على حل المشكلات التعليمية بذكاء. المحاضرة اللي قدّمها د. محمد محمود عطا ضمن برنامج «تكنولوجيا تعليم لذوي الاحتياجات الخاصة» بجامعة القاهرة قسّمت الحلول لثلاثة أشكال:'),
          ]),
        ),
        const SizedBox(height: 26),
        Focus(
          onKeyEvent: _key,
          child: Wrap(spacing: 12, runSpacing: 12, children: [
            for (var i = 0; i < kSolutions.length; i++)
              Tap(
                onTap: () => setState(() => _sel = i),
                label: kSolutions[i].title,
                selected: _sel == i,
                builder: (c, s) => AnimatedRotation(
                  turns: _sel == i ? -2 / 360 : 0,
                  duration: const Duration(milliseconds: 300),
                  curve: kSpring,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 250),
                    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
                    decoration: BoxDecoration(color: _sel == i ? pal.y : const Color(0x00000000), borderRadius: BorderRadius.circular(99), border: Border.all(color: _sel == i ? pal.y : pal.line, width: 3)),
                    child: Text(kSolutions[i].title, style: bodyStyle(_sel == i ? kDeepGreen : pal.fg, 16.8, w: FontWeight.w700, height: 1.5)),
                  ),
                ),
              ),
          ]),
        ),
        const SizedBox(height: 16),
        AnimatedSwitcher(
          duration: context.reduceMotion ? Duration.zero : const Duration(milliseconds: 400),
          switchInCurve: kEase,
          transitionBuilder: (child, a) => FadeTransition(opacity: a, child: SlideTransition(position: Tween(begin: const Offset(0, .1), end: Offset.zero).animate(a), child: child)),
          layoutBuilder: (cur, prev) => Stack(alignment: Alignment.topCenter, children: [...prev, if (cur != null) cur]),
          child: SizedBox(
            key: ValueKey(_sel),
            width: double.infinity,
            child: NBox(
              radius: 26,
              padding: const EdgeInsets.fromLTRB(30, 28, 30, 28),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 84),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(sol.title, style: headStyle(pal.fg, 30.4, height: 1.45)),
                  const SizedBox(height: 4),
                  Text(sol.text, style: bodyStyle(pal.fg, 19.2)),
                ]),
              ),
            ),
          ),
        ),
        const SizedBox(height: 22),
        const Prose('السند الحقيقي للمتعلم مبني على الفهم والتصميم الملائم، مش على استخدام شكلي للتكنولوجيا.', w: FontWeight.w700),
      ]),
    );
  }
}


// ===================== منظور أوسع =====================

class _Wider extends StatelessWidget {
  const _Wider();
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
    return Section(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const SplitLayout(
          first: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Kicker('الباب السادس'),
            Heading('منظور *أوسع*'),
            Prose('منظمة الصحة العالمية بتوضح إن الإعاقة مش مرتبطة بالحالة الصحية لوحدها، لكنها كمان بتتأثر بالبيئة اللي الشخص عايش فيها. يعني ممكن شخص يواجه صعوبة في مكان مش مجهز، ويشارك بشكل أفضل لما تكون فيه منحدرات ومواصلات مناسبة ومعلومات سهلة الوصول.'),
          ]),
          second: Reveal(dir: RevealDir.fromLeft, child: PicFrame(asset: 'assets/images/c6.jpg', alt: 'الباب السادس: شباب في مساحة مفتوحة منهم من يستخدم كرسيًا متحركًا')),
        ),
        const SizedBox(height: 28),
        AutoGrid(minWidth: 280, fit: true, children: [
          box('إمكانية الوصول', 'إن الأماكن ووسائل النقل والمعلومات والخدمات تكون مناسبة ويقدر يستخدمها الجميع.'),
          box('التسهيلات المناسبة', 'تعديلات بنوفرها حسب احتياج الشخص في موقف معين، زي توفير مادة دراسية بشكل مناسب، أو تجهيز مكان العمل، أو الاستعانة بمترجم لغة إشارة وقت الحاجة.'),
        ]),
      ]),
    );
  }
}


// ===================== في العدد القادم =====================

class _Next extends StatelessWidget {
  const _Next();
  @override
  Widget build(BuildContext context) => Section(
        alt: true,
        child: SplitLayout(
          first: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Kicker('يُتبع…'),
            const Heading('في العدد *القادم*'),
            Prose('', spans: [
              const TextSpan(text: 'هنقرّب العدسة ونركز بشكل أعمق على '),
              boldSpan('الإعاقة البصرية'),
              const TextSpan(text: ' (قارئات الشاشة وبرايل والوصف الصوتي، والنص البديل والتباين اللوني) و'),
              boldSpan('الإعاقة الحركية'),
              const TextSpan(text: ' (المنحدرات والمصاعد، ولوحات المفاتيح البديلة والتحكم الصوتي).'),
            ]),
            Prose('', spans: [
              boldSpan('أبطال العدد:'),
              const TextSpan(text: ' ستيفن هوكينج، العالم اللي واصل أبحاثه وتواصل مع العالم بالتكنولوجيا؛ وبيتهوفن، الموسيقار اللي فقد سمعه تدريجيًا ومع ذلك كمّل التأليف.'),
            ]),
          ]),
          second: const Reveal(dir: RevealDir.fromLeft, child: PicFrame(asset: 'assets/images/next.jpg', alt: 'غلاف «يُتبع»: ستيفن هوكينج وبيتهوفن وسط الكتب', maxWidth: 340)),
        ),
      );
}

