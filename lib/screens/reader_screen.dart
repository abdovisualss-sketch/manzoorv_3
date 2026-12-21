// قارئ العدد (read.html + js/reader.js): تقليب، تكبير، ملء الشاشة، صور مصغرة، وتكملة من آخر صفحة
import '../services/analytics.dart';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../data/content.dart';
import '../services/pdf.dart';
import '../theme.dart';
import '../widgets/common.dart';

class ReaderScreen extends StatefulWidget {
  const ReaderScreen({super.key, this.args = const ReaderArgs()});
  final ReaderArgs args;
  @override
  State<ReaderScreen> createState() => _ReaderScreenState();
}

class _ReaderScreenState extends State<ReaderScreen> {
  static const _zoomF = [1.0, 1.5, 2.1, 2.8];
  late final int _n = widget.args.issue;
  late final List<PageImg> _pages = kPages[_n] ?? const [];
  late final Issue _issue = kIssues.firstWhere((x) => x.n == _n, orElse: () => kIssues.first);
  int _i = 0, _z = 0, _dir = 0;
  bool _thumbs = true, _fs = false, _init = false;
  double? _sx;
  late final List<GlobalKey> _thumbKeys = List.generate(_pages.length, (_) => GlobalKey());

  bool get _canFs => !kIsWeb && (defaultTargetPlatform == TargetPlatform.android || defaultTargetPlatform == TargetPlatform.iOS);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_init) return;
    _init = true;
    if (_pages.isEmpty) return;
    var start = 0;
    var resumed = false;
    final p = widget.args.page;
    if (p != null) {
      start = (p - 1).clamp(0, _pages.length - 1);
    } else {
      final sv = context.app.lastPage(_n);
      if (sv != null && sv > 0 && sv < _pages.length) {
        start = sv;
        resumed = true;
      }
    }
    _i = start;
    Analytics.track('read_start', issue: _n);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _afterGo(true);
      if (resumed) showToast(context, 'كمّلنا من الصفحة ${arNum(start + 1)}');
    });
  }

  @override
  void dispose() {
    if (_fs) SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    super.dispose();
  }

  void _afterGo(bool first) {
    context.app.saveLastPage(_n, _i);
    if (_i == _pages.length - 1) Analytics.track('read_end', issue: _n);
    for (final k in [_i - 1, _i + 1]) {
      if (k >= 0 && k < _pages.length) precacheImage(AssetImage(_pages[k].src), context);
    }
    final ctx = _thumbKeys[_i].currentContext;
    if (ctx != null) Scrollable.ensureVisible(ctx, alignment: .5, duration: (first || context.reduceMotion) ? Duration.zero : const Duration(milliseconds: 300), curve: kEase);
  }

  void _go(int n) {
    n = n.clamp(0, _pages.length - 1);
    if (n == _i) return;
    setState(() {
      _dir = n > _i ? 1 : -1;
      _i = n;
      _z = 0;
    });
    context.app.flipSound(); // صوت ورقة بتتقلّب (لو مش مقفول)
    _afterGo(false);
  }

  void _zoom(int n) => setState(() => _z = n.clamp(0, 3));

  void _toggleFs() {
    if (!_canFs) return;
    setState(() => _fs = !_fs);
    SystemChrome.setEnabledSystemUIMode(_fs ? SystemUiMode.immersiveSticky : SystemUiMode.edgeToEdge);
  }

  KeyEventResult _key(FocusNode node, KeyEvent e) {
    if (e is! KeyDownEvent || _pages.isEmpty) return KeyEventResult.ignored;
    final k = e.logicalKey;
    if (k == LogicalKeyboardKey.arrowLeft || k == LogicalKeyboardKey.pageDown) {
      _go(_i + 1);
    } else if (k == LogicalKeyboardKey.arrowRight || k == LogicalKeyboardKey.pageUp) {
      _go(_i - 1);
    } else if (k == LogicalKeyboardKey.home) {
      _go(0);
    } else if (k == LogicalKeyboardKey.end) {
      _go(_pages.length - 1);
    } else if (k == LogicalKeyboardKey.equal || k == LogicalKeyboardKey.add || k == LogicalKeyboardKey.numpadAdd) {
      _zoom(_z + 1);
    } else if (k == LogicalKeyboardKey.minus || k == LogicalKeyboardKey.numpadSubtract) {
      _zoom(_z - 1);
    } else if (k == LogicalKeyboardKey.keyF) {
      _toggleFs();
    } else {
      return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    final narrow = context.vw <= 760;

    if (_pages.isEmpty) {
      return SiteScaffold(
        page: 'read',
        footer: false,
        access: false,
        background: const Color(0xFF071F17),
        fixed: Padding(padding: const EdgeInsets.all(30), child: Text('مفيش صفحات للعدد ده لسه.', style: bodyStyle(pal.cr, 20.8))),
      );
    }

    Widget navBtn(bool prev) {
      final disabled = prev ? _i == 0 : _i == _pages.length - 1;
      final s = narrow ? 42.0 : 54.0;
      return Tap(
        onTap: disabled ? null : () => _go(prev ? _i - 1 : _i + 1),
        label: prev ? 'الصفحة السابقة' : 'الصفحة التالية',
        radius: s,
        builder: (c, st) => Opacity(
          opacity: disabled ? .3 : (narrow ? .92 : 1),
          child: AnimatedScale(
            scale: st.hover ? 1.08 : 1,
            duration: const Duration(milliseconds: 150),
            child: Container(
              width: s,
              height: s,
              decoration: BoxDecoration(color: pal.y, shape: BoxShape.circle, border: Border.all(color: pal.y, width: 3)),
              // العربي: السابق على اليمين والتالي على الشمال
              child: Icon(prev ? Icons.chevron_right : Icons.chevron_left, size: narrow ? 26 : 30, color: kDeepGreen, textDirection: TextDirection.ltr),
            ),
          ),
        ),
      );
    }

    final page = _pages[_i];
    final viewport = Listener(
      onPointerDown: (e) {
        if (_z == 0 && e.kind != PointerDeviceKind.mouse) _sx = e.position.dx;
      },
      onPointerUp: (e) {
        final sx = _sx;
        _sx = null;
        if (sx == null) return;
        final d = e.position.dx - sx;
        if (d.abs() > 50) _go(_i + (d > 0 ? 1 : -1)); // في العربي السحب لليمين = الصفحة التالية
      },
      onPointerCancel: (_) => _sx = null,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: AnimatedSwitcher(
          duration: context.reduceMotion ? Duration.zero : const Duration(milliseconds: 340),
          reverseDuration: context.reduceMotion ? Duration.zero : const Duration(milliseconds: 150),
          switchInCurve: kEase,
          switchOutCurve: Curves.easeIn,
          transitionBuilder: (child, anim) {
            final incoming = child.key == ValueKey<int>(_i);
            final begin = Offset((incoming ? -_dir : _dir) * .05, 0);
            return FadeTransition(opacity: anim, child: SlideTransition(position: Tween(begin: begin, end: Offset.zero).animate(anim), child: child));
          },
          layoutBuilder: (cur, prev) => Stack(fit: StackFit.expand, children: [...prev, if (cur != null) cur]),
          child: KeyedSubtree(
            key: ValueKey<int>(_i),
            child: _z == 0
                ? GestureDetector(
                    onTap: () => _zoom(1),
                    child: MouseRegion(cursor: SystemMouseCursors.zoomIn, child: Image.asset(page.src, fit: BoxFit.contain, width: double.infinity, height: double.infinity, semanticLabel: '${page.title}، صفحة ${arNum(_i + 1)} من ${arNum(_pages.length)}')),
                  )
                : LayoutBuilder(
                    builder: (c, k) => SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: SingleChildScrollView(
                        child: GestureDetector(
                          onTap: () => _zoom(0),
                          child: MouseRegion(cursor: SystemMouseCursors.zoomOut, child: Image.asset(page.src, width: k.maxWidth * _zoomF[_z], fit: BoxFit.fitWidth, semanticLabel: page.title)),
                        ),
                      ),
                    ),
                  ),
          ),
        ),
      ),
    );

    final stage = Padding(
      padding: EdgeInsets.fromLTRB(narrow ? 8 : 12, narrow ? 10 : 14, narrow ? 8 : 12, narrow ? 2 : 4),
      child: narrow
          ? Stack(children: [
              Positioned.fill(child: viewport),
              Positioned(right: 14, top: 0, bottom: 0, child: Center(child: navBtn(true))),
              Positioned(left: 14, top: 0, bottom: 0, child: Center(child: navBtn(false))),
            ])
          : Row(children: [navBtn(true), const SizedBox(width: 10), Expanded(child: viewport), const SizedBox(width: 10), navBtn(false)]),
    );

    final sliderW = min(420.0, max(220.0, context.vw * .4));
    final bar = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      child: Wrap(alignment: WrapAlignment.center, crossAxisAlignment: WrapCrossAlignment.center, spacing: 14, runSpacing: 10, children: [
        SizedBox(width: 120, child: Text('${arNum(_i + 1)} / ${arNum(_pages.length)}', textAlign: TextAlign.center, style: bodyStyle(pal.cr, 16.8, w: FontWeight.w500, height: 1.6))),
        SizedBox(
          width: sliderW,
          child: SliderTheme(
            data: SliderTheme.of(context).copyWith(activeTrackColor: pal.y, inactiveTrackColor: alpha(pal.cr, .25), thumbColor: pal.y, overlayColor: alpha(pal.y, .2), trackHeight: 4),
            child: Semantics(
              label: 'اختر الصفحة',
              child: Slider(
                value: (_i + 1).toDouble(),
                min: 1,
                max: _pages.length.toDouble(),
                divisions: _pages.length > 1 ? _pages.length - 1 : null,
                onChanged: _pages.length > 1 ? (v) => _go(v.round() - 1) : null,
              ),
            ),
          ),
        ),
        IconCircle(icon: Icons.zoom_out, label: 'تصغير', size: 40, onTap: _z == 0 ? null : () => _zoom(_z - 1)),
        IconCircle(icon: Icons.zoom_in, label: 'تكبير', size: 40, onTap: _z == 3 ? null : () => _zoom(_z + 1)),
        if (_canFs) IconCircle(icon: _fs ? Icons.fullscreen_exit : Icons.fullscreen, label: 'ملء الشاشة', size: 40, onTap: _toggleFs),
        if (context.app.soundAvailable) IconCircle(icon: context.app.soundOn ? Icons.volume_up_outlined : Icons.volume_off_outlined, label: context.app.soundOn ? 'إيقاف صوت التقليب' : 'تشغيل صوت التقليب', size: 40, selected: context.app.soundOn, onTap: () => context.app.setSoundOn(!context.app.soundOn)),
        IconCircle(icon: Icons.grid_view, label: 'إظهار/إخفاء الصور المصغرة', size: 40, selected: _thumbs, onTap: () => setState(() => _thumbs = !_thumbs)),
        LikeButton(issue: _n),
        if (_issue.pdf != null) NBtn(label: 'نزّل PDF', icon: Icons.file_download_outlined, kind: BtnKind.yellow, small: true, onTap: () => downloadIssue(context, _issue)),
      ]),
    );

    final th = narrow ? 64.0 : 84.0;
    final thumbs = AnimatedSize(
      duration: const Duration(milliseconds: 250),
      curve: kEase,
      alignment: Alignment.topCenter,
      child: !_thumbs
          ? const SizedBox(width: double.infinity)
          : SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: EdgeInsets.fromLTRB(14, 8, 14, 14 + MediaQuery.of(context).padding.bottom),
              child: Row(children: [
                for (var k = 0; k < _pages.length; k++)
                  Padding(
                    key: _thumbKeys[k],
                    padding: const EdgeInsetsDirectional.only(end: 10),
                    child: Tap(
                      onTap: () => _go(k),
                      label: _pages[k].title,
                      selected: k == _i,
                      radius: 8,
                      builder: (c, s) => AnimatedOpacity(
                        opacity: (k == _i || s.hover) ? 1 : .7,
                        duration: const Duration(milliseconds: 200),
                        child: Container(
                          decoration: BoxDecoration(borderRadius: BorderRadius.circular(8), border: Border.all(color: k == _i ? pal.y : const Color(0x00000000), width: 3)),
                          child: ClipRRect(borderRadius: BorderRadius.circular(5), child: Image.asset(_pages[k].src, height: th, fit: BoxFit.fitHeight, excludeFromSemantics: true)),
                        ),
                      ),
                    ),
                  ),
              ]),
            ),
    );

    return SiteScaffold(
      page: 'read',
      footer: false,
      access: false,
      background: const Color(0xFF071F17),
      fixed: Focus(
        autofocus: true,
        onKeyEvent: _key,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 460),
          child: Column(children: [
            Expanded(child: stage),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
              child: Text(page.title, textAlign: TextAlign.center, style: headStyle(pal.y, 19.2, height: 1.8)),
            ),
            bar,
            thumbs,
          ]),
        ),
      ),
    );
  }
}
