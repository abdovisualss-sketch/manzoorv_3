// الحركة: ظهور تدريجي، دخول بالتتابع، نبضة الكلمة المميزة، شريط متحرك، نجوم، اهتزاز، انتقال الدارك/لايت
import 'dart:async';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';

import '../app_state.dart';
import '../theme.dart';
import 'common.dart';

/// بيوصّل ScrollController الصفحة لعناصر الظهور التدريجي
class ScrollScope extends InheritedWidget {
  const ScrollScope({super.key, required this.controller, required super.child});
  final ScrollController controller;
  static ScrollController? maybeOf(BuildContext c) => c.dependOnInheritedWidgetOfExactType<ScrollScope>()?.controller;
  @override
  bool updateShouldNotify(ScrollScope old) => old.controller != controller;
}

/// بيقول لـbuilder «ظهرت» مرة واحدة أول ما العنصر يدخل الشاشة
class OnceVisible extends StatefulWidget {
  const OnceVisible({super.key, required this.builder, this.threshold = .94, this.delay = Duration.zero});
  final Widget Function(BuildContext context, bool visible) builder;
  final double threshold; // نسبة من ارتفاع الشاشة
  final Duration delay;
  @override
  State<OnceVisible> createState() => _OnceVisibleState();
}

class _OnceVisibleState extends State<OnceVisible> {
  bool _vis = false, _armed = false;
  ScrollController? _sc;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final sc = ScrollScope.maybeOf(context);
    if (sc != _sc) {
      _sc?.removeListener(_check);
      _sc = sc;
      if (!_vis && !_armed) _sc?.addListener(_check);
    }
    WidgetsBinding.instance.addPostFrameCallback((_) => _check());
  }

  @override
  void dispose() {
    _sc?.removeListener(_check);
    super.dispose();
  }

  void _check() {
    if (_vis || _armed || !mounted) return;
    final ro = context.findRenderObject();
    if (ro is! RenderBox || !ro.attached || !ro.hasSize) return;
    final top = ro.localToGlobal(Offset.zero).dy;
    if (top < MediaQuery.of(context).size.height * widget.threshold) {
      _armed = true;
      _sc?.removeListener(_check);
      if (widget.delay == Duration.zero) {
        setState(() => _vis = true);
      } else {
        Timer(widget.delay, () {
          if (mounted) setState(() => _vis = true);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _vis);
}

enum RevealDir { up, fromLeft, fromRight, scale }

/// ظهور العنصر عند التمرير (زي .rv): بيطلع من تحت، أو من الجنب، أو بيكبّر
class Reveal extends StatelessWidget {
  const Reveal({super.key, required this.child, this.dir = RevealDir.up, this.delayMs = 0});
  final Widget child;
  final RevealDir dir;
  final int delayMs;

  @override
  Widget build(BuildContext context) {
    if (context.reduceMotion) return child;
    return OnceVisible(
      delay: Duration(milliseconds: delayMs),
      builder: (c, vis) {
        Widget at(double t) {
          final k = 1 - t;
          Offset o = Offset(0, 30 * k);
          double s = 1;
          if (dir == RevealDir.fromLeft) o = Offset(-44 * k, 0);
          if (dir == RevealDir.fromRight) o = Offset(44 * k, 0);
          if (dir == RevealDir.scale) {
            o = Offset.zero;
            s = .92 + .08 * t;
          }
          return Opacity(
            opacity: t.clamp(0.0, 1.0),
            child: Transform.translate(offset: o, child: Transform.scale(scale: s, child: child)),
          );
        }

        if (!vis) return at(0);
        return TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: 1),
          duration: const Duration(milliseconds: 800),
          curve: kEase,
          builder: (c, t, _) => at(t),
        );
      },
    );
  }
}

/// دخول بالتتابع (زي .stagger): بيطلع من تحت بعد تأخير
class Rise extends StatefulWidget {
  const Rise({super.key, required this.child, this.index = 0, this.delayMs, this.dy = 28, this.ms = 900});
  final Widget child;
  final int index;
  final int? delayMs;
  final double dy;
  final int ms;
  @override
  State<Rise> createState() => _RiseState();
}

class _RiseState extends State<Rise> {
  bool _go = false;
  @override
  void initState() {
    super.initState();
    Future.delayed(Duration(milliseconds: widget.delayMs ?? (120 + widget.index * 110)), () {
      if (mounted) setState(() => _go = true);
    });
  }

  @override
  Widget build(BuildContext context) {
    if (context.reduceMotion) return widget.child;
    if (!_go) return Opacity(opacity: 0, child: widget.child);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: widget.ms),
      curve: kEase,
      builder: (c, t, ch) => Opacity(opacity: t.clamp(0.0, 1.0), child: Transform.translate(offset: Offset(0, widget.dy * (1 - t)), child: ch)),
      child: widget.child,
    );
  }
}

/// الكلمة المظلّلة في العنوان (<mark>): خلفية صفراء + نبضة خفيفة لما العنوان يظهر
class PopMark extends StatelessWidget {
  const PopMark(this.text, {super.key, required this.size});
  final String text;
  final double size;

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    final mark = Container(
      padding: EdgeInsets.symmetric(horizontal: size * .32, vertical: size * .02),
      decoration: BoxDecoration(color: pal.y, borderRadius: BorderRadius.circular(size * .3)),
      child: Text(text, style: headStyle(const Color(0xFF0E3B2C), size, height: 1.3)),
    );
    if (context.reduceMotion) return mark;
    return OnceVisible(
      threshold: .8,
      builder: (c, vis) {
        if (!vis) return mark;
        return TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: 1),
          duration: const Duration(milliseconds: 750),
          curve: kEase,
          builder: (c, t, ch) => Transform.rotate(
            angle: (-4 * (1 - t) + sin(pi * t) * 1) * pi / 180,
            child: Transform.scale(scale: .82 + .18 * t + .08 * sin(pi * t), child: ch),
          ),
          child: mark,
        );
      },
    );
  }
}

/// حركة طفو (bob): بتطلع وتنزل بشكل ناعم
class Bob extends StatefulWidget {
  const Bob({super.key, required this.child, this.seconds = 5, this.dy = 12, this.phase = 0});
  final Widget child;
  final double seconds, dy, phase;
  @override
  State<Bob> createState() => _BobState();
}

class _BobState extends State<Bob> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: Duration(milliseconds: (widget.seconds * 500).round()));
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_started && !context.reduceMotion) {
      _started = true;
      _c.value = widget.phase;
      _c.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _c,
        child: widget.child,
        builder: (c, ch) => Transform.translate(offset: Offset(0, -widget.dy * Curves.easeInOut.transform(_c.value)), child: ch),
      );
}

/// نجمة مرسومة (✦ ✺) من غير ما نعتمد على خط الرموز
class StarShape extends StatelessWidget {
  const StarShape({super.key, this.size = 48, required this.color, this.points = 4, this.inner = .38});
  final double size, inner;
  final Color color;
  final int points;
  @override
  Widget build(BuildContext context) => SizedBox(width: size, height: size, child: CustomPaint(painter: _StarPainter(color, points, inner)));
}

class _StarPainter extends CustomPainter {
  _StarPainter(this.color, this.points, this.inner);
  final Color color;
  final int points;
  final double inner;
  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height / 2);
    final r = size.width / 2;
    final path = Path();
    for (var i = 0; i < points * 2; i++) {
      final rad = i.isEven ? r : r * inner;
      final a = -pi / 2 + i * pi / points;
      final p = Offset(c.dx + rad * cos(a), c.dy + rad * sin(a));
      if (i == 0) {
        path.moveTo(p.dx, p.dy);
      } else {
        path.lineTo(p.dx, p.dy);
      }
    }
    path.close();
    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_StarPainter o) => o.color != color || o.points != points || o.inner != inner;
}

/// الشريط الأصفر المتحرك (.mq)
class Marquee extends StatefulWidget {
  const Marquee({super.key, required this.unit, this.seconds = 28, this.repeat = 6});
  final Widget unit;
  final double seconds;
  final int repeat;
  @override
  State<Marquee> createState() => _MarqueeState();
}

class _MarqueeState extends State<Marquee> with SingleTickerProviderStateMixin {
  final _sc = ScrollController();
  final _unitKey = GlobalKey();
  Ticker? _ticker;
  double _unitWidth = 0;

  void _measureUnit() {
    if (!mounted) return;
    final ctx = _unitKey.currentContext;
    final box = ctx?.findRenderObject() as RenderBox?;
    if (box != null && box.hasSize && box.size.width > 0) {
      _unitWidth = box.size.width;
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    WidgetsBinding.instance.addPostFrameCallback((_) => _measureUnit());
    if (_ticker == null && !context.reduceMotion) {
      _ticker = createTicker((elapsed) {
        if (_unitWidth <= 0) {
          _measureUnit();
        }
        final w = _unitWidth;
        if (w <= 0 || !_sc.hasClients || !_sc.position.hasContentDimensions) return;
        final speed = 2 * w / widget.seconds; // بكسل / ثانية
        final off = (elapsed.inMicroseconds / 1e6 * speed) % w;
        _sc.jumpTo(off.clamp(0.0, _sc.position.maxScrollExtent));
      })..start();
    }
  }

  @override
  void dispose() {
    _ticker?.dispose();
    _sc.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    WidgetsBinding.instance.addPostFrameCallback((_) => _measureUnit());
    return SingleChildScrollView(
      controller: _sc,
      scrollDirection: Axis.horizontal,
      physics: const NeverScrollableScrollPhysics(),
      child: Row(
        children: [
          for (var i = 0; i < widget.repeat; i++)
            KeyedSubtree(key: i == 0 ? _unitKey : null, child: widget.unit),
        ],
      ),
    );
  }
}

/// اهتزاز الفورم لما فيه خطأ
class Shake extends StatefulWidget {
  const Shake({super.key, required this.child});
  final Widget child;
  @override
  State<Shake> createState() => ShakeState();
}

class ShakeState extends State<Shake> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 450));
  static const _keys = [0.0, 9.0, -8.0, 5.0, -3.0, 0.0];

  void shake() {
    if (context.reduceMotion) return;
    _c.forward(from: 0);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _c,
        child: widget.child,
        builder: (c, ch) {
          final t = _c.value * 5;
          final i = t.floor().clamp(0, 4);
          final dx = _keys[i] + (_keys[i + 1] - _keys[i]) * (t - i);
          return Transform.translate(offset: Offset(dx, 0), child: ch);
        },
      );
}

/// مروحة الأغلفة (.fan): ٣ صور متراصّة، وممكن تطفو
class Fan extends StatefulWidget {
  const Fan({super.key, required this.images, this.float = false, this.scale = 1});
  final List<String> images;
  final bool float;
  final double scale;
  @override
  State<Fan> createState() => _FanState();
}

class _FanState extends State<Fan> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(seconds: 7));
  bool _started = false;
  static const _right = [0.0, 55.0, 108.0], _top = [20.0, 0.0, 24.0], _rot = [-9.0, 2.0, 11.0];

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (widget.float && !_started && !context.reduceMotion) {
      _started = true;
      _c.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  Widget _img(int i) {
    final shot = Container(
      width: 150,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFF6EFE0), width: 3),
        boxShadow: const [BoxShadow(color: Color(0x40000000), offset: Offset(0, 8))],
      ),
      child: ClipRRect(borderRadius: BorderRadius.circular(9), child: Image.asset(widget.images[i], width: 150, fit: BoxFit.fitWidth)),
    );
    Widget w = Transform.rotate(angle: _rot[i] * pi / 180, child: shot);
    if (widget.float && !context.reduceMotion) {
      final phase = i * .28;
      w = AnimatedBuilder(
        animation: _c,
        child: w,
        builder: (c, ch) {
          final t = Curves.easeInOut.transform(((_c.value + phase) % 1.0));
          return Transform.translate(offset: Offset(18 * t, -26 * t), child: Transform.scale(scale: 1 + .06 * t, child: ch));
        },
      );
    }
    return Rise(index: 0, delayMs: i * 120, dy: 40, child: w);
  }

  @override
  Widget build(BuildContext context) {
    final stack = SizedBox(
      width: 260,
      height: 230,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          for (final i in const [0, 2, 1]) Positioned(right: _right[i], top: _top[i], child: _img(i)),
        ],
      ),
    );
    return widget.scale == 1 ? stack : Transform.scale(scale: widget.scale, child: stack);
  }
}

// ===== انتقال الدارك/لايت بدايرة بتتوسّع من الزرار =====

class _HoleClipper extends CustomClipper<Path> {
  _HoleClipper(this.c, this.r);
  final Offset c;
  final double r;
  @override
  Path getClip(Size s) => Path.combine(
        PathOperation.difference,
        Path()..addRect(Offset.zero & s),
        Path()..addOval(Rect.fromCircle(center: c, radius: r)),
      );
  @override
  bool shouldReclip(_HoleClipper o) => o.r != r || o.c != c;
}

class _ThemeReveal extends StatefulWidget {
  const _ThemeReveal({required this.image, required this.origin, required this.onDone});
  final ui.Image image;
  final Offset origin;
  final VoidCallback onDone;
  @override
  State<_ThemeReveal> createState() => _ThemeRevealState();
}

class _ThemeRevealState extends State<_ThemeReveal> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 650))
    ..forward().whenComplete(widget.onDone);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = MediaQuery.of(context).size;
    final o = widget.origin;
    final end = sqrt(pow(max(o.dx, s.width - o.dx), 2) + pow(max(o.dy, s.height - o.dy), 2));
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _c,
        builder: (c, _) => ClipPath(
          clipper: _HoleClipper(o, end * Curves.easeInOut.transform(_c.value)),
          child: RawImage(image: widget.image, width: s.width, height: s.height, fit: BoxFit.fill),
        ),
      ),
    );
  }
}

Future<void> switchThemeAnimated(BuildContext context, Offset origin) async {
  final app = AppScope.of(context);
  final next = !app.dark;
  if (context.reduceMotion) {
    app.setDark(next);
    return;
  }
  try {
    final boundary = app.rootKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
    if (boundary == null) {
      app.setDark(next);
      return;
    }
    final img = await boundary.toImage(pixelRatio: MediaQuery.of(context).devicePixelRatio);
    if (!context.mounted) {
      img.dispose();
      return;
    }
    final overlay = Overlay.of(context, rootOverlay: true);
    late OverlayEntry entry;
    entry = OverlayEntry(
      builder: (_) => _ThemeReveal(
        image: img,
        origin: origin,
        onDone: () {
          entry.remove();
          WidgetsBinding.instance.addPostFrameCallback((_) => img.dispose());
        },
      ),
    );
    overlay.insert(entry);
    app.setDark(next);
  } catch (_) {
    app.setDark(next);
  }
}
