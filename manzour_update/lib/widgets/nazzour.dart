// نظّور: شخصية شات منظور (عين بتبص وبترمش)، مرسومة بالكود بس: من غير ملفات تصميم ولا حزم زيادة.
//  • المزاج بيتغيّر بنعومة: هادي / بيرحّب / مبسوط / بيفكّر / بيشرح / مستغرب / مش فاهم
//  • العين بترمش وبتبص حواليها (أو ناحية `look` لو اتحدد)، والجسم بيطفو، والبوكمارك فوق راسه بيتهز
//  • «تقليل الحركة» من الإعدادات بيوقّف الحركة الدايمة، والشخصية بتفضل ثابتة بالتعبير المطلوب
import 'dart:math';

import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../theme.dart';

enum NazzourMood { idle, greeting, happy, thinking, explaining, surprised, confused }

double _cl(double v, [double lo = 0, double hi = 1]) => v < lo ? lo : (v > hi ? hi : v);

/// وضعية واحدة (كل الأرقام بتتدرّج بينها لما المزاج يتغيّر)
class _Pose {
  const _Pose({
    this.smile = .55, // -١ مكشّر .. ١ ضحكة كبيرة
    this.open = 0, // فتحة الفم
    this.lowLid = 0, // الجفن التحتاني بيطلع (ضحكة العين)
    this.upLid = 0, // الجفن الفوقاني بينزل (تفكير)
    this.browL = 0, // -١ لفوق .. ١ لتحت
    this.browR = 0,
    this.tiltL = 0, // ميل الحاجب (موجب = الطرف الداخلي لتحت)
    this.tiltR = 0,
    this.iris = 1, // حجم القزحية
    this.cheek = .5,
    this.armL = 62, // زاوية الدراع: ٠ أفقي، موجب لتحت، سالب لفوق
    this.armR = 62,
    this.wave = 0, // مدى التلويح بالدراع اليمين
    this.lookX = 0,
    this.lookY = 0,
    this.dots = 0, // نقط التفكير
    this.ques = 0, // علامة الاستفهام
  });

  final double smile, open, lowLid, upLid, browL, browR, tiltL, tiltR, iris, cheek, armL, armR, wave, lookX, lookY, dots, ques;

  static _Pose lerp(_Pose a, _Pose b, double t) {
    double l(double x, double y) => x + (y - x) * t;
    return _Pose(
      smile: l(a.smile, b.smile),
      open: l(a.open, b.open),
      lowLid: l(a.lowLid, b.lowLid),
      upLid: l(a.upLid, b.upLid),
      browL: l(a.browL, b.browL),
      browR: l(a.browR, b.browR),
      tiltL: l(a.tiltL, b.tiltL),
      tiltR: l(a.tiltR, b.tiltR),
      iris: l(a.iris, b.iris),
      cheek: l(a.cheek, b.cheek),
      armL: l(a.armL, b.armL),
      armR: l(a.armR, b.armR),
      wave: l(a.wave, b.wave),
      lookX: l(a.lookX, b.lookX),
      lookY: l(a.lookY, b.lookY),
      dots: l(a.dots, b.dots),
      ques: l(a.ques, b.ques),
    );
  }
}

const _poses = <NazzourMood, _Pose>{
  NazzourMood.idle: _Pose(),
  NazzourMood.greeting: _Pose(smile: 1, open: .3, lowLid: .3, browL: -.4, browR: -.4, cheek: .9, armR: -68, wave: 24, armL: 66),
  NazzourMood.happy: _Pose(smile: 1, open: .2, lowLid: .6, browL: -.3, browR: -.3, cheek: 1, armL: -50, armR: -50, wave: 8),
  NazzourMood.thinking: _Pose(smile: .05, upLid: .22, browL: -.8, tiltL: -.3, browR: .35, tiltR: .35, lookX: .7, lookY: -.7, armR: -100, armL: 66, cheek: .2, dots: 1),
  NazzourMood.explaining: _Pose(smile: .85, open: .35, browL: -.3, browR: -.3, cheek: .6, armL: -22, armR: -22, wave: 6),
  NazzourMood.surprised: _Pose(smile: 0, open: .95, browL: -1, browR: -1, iris: .72, cheek: .3, armL: -75, armR: -75),
  NazzourMood.confused: _Pose(smile: -.5, browL: -.6, tiltL: -.5, browR: -.1, tiltR: -.5, lookX: -.6, lookY: -.2, cheek: .1, armL: -35, armR: -35, ques: 1),
};

/// اللقطة الحالية اللي الرسّام بيقرا منها (بتتحدّث كل فريم من غير setState)
class _Frame {
  _Pose pose = const _Pose();
  double t = 0, blink = 0, lookX = 0, lookY = 0, hop = 0, squash = 0, talk = 0;
}

class Nazzour extends StatefulWidget {
  const Nazzour({
    super.key,
    this.size = 120,
    this.mood = NazzourMood.idle,
    this.talking = false,
    this.look,
    this.maxFps = 60,
  });

  final double size;
  final NazzourMood mood;

  /// بيحرّك الفم كأنه بيتكلم
  final bool talking;

  /// اتجاه النظر من -١ لـ ١ (null = بيبص حواليه لوحده)
  final Offset? look;

  /// حدّ أقصى للفريمات في الثانية (قلّلها لو نظّور ظاهر طول الوقت وعايز توفّر البطارية)
  final int maxFps;

  @override
  State<Nazzour> createState() => _NazzourState();
}

class _NazzourState extends State<Nazzour> with TickerProviderStateMixin {
  final _rnd = Random();
  final _f = _Frame();
  final _tick = ValueNotifier<int>(0);
  Ticker? _ticker;
  late Pal _pal;
  bool _reduce = false;
  double _base = 0, _now = 0, _lastPaint = -1;
  double _nextBlink = 1.1, _blinkT0 = -9, _nextGlance = 1.8, _moodT0 = -9;
  double _lx = 0, _ly = 0, _talk = 0;
  Offset _glance = Offset.zero;
  bool _hopOn = false;
  late _Pose _from, _to;

  @override
  void initState() {
    super.initState();
    _from = _poses[widget.mood]!;
    _to = _from;
    _f.pose = _to;
    _lx = _f.lookX = widget.look?.dx ?? _to.lookX;
    _ly = _f.lookY = widget.look?.dy ?? _to.lookY;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final app = AppScope.of(context);
    _pal = app.pal;
    final reduce = app.reduceMotion;
    if (_ticker == null || reduce != _reduce) {
      _reduce = reduce;
      _ticker?.dispose();
      _ticker = null;
      if (reduce) {
        _snap();
      } else {
        _base = _now;
        _lastPaint = -1;
        _ticker = createTicker(_onTick)..start();
      }
    }
  }

  @override
  void didUpdateWidget(Nazzour old) {
    super.didUpdateWidget(old);
    if (old.mood != widget.mood) {
      _from = _f.pose;
      _to = _poses[widget.mood]!;
      _moodT0 = _now;
      _hopOn = !_reduce;
    }
    if (_reduce) _snap();
  }

  @override
  void dispose() {
    _ticker?.dispose();
    _tick.dispose();
    super.dispose();
  }

  /// من غير حركة: الوضعية المطلوبة على طول
  void _snap() {
    _f.pose = _to;
    _f.t = 0;
    _f.blink = _f.hop = _f.squash = _f.talk = 0;
    _lx = _f.lookX = widget.look?.dx ?? _to.lookX;
    _ly = _f.lookY = widget.look?.dy ?? _to.lookY;
    _tick.value++;
  }

  void _onTick(Duration elapsed) {
    final t = _base + elapsed.inMicroseconds / 1e6;
    if (t - _lastPaint < 1 / widget.maxFps - .002) return;
    final dt = _cl(t - _now, 0, .06);
    _now = t;
    _lastPaint = t;

    // رمش (وأحيانًا رمشتين ورا بعض)
    if (t >= _nextBlink) {
      _blinkT0 = t;
      _nextBlink = t + (_rnd.nextDouble() < .2 ? .35 : 2.4 + _rnd.nextDouble() * 3);
    }
    final bp = (t - _blinkT0) / .17;
    _f.blink = (bp >= 0 && bp <= 1) ? sin(pi * bp) : 0;

    // انتقال المزاج (بنطّة صغيرة عند التغيير)
    final b = _cl((t - _moodT0) / .45);
    _f.pose = _Pose.lerp(_from, _to, Curves.easeOutBack.transform(b));
    final h = _cl((t - _moodT0) / .55);
    if (_hopOn && h < 1) {
      _f.hop = -sin(h * pi) * 13;
      _f.squash = .55 * sin(h * pi * 3) * (1 - h);
    } else {
      _hopOn = false;
      _f.hop = 0;
      _f.squash = 0;
    }

    // النظر: ناحية look لو اتحدد، غير كده بيبص حواليه
    if (t >= _nextGlance) {
      _glance = Offset((_rnd.nextDouble() * 2 - 1) * .8, (_rnd.nextDouble() * 2 - 1) * .5);
      _nextGlance = t + 1.3 + _rnd.nextDouble() * 2.6;
    }
    final w = widget.look;
    final calm = _f.pose.lookX.abs() + _f.pose.lookY.abs() < .1;
    final g = calm ? 1.0 : .25;
    final tx = _cl(w?.dx ?? (_f.pose.lookX + _glance.dx * g), -1, 1);
    final ty = _cl(w?.dy ?? (_f.pose.lookY + _glance.dy * g), -1, 1);
    final k = 1 - exp(-dt * 10);
    _lx += (tx - _lx) * k;
    _ly += (ty - _ly) * k;
    _f.lookX = _lx;
    _f.lookY = _ly;

    // الكلام
    _talk += ((widget.talking ? 1.0 : 0.0) - _talk) * (1 - exp(-dt * 12));
    _f.talk = _talk;

    _f.t = t;
    _tick.value++;
  }

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: SizedBox(
        width: widget.size,
        height: widget.size,
        child: RepaintBoundary(child: CustomPaint(painter: _Painter(_f, _pal, _tick))),
      ),
    );
  }
}

class _Painter extends CustomPainter {
  _Painter(this.f, this.pal, Listenable repaint) : super(repaint: repaint);
  final _Frame f;
  final Pal pal;

  static const _ink = Color(0xFF0E3B2C);
  static const _cream = Color(0xFFFFFAF0);
  static final TextPainter _q = TextPainter(
    text: const TextSpan(text: '؟', style: TextStyle(fontFamily: 'Thmanyah', fontSize: 26, fontWeight: FontWeight.w900, color: _ink, height: 1)),
    textDirection: TextDirection.rtl,
  )..layout();

  @override
  bool shouldRepaint(_Painter old) => old.pal != pal;

  Paint _stroke(Color c, double w) => Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = w
    ..color = c
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;

  @override
  void paint(Canvas canvas, Size size) {
    final k = min(size.width, size.height) / 200;
    canvas.save();
    canvas.translate((size.width - 200 * k) / 2, (size.height - 200 * k) / 2);
    canvas.scale(k);

    final p = f.pose;
    final t = f.t;
    final ink = pal.hc ? const Color(0xFF000000) : _ink; // خطوط الملامح (على الأصفر والكريمي دايمًا)
    final edge = pal.dark ? pal.cr : ink; // إطار الجسم من بره
    final floatY = sin(t * 1.9) * 5 + f.hop;

    // ظل الأرض (بيصغر لما يطلع)
    final gs = _cl(1 + floatY / 45, .6, 1.15);
    canvas.drawOval(Rect.fromCenter(center: const Offset(100, 192), width: 118 * gs, height: 10 * gs), Paint()..color = const Color(0x33000000));

    canvas.save();
    canvas.translate(100, 180);
    canvas.translate(0, floatY);
    canvas.rotate(sin(t * 1.1) * .025);
    canvas.scale(1 + .06 * f.squash, 1 - .07 * f.squash);
    canvas.translate(-100, -180);

    final bodyRect = const Rect.fromLTRB(28, 40, 172, 180);

    // ظل صلب بلون الكورال (زي كروت الموقع)
    canvas.drawOval(bodyRect.shift(const Offset(6, 8)), Paint()..color = pal.shadow);

    // البوكمارك فوق راسه (ورا الجسم)
    canvas.save();
    canvas.translate(100, 46);
    canvas.rotate((sin(t * 1.7 + .6) * 7 - f.hop * .4) * pi / 180);
    final rib = Path()
      ..moveTo(-10, 4)
      ..lineTo(10, 4)
      ..lineTo(10, -36)
      ..lineTo(0, -27)
      ..lineTo(-10, -36)
      ..close();
    canvas.drawPath(rib, Paint()..color = pal.coral);
    canvas.drawPath(rib, _stroke(edge, 4.5));
    canvas.restore();

    // الجسم
    canvas.drawOval(bodyRect, Paint()..color = pal.y);
    canvas.drawOval(bodyRect, _stroke(edge, 5));
    canvas.drawArc(bodyRect.deflate(13), pi * 1.08, pi * .3, false, _stroke(const Color(0x66FFFFFF), 5));

    // الدراعين
    final wave = sin(t * 9) * p.wave;
    _arm(canvas, const Offset(166, 128), p.armR + wave + sin(t * 1.9) * 2.5, 1, edge, pal.coral);
    _arm(canvas, const Offset(34, 128), p.armL + sin(t * 7 + 1) * p.wave * .5 + sin(t * 1.9 + 1) * 2.5, -1, edge, pal.coral);

    _eye(canvas, p, ink);

    // الحواجب
    _brow(canvas, 70, p.browL, p.tiltL, false, ink);
    _brow(canvas, 130, p.browR, p.tiltR, true, ink);

    // الخدود
    final ch = Paint()..color = alpha(pal.coral, .5 * _cl(p.cheek));
    canvas.drawCircle(const Offset(52, 140), 9, ch);
    canvas.drawCircle(const Offset(148, 140), 9, ch);

    _mouth(canvas, p, ink);
    _bubble(canvas, p, ink, edge);

    canvas.restore();
    canvas.restore();
  }

  void _arm(Canvas c, Offset shoulder, double deg, double dir, Color edge, Color fill) {
    final a = deg * pi / 180;
    final end = shoulder + Offset(dir * cos(a) * 34, sin(a) * 34);
    c.drawLine(shoulder, end, _stroke(edge, 16));
    c.drawLine(shoulder, end, _stroke(fill, 9));
    c.drawCircle(end, 9.5, Paint()..color = fill);
    c.drawCircle(end, 9.5, _stroke(edge, 3.5));
  }

  void _brow(Canvas c, double cx, double lift, double tilt, bool right, Color ink) {
    c.save();
    c.translate(cx, 66 + lift * 9);
    c.rotate((right ? -tilt : tilt) * .5);
    c.drawLine(const Offset(-12, 0), const Offset(12, 0), _stroke(ink, 5));
    c.restore();
  }

  void _eye(Canvas c, _Pose p, Color ink) {
    final open = 1 - f.blink * .94;
    final wide = _cl(1 - p.iris, 0, .5);
    final eye = Rect.fromCenter(center: const Offset(100, 102), width: 76 * (1 + wide * .5), height: 64 * open * (1 + wide));
    final path = Path()..addOval(eye);
    c.drawPath(path, Paint()..color = _cream);

    c.save();
    c.clipPath(path);
    final r = 19.0 * _cl(p.iris, .6, 1.1);
    final ic = Offset(100 + f.lookX * 15, 102 + f.lookY * 9);
    c.drawCircle(ic, r, Paint()..color = pal.g2);
    c.drawCircle(ic, r, _stroke(const Color(0xFF06150F), 2.5));
    c.drawCircle(ic, r * .5, Paint()..color = const Color(0xFF06150F));
    c.drawCircle(ic + Offset(-r * .32, -r * .34), r * .24, Paint()..color = const Color(0xFFFFFFFF));
    c.drawCircle(ic + Offset(r * .3, r * .3), r * .11, Paint()..color = const Color(0xCCFFFFFF));

    final up = _cl(p.upLid);
    if (up > .01) {
      final y = eye.top + eye.height * up * .55;
      c.drawRect(Rect.fromLTRB(eye.left - 4, eye.top - 4, eye.right + 4, y), Paint()..color = pal.y);
      c.drawLine(Offset(eye.left, y), Offset(eye.right, y), _stroke(ink, 3.5));
    }
    final low = _cl(p.lowLid);
    if (low > .01) {
      final top = eye.bottom - eye.height * low * .62;
      final lid = Rect.fromCenter(center: Offset(100, top + 34), width: 100, height: 68);
      c.drawOval(lid, Paint()..color = pal.y);
      c.drawOval(lid, _stroke(ink, 3.5));
    }
    c.restore();
    c.drawPath(path, _stroke(ink, 4.5));
  }

  void _mouth(Canvas c, _Pose p, Color ink) {
    final t = f.t;
    final open = _cl(p.open + f.talk * (.15 + .6 * sin(t * 13).abs() * (.7 + .3 * sin(t * 4.7))));
    final smile = p.smile + (max(p.smile, .5) - p.smile) * f.talk;
    const y = 150.0;
    if (open > .06) {
      final w = 28 + 8 * open, h = 5 + 20 * open;
      final m = Path()
        ..moveTo(100 - w / 2, y)
        ..quadraticBezierTo(100, y + smile * 10, 100 + w / 2, y)
        ..cubicTo(100 + w / 2 - 1, y + h, 100 - w / 2 + 1, y + h, 100 - w / 2, y)
        ..close();
      c.drawPath(m, Paint()..color = ink);
      c.save();
      c.clipPath(m);
      c.drawOval(Rect.fromCenter(center: Offset(100, y + h * .95), width: w * .62, height: h * .7), Paint()..color = pal.coral);
      c.restore();
      c.drawPath(m, _stroke(ink, 3.5));
    } else {
      final hw = 14 + 3 * _cl(smile);
      final m = Path()
        ..moveTo(100 - hw, y)
        ..quadraticBezierTo(100, y + smile * 16, 100 + hw, y);
      c.drawPath(m, _stroke(ink, 4.5));
    }
  }

  void _bubble(Canvas c, _Pose p, Color ink, Color edge) {
    final t = f.t;
    final d = _cl(p.dots);
    if (d > .02) {
      for (var i = 0; i < 3; i++) {
        final a = (.35 + .65 * max(0.0, sin(t * 5 - i * .9))) * d;
        c.drawCircle(Offset(142 + i * 13.0, 36 - i * 5.0), 4.5 + i * 1.5, Paint()..color = edge.withAlpha((a * 255).round()));
      }
    }
    final q = _cl(p.ques);
    if (q > .02) {
      c.save();
      c.translate(152, 34);
      c.rotate(sin(t * 3) * .12);
      c.scale(.6 + .4 * q);
      c.drawCircle(Offset.zero, 17, Paint()..color = _cream);
      c.drawCircle(Offset.zero, 17, _stroke(ink, 3.5));
      _q.paint(c, Offset(-_q.width / 2, -_q.height / 2));
      c.restore();
    }
  }
}
