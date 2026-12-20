import 'dart:math' as math;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';

// ─────────────────────────────────────────────────────────────
//  شاشة البداية المرحة لمنظور
//  دايرتين بتنطّ، الشرطة بتتمسح جواهم، وبعدين هوب هوب وتدخل التطبيق
// ─────────────────────────────────────────────────────────────

/// على الويب في شاشة تحميل HTML جوه index.html، فمش محتاجين دي هناك.
/// خلّيها true لو عايزها تظهر على الموقع كمان.
const bool kSplashOnWeb = false;

/// اسم المجلة تحت الدايرتين (منظور) والشعار الصغير. false = الدايرتين بس.
const bool kSplashShowText = true;

const Color _kOrange = Color(0xFFFF6B4B);
const Color _kCream = Color(0xFFF4F1E9);
const Color _kGreen = Color(0xFF0F382A);

/// مدة الشاشة كلها، وبعد النقطة دي بتبدأ مرحلة الخروج
const Duration _kDuration = Duration(milliseconds: 2700);
const double _kExitStart = 0.86;

/// بتلفّ التطبيق وتحط الشاشة المرحة فوقه أول ما يفتح
class SplashGate extends StatefulWidget {
  const SplashGate({super.key, required this.child});
  final Widget child;

  @override
  State<SplashGate> createState() => _SplashGateState();
}

class _SplashGateState extends State<SplashGate> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: _kDuration);
  bool _show = false;

  @override
  void initState() {
    super.initState();
    _show = !kIsWeb || kSplashOnWeb;
    if (_show) {
      // لما الحركة تخلص (أو تتقصّر باللمس) الشاشة تتشال من الشجرة خالص
      _c.addStatusListener((status) {
        if (status == AnimationStatus.completed && mounted) setState(() => _show = false);
      });
      // نبدأ بعد أول فريم، عشان تقل التقطيع لو التطبيق تحتها تقيل في أول بناء
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _c.forward();
      });
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  /// لمسة على الشاشة = اختصر على طول لمرحلة الخروج
  void _skip() {
    if (_c.value >= _kExitStart) return;
    _c.animateTo(_kExitStart, duration: const Duration(milliseconds: 120)).whenComplete(() {
      if (mounted) _c.forward();
    });
  }

  @override
  Widget build(BuildContext context) {
    // التطبيق دايمًا أول عنصر في الـStack، عشان حالته (الصفحات) ما تتعيدش لما الشاشة تختفي
    return Stack(
      fit: StackFit.expand,
      children: [
        widget.child,
        if (_show)
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: _skip,
              child: _SplashView(animation: _c),
            ),
          ),
      ],
    );
  }
}

/// جزء من الوقت (من a لـ b) بيتحوّل لقيمة من 0 لـ 1، ومعاه منحنى لو عايز
double _seg(double t, double a, double b, [Curve curve = Curves.linear]) {
  final u = ((t - a) / (b - a)).clamp(0.0, 1.0).toDouble();
  return curve.transform(u);
}

class _SplashView extends StatelessWidget {
  const _SplashView({required this.animation});
  final Animation<double> animation;

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final box = math.min(math.min(size.width, size.height) * 0.92, 520.0);
    return AnimatedBuilder(
      animation: animation,
      builder: (context, _) {
        final t = animation.value;
        final exit = _seg(t, _kExitStart, 1.0, Curves.easeInCubic);
        final nameU = _seg(t, 0.50, 0.72, Curves.easeOutBack);
        final tagU = _seg(t, 0.60, 0.82, Curves.easeOut);
        return Opacity(
          opacity: 1 - exit,
          child: ColoredBox(
            color: _kOrange,
            child: Center(
              child: Transform.scale(
                scale: 1 + 0.35 * exit,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      width: box,
                      height: box * 0.5,
                      child: CustomPaint(painter: _MarkPainter(t)),
                    ),
                    if (kSplashShowText) ...[
                      const SizedBox(height: 14),
                      Opacity(
                        opacity: nameU.clamp(0.0, 1.0).toDouble(),
                        child: Transform.translate(
                          offset: Offset(0, 26 * (1 - nameU)),
                          child: const Text(
                            'منظور',
                            textAlign: TextAlign.center,
                            textScaler: TextScaler.noScaling,
                            style: TextStyle(
                              fontFamily: 'Panorama',
                              fontWeight: FontWeight.w400,
                              fontSize: 52,
                              height: 1.25,
                              color: _kGreen,
                              decoration: TextDecoration.none,
                            ),
                          ),
                        ),
                      ),
                      Opacity(
                        opacity: tagU,
                        child: Transform.translate(
                          offset: Offset(0, 14 * (1 - tagU)),
                          child: const Text(
                            'الاختلاف لا يعني العجز',
                            textAlign: TextAlign.center,
                            textScaler: TextScaler.noScaling,
                            style: TextStyle(
                              fontFamily: 'Panorama',
                              fontWeight: FontWeight.w400,
                              fontSize: 20,
                              height: 1.4,
                              color: _kGreen,
                              decoration: TextDecoration.none,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

// ───────────── الرسم: الدايرتين + الشرطة (إحداثيات علبة 500×500، المركز 250,250) ─────────────

const double _kSplitX = 250.25; // الخط اللي بيفصل الدايرة الشمال عن اليمين
const Offset _kLeftCenter = Offset(162.76, 250);
const Offset _kRightCenter = Offset(337.5, 250);
const Offset _kLeftSlashCenter = Offset(167.14, 248.65);
const Offset _kRightSlashCenter = Offset(336.75, 248.31);
const double _kSlashAngle = -0.875; // اتجاه الشرطة (من تحت شمال لفوق يمين)
const double _kSlashHalf = 62.0; // نص طول الشرطة

final Path _outline = _buildOutline();
final Path _slashLeft = _buildSlashLeft();
final Path _slashRight = _buildSlashRight();
final Paint _creamPaint = Paint()..color = _kCream;
final Paint _greenPaint = Paint()..color = _kGreen;
final Paint _orangePaint = Paint()..color = _kOrange;

class _MarkPainter extends CustomPainter {
  _MarkPainter(this.t);
  final double t;

  @override
  bool shouldRepaint(_MarkPainter old) => old.t != t;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.translate(size.width / 2, size.height / 2);
    canvas.scale(size.width / 500);
    canvas.translate(-250, -250);

    _paintDots(canvas);
    _paintCircle(canvas, left: true);
    _paintCircle(canvas, left: false);
  }

  /// نقط صغيرة بتطلع من ورا الدايرتين لما ينطّوا
  void _paintDots(Canvas canvas) {
    final u = _seg(t, 0.05, 0.50, Curves.easeOutCubic);
    if (u <= 0 || u >= 1) return;
    const n = 10;
    for (var k = 0; k < n; k++) {
      final a = (k / n) * 2 * math.pi + 0.3;
      final reach = k.isEven ? 190.0 : 160.0;
      final dist = 70 + (reach - 70) * u;
      final r = (k.isEven ? 14.0 : 9.0) * (1 - u);
      final p = Offset(250 + math.cos(a) * dist * 1.25, 250 + math.sin(a) * dist * 0.8);
      canvas.drawCircle(p, r, k % 3 == 0 ? _greenPaint : _creamPaint);
    }
  }

  void _paintCircle(Canvas canvas, {required bool left}) {
    final center = left ? _kLeftCenter : _kRightCenter;
    final lag = left ? 0.0 : 0.07; // الدايرة اليمين بتتأخر شوية

    // نطّة الدخول (بتكبر وتتهز زي الجيلي)
    final pop = Curves.elasticOut.transform(_seg(t, 0.02 + lag, 0.34 + lag));
    if (pop <= 0.001) return;

    // هوب هوب بعد ما الشرطة تخلص
    final hop = math.sin(math.pi * _seg(t, 0.58 + lag, 0.78 + lag));
    final dy = -26.0 * hop;
    final tilt = (left ? -1.0 : 1.0) * 0.10 * hop;
    final sx = pop * (1 - 0.05 * hop);
    final sy = pop * (1 + 0.10 * hop);

    canvas.save();
    canvas.translate(center.dx, center.dy + dy);
    canvas.rotate(tilt);
    canvas.scale(sx, sy);
    canvas.translate(-center.dx, -center.dy);

    // نص الشكل بتاع الدايرة دي بس (القصّتين بيتداخلوا شوية عشان ما يبانش خط بينهم)
    canvas.save();
    canvas.clipRect(left ? const Rect.fromLTRB(0, 0, _kSplitX + 0.8, 500) : const Rect.fromLTRB(_kSplitX - 0.8, 0, 500, 500));
    canvas.drawPath(_outline, _creamPaint);
    canvas.restore();

    // الشرطة بتتمسح من تحت لفوق
    final u = _seg(t, 0.30 + lag, 0.48 + lag, Curves.easeOutCubic);
    if (u > 0) {
      final c = left ? _kLeftSlashCenter : _kRightSlashCenter;
      canvas.save();
      canvas.translate(c.dx, c.dy);
      canvas.rotate(_kSlashAngle);
      canvas.clipRect(Rect.fromLTRB(-_kSlashHalf - 4, -40, -_kSlashHalf - 4 + (2 * _kSlashHalf + 8) * u, 40));
      canvas.rotate(-_kSlashAngle);
      canvas.translate(-c.dx, -c.dy);
      canvas.drawPath(left ? _slashLeft : _slashRight, _orangePaint);
      canvas.restore();
    }

    canvas.restore();
  }
}

Path _buildOutline() {
  final p = Path();
  p.moveTo(306.74, 326.37);
  p.cubicTo(274.53, 316.17, 257.50, 292.61, 250.26, 261.01);
  p.cubicTo(237.63, 335.15, 134.90, 355.08, 90.71, 297.06);
  p.cubicTo(19.67, 176.05, 214.62, 109.83, 251.24, 236.79);
  p.cubicTo(260.80, 157.75, 381.82, 144.13, 415.49, 212.44);
  p.cubicTo(451.47, 281.79, 375.77, 352.24, 306.74, 326.36);
  p.lineTo(306.74, 326.37);
  p.close();
  return p;
}

Path _buildSlashRight() {
  final p = Path();
  p.moveTo(303.95, 293.06);
  p.cubicTo(303.78, 290.41, 384.76, 202.85, 375.77, 201.09);
  p.cubicTo(373.33, 199.80, 371.83, 202.53, 370.48, 204.15);
  p.lineTo(299.94, 288.80);
  p.cubicTo(293.52, 293.30, 299.05, 299.56, 303.95, 293.06);
  p.close();
  return p;
}

Path _buildSlashLeft() {
  final p = Path();
  p.moveTo(132.72, 294.48);
  p.cubicTo(145.12, 279.50, 173.58, 245.21, 185.77, 230.72);
  p.cubicTo(186.92, 226.36, 217.34, 200.60, 202.45, 201.33);
  p.cubicTo(200.91, 206.84, 105.13, 309.48, 132.72, 294.48);
  p.close();
  return p;
}
