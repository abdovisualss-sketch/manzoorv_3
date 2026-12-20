// واجهة نظّور: زرار عايم (نظّور نفسه) بيفتح لوحة محادثة.
//  • موبايل (٧٦٠ أو أقل): اللوحة بتطلع من تحت زي ورقة فوق الصفحة (والشريط السفلي يفضل ظاهر)
//  • الأعرض: كارت في الركن
// بيتحط مرة واحدة جوه AppShell، والمحادثة نفسها محفوظة في NazzourChat.instance فتفضل وانت بتتنقّل بين الصفحات.
import 'dart:async';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../responsive.dart';
import '../services/nazzour_brain.dart';
import '../theme.dart';
import 'common.dart';
import 'nazzour.dart';

/// المسافة اللي نظّور بيبعد بيها عن حافة الشاشة على الشاشات الواسعة، عشان ميغطّيش شارة «+A» (حجم الخط) اللي في الركن.
/// لو عرض الشارة اتغيّر، غيّر الرقم ده بس.
const double _kPillGap = 172;

/// الطبقة اللي بتتحط فوق الصفحة: الزرار العايم + اللوحة
class NazzourLayer extends StatelessWidget {
  const NazzourLayer({super.key, this.bottomInset = 0});

  /// مسافة سفلية لو مفيش شريط تنقّل (حواف الجهاز)
  final double bottomInset;

  @override
  Widget build(BuildContext context) {
    // لو فيه صفحة اتفتحت فوق دي، منرسمش حاجة عشان نظّور ميتكررش
    if (ModalRoute.of(context)?.isCurrent == false) return const SizedBox.shrink();

    final app = AppScope.of(context);
    final chat = NazzourChat.instance..ensureLoaded();
    final mobile = context.isMobile;
    final kb = MediaQuery.viewInsetsOf(context).bottom;

    return LayoutBuilder(builder: (context, box) {
      final avail = box.maxHeight - kb - 8;
      final panelH = max(220.0, min(mobile ? box.maxHeight * .88 : box.maxHeight - 32, min(mobile ? 680.0 : 640.0, avail)));
      final panelW = mobile ? double.infinity : min(392.0, box.maxWidth - 32);

      return AnimatedBuilder(
        animation: chat,
        builder: (context, _) {
          final open = chat.open;
          return Stack(
            children: [
              if (mobile)
                Positioned.fill(
                  child: IgnorePointer(
                    ignoring: !open,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: chat.close,
                      child: AnimatedOpacity(
                        opacity: open ? 1 : 0,
                        duration: Duration(milliseconds: app.reduceMotion ? 0 : 220),
                        child: const ColoredBox(color: Color(0x59000000)),
                      ),
                    ),
                  ),
                ),
              if (!open && chat.loaded && !chat.hidden)
                _Launcher(
                  app: app,
                  size: mobile ? 66 : 92,
                  area: Size(box.maxWidth, box.maxHeight),
                  bottomInset: bottomInset,
                  leftGap: mobile ? 14 : _kPillGap,
                ),
              if (!open && chat.undoVisible)
                Positioned(
                  left: 16,
                  right: 16,
                  bottom: 14 + bottomInset,
                  child: Align(
                    alignment: Alignment.bottomCenter,
                    child: _FadeIn(child: _UndoToast(pal: app.pal, onUndo: chat.restore)),
                  ),
                ),
              PositionedDirectional(
                start: mobile ? 0 : null,
                end: mobile ? 0 : 16,
                bottom: mobile ? kb : 16 + bottomInset,
                child: AnimatedSwitcher(
                  duration: Duration(milliseconds: app.reduceMotion ? 0 : 340),
                  reverseDuration: Duration(milliseconds: app.reduceMotion ? 0 : 180),
                  switchInCurve: kEase,
                  switchOutCurve: Curves.easeIn,
                  transitionBuilder: (child, anim) => FadeTransition(
                    opacity: anim,
                    child: SlideTransition(
                      position: Tween<Offset>(begin: const Offset(0, .1), end: Offset.zero).animate(anim),
                      child: ScaleTransition(scale: Tween<double>(begin: .96, end: 1).animate(anim), alignment: Directionality.of(context) == TextDirection.rtl ? Alignment.bottomLeft : Alignment.bottomRight, child: child),
                    ),
                  ),
                  child: open
                      ? _Panel(key: const ValueKey('nz-panel'), width: panelW, height: panelH, mobile: mobile)
                      : const SizedBox.shrink(key: ValueKey('nz-closed')),
                ),
              ),
            ],
          );
        },
      );
    });
  }
}

// ===================== الزرار العايم =====================

/// نظّور العايم: بيتسحب في أي مكان وبيلزق في أقرب حافة، وفيه ✕ بيشيله (وبترجّعه من الإعدادات أو من «تراجع»)
class _Launcher extends StatefulWidget {
  const _Launcher({required this.app, required this.size, required this.area, required this.bottomInset, required this.leftGap});
  final AppController app;
  final double size, bottomInset, leftGap;
  final Size area;
  @override
  State<_Launcher> createState() => _LauncherState();
}

class _LauncherState extends State<_Launcher> {
  Timer? _show, _hide;
  bool _tag = false; // الشارة ظاهرة دلوقتي
  bool _tagEver = false; // الشارة اتعرضت قبل كده
  Offset? _live; // مكانه وهو بيتسحب (left, bottom)

  @override
  void initState() {
    super.initState();
    final chat = NazzourChat.instance;
    if (!chat.tagSeen) {
      // شارة الترحيب بتطلع مرة واحدة في كل فتحة للموقع
      _show = Timer(const Duration(milliseconds: 1200), () {
        if (!mounted || chat.open) return;
        chat.tagSeen = true;
        setState(() {
          _tag = true;
          _tagEver = true;
        });
        _hide = Timer(const Duration(seconds: 8), () {
          if (mounted) setState(() => _tag = false);
        });
      });
    }
  }

  @override
  void dispose() {
    _show?.cancel();
    _hide?.cancel();
    super.dispose();
  }

  double get _base => 12 + widget.bottomInset;
  double get _maxLift => max(0.0, widget.area.height - widget.size - 8 - _base);
  double _dockX(bool right) => right ? widget.area.width - 14 - widget.size : widget.leftGap;
  static double _clamp(double v, double lo, double hi) => v < lo ? lo : (v > hi ? hi : v);

  @override
  Widget build(BuildContext context) {
    final app = widget.app;
    final pal = app.pal;
    final chat = NazzourChat.instance;
    final reduce = app.reduceMotion;
    final size = widget.size;
    final area = widget.area;
    void open() => chat.openPanel(app);

    final dockX = _dockX(chat.dockRight);
    final dockY = _base + min(chat.lift, _maxLift);
    final x = _live?.dx ?? dockX;
    final y = _live?.dy ?? dockY;
    final onLeft = x + size / 2 < area.width / 2; // في نص الشاشة الشمال: الشارة ناحية اليمين

    final me = Tap(
      onTap: open,
      label: 'اسأل نظّور',
      radius: 99,
      builder: (c, s) => AnimatedScale(
        scale: s.down ? .92 : (s.hover ? 1.07 : 1),
        duration: const Duration(milliseconds: 160),
        curve: kEase,
        child: Nazzour(size: size, mood: _live != null ? NazzourMood.surprised : (_tag ? NazzourMood.greeting : NazzourMood.idle), maxFps: 30),
      ),
    );

    final closeBtn = Tap(
      onTap: chat.hide,
      label: 'إخفاء نظّور',
      radius: 99,
      builder: (c, s) => SizedBox(
        width: 32,
        height: 32,
        child: Center(
          child: Container(
            width: 20,
            height: 20,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: pal.card,
              border: Border.all(color: pal.dark && !pal.hc ? alpha(pal.fg, .6) : pal.line, width: 1.5),
            ),
            child: Icon(Icons.close_rounded, size: 13, color: pal.fg),
          ),
        ),
      ),
    );

    // الشخصية + ✕ في الركن البعيد عن الشارة (جوه حدود الصندوق عشان يتلمس)
    final charBox = SizedBox(
      width: size,
      height: size,
      child: Stack(
        children: [
          Positioned.fill(
            child: GestureDetector(
              onPanStart: (_) => setState(() {
                _live = Offset(x, y);
                _tag = false;
              }),
              onPanUpdate: (d) => setState(() {
                final p = _live ?? Offset(x, y);
                _live = Offset(
                  _clamp(p.dx + d.delta.dx, 4, max(4.0, area.width - size - 4)),
                  _clamp(p.dy - d.delta.dy, _base, _base + _maxLift),
                );
              }),
              onPanEnd: (_) {
                final p = _live;
                if (p == null) return;
                chat.setDock(p.dx + size / 2 > area.width / 2, p.dy - _base);
                setState(() => _live = null);
              },
              child: me,
            ),
          ),
          Positioned(top: 0, left: onLeft ? 0 : null, right: onLeft ? null : 0, child: closeBtn),
        ],
      ),
    );

    final badgeMax = min(220.0, max(120.0, onLeft ? area.width - (x + size) - 10 : x - 10));
    final badge = IgnorePointer(
      ignoring: !_tag,
      child: AnimatedScale(
        scale: _tag ? 1 : 0,
        alignment: onLeft ? Alignment.centerLeft : Alignment.centerRight, // ناحية نظّور
        duration: Duration(milliseconds: reduce ? 0 : (_tag ? 520 : 220)),
        curve: _tag ? kSpring : Curves.easeIn,
        child: AnimatedOpacity(
          opacity: _tag ? 1 : 0,
          duration: Duration(milliseconds: reduce ? 0 : 200),
          child: _WelcomeBadge(pal: pal, onTap: open, tailLeft: onLeft, maxWidth: badgeMax),
        ),
      ),
    );

    return Positioned.fill(
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          if (_tagEver)
            Positioned(
              left: onLeft ? x + size + 6 : null,
              right: onLeft ? null : area.width - x + 6,
              bottom: y + size * .28,
              child: badge,
            ),
          AnimatedPositioned(
            duration: Duration(milliseconds: (_live != null || reduce) ? 0 : 280),
            curve: kEase,
            left: x,
            bottom: y,
            width: size,
            height: size,
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: reduce ? 1.0 : .5, end: 1.0),
              duration: Duration(milliseconds: reduce ? 0 : 500),
              curve: kSpring,
              builder: (c, v, ch) => Transform.scale(scale: v, alignment: Alignment.bottomCenter, child: ch),
              child: charBox,
            ),
          ),
        ],
      ),
    );
  }
}

/// شارة «أهلًا بيك، نورتنا!» (دوس عليها يشرحلك المنصة)
class _WelcomeBadge extends StatelessWidget {
  const _WelcomeBadge({required this.pal, required this.onTap, required this.tailLeft, required this.maxWidth});
  final Pal pal;
  final VoidCallback onTap;
  final bool tailLeft; // السهم ناحية الشمال (نظّور على شمال الشارة)
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    final border = pal.hc ? pal.line : pal.g;
    return Tap(
      onTap: onTap,
      label: 'أهلًا بيك، نورتنا! دوس عشان أشرحلك المنصة',
      radius: 18,
      builder: (c, s) => Stack(
        clipBehavior: Clip.none,
        children: [
          // السهم ناحية نظّور (بيتغطّى نصه تحت الشارة)
          Positioned(
            left: tailLeft ? -7 : null,
            right: tailLeft ? null : -7,
            width: 14,
            top: 0,
            bottom: 0,
            child: Center(
              child: Transform.rotate(
                angle: pi / 4,
                child: Container(width: 14, height: 14, decoration: BoxDecoration(color: pal.y, border: Border.all(color: border, width: 2))),
              ),
            ),
          ),
          Container(
            constraints: BoxConstraints(maxWidth: maxWidth),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            decoration: BoxDecoration(
              color: pal.y,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: border, width: 2),
              boxShadow: [BoxShadow(color: pal.shadow, offset: Offset(0, s.down ? 1 : 3))],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('أهلًا بيك، نورتنا!', style: bodyStyle(pal.g, 15.5, w: FontWeight.w700, height: 1.4)),
                Text('دوس عليّا أشرحلك المنصة', style: bodyStyle(alpha(pal.g, .8), 12.5, height: 1.4)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// «اتشال نظّور» + زرار تراجع
class _UndoToast extends StatelessWidget {
  const _UndoToast({required this.pal, required this.onUndo});
  final Pal pal;
  final VoidCallback onUndo;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(maxWidth: 420),
      padding: const EdgeInsetsDirectional.only(start: 18, end: 8, top: 8, bottom: 8),
      decoration: BoxDecoration(
        color: pal.dark && !pal.hc ? pal.g2 : pal.g,
        borderRadius: BorderRadius.circular(99),
        border: pal.hc ? Border.all(color: pal.line, width: 2) : null,
        boxShadow: const [BoxShadow(color: Color(0x33000000), blurRadius: 16, offset: Offset(0, 4))],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(child: Text('اتشال نظّور. تقدر ترجّعه من الإعدادات.', style: bodyStyle(pal.cr, 14, height: 1.4))),
          const SizedBox(width: 10),
          Tap(
            onTap: onUndo,
            label: 'تراجع',
            radius: 99,
            builder: (c, s) => Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              decoration: BoxDecoration(color: s.hover || s.down ? pal.cr : pal.y, borderRadius: BorderRadius.circular(99)),
              child: Text('تراجع', style: bodyStyle(pal.g, 14, w: FontWeight.w700, height: 1.3)),
            ),
          ),
        ],
      ),
    );
  }
}

/// صف «إظهار نظّور» لصفحة الإعدادات: حطّه فيها بسطر واحد `const NazzourSettingTile()`
class NazzourSettingTile extends StatelessWidget {
  const NazzourSettingTile({super.key});

  @override
  Widget build(BuildContext context) {
    final pal = AppScope.of(context).pal;
    final chat = NazzourChat.instance..ensureLoaded();
    final lineC = pal.dark && !pal.hc ? alpha(pal.fg, .5) : pal.line;
    return AnimatedBuilder(
      animation: chat,
      builder: (context, _) {
        final on = !chat.hidden;
        return Tap(
          onTap: () {
            if (on) {
              chat.hide(undo: false);
            } else {
              chat.restore();
            }
          },
          label: on ? 'نظّور ظاهر، دوس عشان تخفيه' : 'نظّور مخفي، دوس عشان تظهره',
          selected: on,
          radius: 18,
          builder: (c, s) => Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: pal.card,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: s.hover ? lineC : alpha(lineC, .35), width: 1.5),
            ),
            child: Row(
              children: [
                Nazzour(size: 46, maxFps: 20),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('إظهار نظّور', style: bodyStyle(pal.fg, 16, w: FontWeight.w700, height: 1.4)),
                      Text('مرشدك في المنصة: بيظهر في ركن الشاشة وبيجاوب أسئلتك.', style: bodyStyle(pal.muted, 13, height: 1.5)),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  curve: kEase,
                  width: 50,
                  height: 30,
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(
                    color: on ? pal.y : alpha(pal.fg, .12),
                    borderRadius: BorderRadius.circular(99),
                    border: Border.all(color: lineC, width: 2),
                  ),
                  child: AnimatedAlign(
                    duration: const Duration(milliseconds: 180),
                    curve: kEase,
                    alignment: on ? AlignmentDirectional.centerEnd : AlignmentDirectional.centerStart,
                    child: Container(width: 20, height: 20, decoration: BoxDecoration(shape: BoxShape.circle, color: on ? pal.g : pal.muted)),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

// ===================== اللوحة =====================

class _Panel extends StatefulWidget {
  const _Panel({super.key, required this.width, required this.height, required this.mobile});
  final double width, height;
  final bool mobile;
  @override
  State<_Panel> createState() => _PanelState();
}

class _PanelState extends State<_Panel> {
  final _chat = NazzourChat.instance;
  final _sc = ScrollController();
  final _input = TextEditingController();
  final _focus = FocusNode();
  bool _typing = false;

  @override
  void initState() {
    super.initState();
    _chat.addListener(_onChat);
    _input.addListener(() {
      final t = _input.text.isNotEmpty;
      if (t != _typing && mounted) setState(() => _typing = t);
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _toBottom(jump: true);
      // الكيبورد مبيطلعش لوحده على الموبايل
      if (!widget.mobile && _chat.takeFocusRequest() && mounted) _focus.requestFocus();
    });
  }

  @override
  void dispose() {
    _chat.removeListener(_onChat);
    _sc.dispose();
    _input.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _onChat() {
    if (!mounted) return;
    WidgetsBinding.instance.addPostFrameCallback((_) => _toBottom());
  }

  void _toBottom({bool jump = false}) {
    if (!mounted || !_sc.hasClients) return;
    final to = _sc.position.maxScrollExtent;
    if (jump || AppScope.of(context).reduceMotion) {
      _sc.jumpTo(to);
    } else {
      _sc.animateTo(to, duration: const Duration(milliseconds: 300), curve: kEase);
    }
  }

  void _send([String? text, String? topic]) {
    final t = (text ?? _input.text).trim();
    if (t.isEmpty || _chat.thinking) return;
    if (text == null) {
      _input.clear();
      _focus.requestFocus();
    }
    _chat.ask(AppScope.of(context), t, topic: topic);
  }

  void _act(NzAction a) {
    final app = AppScope.of(context);
    final route = a.route;
    if (route != null) {
      if (widget.mobile) _chat.close(); // على الموبايل الصفحة لازم تبان
      goTo(context, route);
    } else {
      _chat.runAction(a, app);
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final pal = app.pal;
    final mobile = widget.mobile;
    final lineC = pal.dark ? alpha(pal.fg, .5) : pal.line;

    return CallbackShortcuts(
      bindings: {const SingleActivator(LogicalKeyboardKey.escape): _chat.close},
      child: Semantics(
        container: true,
        label: 'محادثة مع نظّور',
        child: Container(
          width: widget.width,
          height: widget.height,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: pal.bg,
            borderRadius: mobile ? const BorderRadius.vertical(top: Radius.circular(26)) : BorderRadius.circular(24),
            border: mobile ? Border(top: BorderSide(color: lineC, width: 2)) : Border.all(color: lineC, width: 2),
            boxShadow: mobile ? const [BoxShadow(color: Color(0x33000000), blurRadius: 24, offset: Offset(0, -4))] : [BoxShadow(color: pal.shadow, offset: const Offset(6, 8))],
          ),
          child: AnimatedBuilder(
            animation: _chat,
            builder: (context, _) => Column(
              children: [
                _header(pal),
                Expanded(child: _messages(app, pal)),
                _inputBar(pal),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _header(Pal pal) {
    final titleC = pal.glass ? pal.fg : pal.cr;
    final subC = pal.glass ? pal.muted : alpha(pal.cr, .85);
    Widget iconBtn(IconData i, String label, VoidCallback f) => Tap(
          onTap: f,
          label: label,
          radius: 99,
          builder: (c, s) => Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(shape: BoxShape.circle, color: alpha(titleC, s.hover || s.down ? .16 : 0)),
            child: Icon(i, size: 22, color: titleC),
          ),
        );

    return Container(
      padding: const EdgeInsetsDirectional.only(start: 12, end: 8, top: 6, bottom: 6),
      decoration: BoxDecoration(
        color: pal.glass ? pal.card : pal.g,
        border: Border(bottom: BorderSide(color: pal.glass ? alpha(pal.line, .16) : pal.y, width: pal.glass ? 1 : 3)),
      ),
      child: Row(
        children: [
          Nazzour(size: 70, mood: _chat.mood, talking: _chat.talking, look: _typing && !_chat.thinking ? const Offset(0, .9) : null),
          const SizedBox(width: 6),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('نظّور', style: headStyle(titleC, 24, height: 1.2)),
                Text('مرشدك في منظور', style: bodyStyle(subC, 13.5, height: 1.4)),
              ],
            ),
          ),
          iconBtn(Icons.refresh_rounded, 'ابدأ محادثة جديدة', () => _chat.reset(AppScope.of(context))),
          iconBtn(Icons.close_rounded, 'قفل', _chat.close),
        ],
      ),
    );
  }

  Widget _messages(AppController app, Pal pal) {
    final msgs = _chat.messages;
    final items = <Widget>[];
    for (var i = 0; i < msgs.length; i++) {
      final m = msgs[i];
      final last = i == msgs.length - 1;
      items.add(m.fromBot
          ? _BotBubble(key: ObjectKey(m), msg: m, pal: pal, reduce: app.reduceMotion, onDone: () => _chat.revealed(m))
          : _UserBubble(msg: m, pal: pal));
      if (last && m.fromBot && m.revealed && (m.actions.isNotEmpty || m.chips.isNotEmpty)) {
        items.add(_Replies(
          key: ObjectKey(m.chips),
          msg: m,
          pal: pal,
          reduce: app.reduceMotion,
          onAct: _act,
          onChip: (c) => _send(c.label, c.topic),
        ));
      }
    }
    if (_chat.thinking) items.add(_Typing(pal: pal, reduce: app.reduceMotion));

    return ListView.separated(
      controller: _sc,
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
      itemCount: items.length,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (_, i) => items[i],
    );
  }

  Widget _inputBar(Pal pal) {
    OutlineInputBorder ob(Color c, [double w = 1.5]) => OutlineInputBorder(borderRadius: BorderRadius.circular(99), borderSide: BorderSide(color: c, width: w));
    final off = _chat.thinking;
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
      decoration: BoxDecoration(color: pal.card, border: Border(top: BorderSide(color: alpha(pal.line, .16)))),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: _input,
              focusNode: _focus,
              textInputAction: TextInputAction.send,
              onSubmitted: (_) => _send(),
              style: bodyStyle(pal.fg, 16, height: 1.5),
              cursorColor: pal.accent,
              decoration: InputDecoration(
                hintText: 'اكتب سؤالك لنظّور…',
                hintStyle: bodyStyle(pal.muted, 15, height: 1.4),
                isDense: true,
                filled: true,
                fillColor: pal.bg,
                contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                border: ob(alpha(pal.line, .3)),
                enabledBorder: ob(alpha(pal.line, .3)),
                focusedBorder: ob(pal.accent, 2),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Opacity(
            opacity: off ? .5 : 1,
            child: Tap(
              onTap: () => _send(),
              label: 'إرسال',
              radius: 99,
              builder: (c, s) => AnimatedScale(
                scale: s.down ? .92 : 1,
                duration: const Duration(milliseconds: 140),
                curve: kEase,
                child: Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(color: pal.y, shape: BoxShape.circle, border: Border.all(color: pal.hc ? pal.line : pal.g, width: 2)),
                  child: Icon(Icons.arrow_upward_rounded, size: 24, color: pal.g),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ===================== الفقاعات =====================

class _UserBubble extends StatelessWidget {
  const _UserBubble({required this.msg, required this.pal});
  final NzMessage msg;
  final Pal pal;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: AlignmentDirectional.centerEnd,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * .8),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          decoration: BoxDecoration(
            color: pal.dark && !pal.hc ? pal.g2 : pal.g,
            borderRadius: const BorderRadiusDirectional.only(topStart: Radius.circular(18), topEnd: Radius.circular(18), bottomStart: Radius.circular(18), bottomEnd: Radius.circular(5)),
            border: pal.hc ? Border.all(color: pal.line, width: 2) : null,
          ),
          child: Text(msg.text, style: bodyStyle(pal.cr, 15.5, height: 1.6)),
        ),
      ),
    );
  }
}

/// رد نظّور: النص بيتكتب حرف حرف (والمساحة محجوزة من الأول عشان الفقاعة متنططش)
class _BotBubble extends StatefulWidget {
  const _BotBubble({super.key, required this.msg, required this.pal, required this.reduce, required this.onDone});
  final NzMessage msg;
  final Pal pal;
  final bool reduce;
  final VoidCallback onDone;
  @override
  State<_BotBubble> createState() => _BotBubbleState();
}

class _BotBubbleState extends State<_BotBubble> with SingleTickerProviderStateMixin {
  AnimationController? _c;

  @override
  void initState() {
    super.initState();
    final m = widget.msg;
    if (m.revealed) return;
    if (widget.reduce) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) widget.onDone();
      });
      return;
    }
    final ms = (m.text.length * 16).clamp(500, 2600).toInt();
    _c = AnimationController(vsync: this, duration: Duration(milliseconds: ms))
      ..addStatusListener((s) {
        if (s == AnimationStatus.completed) widget.onDone();
      })
      ..forward();
  }

  @override
  void dispose() {
    _c?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final pal = widget.pal;
    final full = widget.msg.text;
    final style = bodyStyle(pal.fg, 15.5, height: 1.75);
    final c = _c;

    Widget text() {
      if (c == null || widget.msg.revealed || c.isCompleted) return Text(full, style: style);
      return AnimatedBuilder(
        animation: c,
        builder: (_, __) {
          final n = (full.length * c.value).floor().clamp(0, full.length).toInt();
          return Text.rich(
            TextSpan(children: [
              TextSpan(text: full.substring(0, n)),
              TextSpan(text: full.substring(n), style: const TextStyle(color: Color(0x00000000))),
            ]),
            style: style,
          );
        },
      );
    }

    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * .86),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: pal.card,
            borderRadius: const BorderRadiusDirectional.only(topStart: Radius.circular(5), topEnd: Radius.circular(18), bottomStart: Radius.circular(18), bottomEnd: Radius.circular(18)),
            border: Border.all(color: alpha(pal.line, pal.hc ? 1 : .18), width: 1.5),
          ),
          child: text(),
        ),
      ),
    );
  }
}

/// «نظّور بيكتب…»
class _Typing extends StatefulWidget {
  const _Typing({required this.pal, required this.reduce});
  final Pal pal;
  final bool reduce;
  @override
  State<_Typing> createState() => _TypingState();
}

class _TypingState extends State<_Typing> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1200));

  @override
  void initState() {
    super.initState();
    if (!widget.reduce) _c.repeat();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final pal = widget.pal;
    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: Semantics(
        label: 'نظّور بيكتب',
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            color: pal.card,
            borderRadius: const BorderRadiusDirectional.only(topStart: Radius.circular(5), topEnd: Radius.circular(18), bottomStart: Radius.circular(18), bottomEnd: Radius.circular(18)),
            border: Border.all(color: alpha(pal.line, pal.hc ? 1 : .18), width: 1.5),
          ),
          child: AnimatedBuilder(
            animation: _c,
            builder: (_, __) => Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var i = 0; i < 3; i++)
                  Container(
                    margin: const EdgeInsets.symmetric(horizontal: 3),
                    width: 8,
                    height: 8,
                    transform: Matrix4.translationValues(0, widget.reduce ? 0 : -4 * max(0.0, sin(_c.value * 2 * pi - i * .9)), 0),
                    decoration: BoxDecoration(shape: BoxShape.circle, color: pal.accent),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// أزرار الرد (فتح صفحة / تنفيذ) + الاقتراحات
class _Replies extends StatelessWidget {
  const _Replies({super.key, required this.msg, required this.pal, required this.reduce, required this.onAct, required this.onChip});
  final NzMessage msg;
  final Pal pal;
  final bool reduce;
  final void Function(NzAction) onAct;
  final void Function(NzChip) onChip;

  @override
  Widget build(BuildContext context) {
    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (msg.actions.isNotEmpty)
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [for (final a in msg.actions) _Pill(label: a.label, pal: pal, filled: true, onTap: () => onAct(a))],
          ),
        if (msg.actions.isNotEmpty && msg.chips.isNotEmpty) const SizedBox(height: 12),
        if (msg.chips.isNotEmpty)
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [for (final c in msg.chips) _Pill(label: c.label, pal: pal, filled: false, onTap: () => onChip(c))],
          ),
      ],
    );
    return reduce ? body : _FadeIn(child: body);
  }
}

class _Pill extends StatelessWidget {
  const _Pill({required this.label, required this.pal, required this.filled, required this.onTap});
  final String label;
  final Pal pal;
  final bool filled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final lineC = pal.dark && !pal.hc ? alpha(pal.fg, .6) : pal.line;
    return Tap(
      onTap: onTap,
      label: label,
      radius: 99,
      builder: (c, s) {
        final lit = filled || s.hover || s.down;
        return AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          curve: kEase,
          transform: Matrix4.translationValues(0, filled && s.down ? 2 : 0, 0),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: lit ? pal.y : const Color(0x00000000),
            borderRadius: BorderRadius.circular(99),
            border: Border.all(color: filled ? (pal.hc ? pal.line : pal.g) : lineC, width: 2),
            boxShadow: filled ? [BoxShadow(color: pal.shadow, offset: Offset(0, s.down ? 1 : 3))] : null,
          ),
          child: Text(label, style: bodyStyle(lit ? pal.g : pal.fg, 14.5, w: FontWeight.w700, height: 1.35)),
        );
      },
    );
  }
}

class _FadeIn extends StatelessWidget {
  const _FadeIn({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (AppScope.of(context).reduceMotion) return child;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.0, end: 1.0),
      duration: const Duration(milliseconds: 320),
      curve: kEase,
      builder: (c, t, ch) => Opacity(opacity: t.clamp(0.0, 1.0), child: Transform.translate(offset: Offset(0, 10 * (1 - t)), child: ch)),
      child: child,
    );
  }
}
