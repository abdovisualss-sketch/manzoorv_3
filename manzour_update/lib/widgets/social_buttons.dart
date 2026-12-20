// أزرار «المتابعة بحساب جوجل / فيسبوك»: نفس فكرة شريط منصة النقيب
// (لوجو حقيقي، فاصل رفيع، سهم بيتحرك، وشريط بألوان المزوّد في الحرف السفلي، ودخول بالتدريج)
// بس بلغة منظور: حدود ٣px وظل مصمت وحركة الـspring بتاعة الأزرار.
import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../theme.dart';
import 'common.dart';

const _googleColors = [Color(0xFF4285F4), Color(0xFFEA4335), Color(0xFFFBBC05), Color(0xFF34A853)];
const _facebookBlue = Color(0xFF1877F2);
const _barInk = Color(0xFF12281F); // نص الزرار (الزرار أبيض في كل الأوضاع)
const _arrowColor = Color(0xFFB93A1A);

/// الفاصل «أو» + شريط جوجل + شريط فيسبوك، بيدخلوا بحركة ناعمة أول ما يظهروا.
class SocialSection extends StatelessWidget {
  const SocialSection({super.key, required this.onTap, this.busy});

  final void Function(SocialProvider provider) onTap;

  /// المزوّد اللي بيتفتح دلوقتي (الباقي بيتقفل لحد ما يخلص)
  final SocialProvider? busy;

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    final column = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        Expanded(child: Container(height: 2, color: alpha(pal.line, .22))),
        Padding(padding: const EdgeInsets.symmetric(horizontal: 14), child: Text('أو', style: bodyStyle(pal.muted, 15.5, w: FontWeight.w700, height: 1.4))),
        Expanded(child: Container(height: 2, color: alpha(pal.line, .22))),
      ]),
      const SizedBox(height: 18),
      SocialBar(provider: SocialProvider.google, loading: busy == SocialProvider.google, locked: busy != null, onTap: () => onTap(SocialProvider.google)),
      const SizedBox(height: 14),
      SocialBar(provider: SocialProvider.facebook, loading: busy == SocialProvider.facebook, locked: busy != null, onTap: () => onTap(SocialProvider.facebook)),
    ]);
    if (context.reduceMotion) return column;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 1000),
      curve: const Interval(.25, 1, curve: Curves.easeOutCubic),
      builder: (_, v, child) => Opacity(opacity: v.clamp(0.0, 1.0), child: Transform.translate(offset: Offset(0, (1 - v) * 18), child: child)),
      child: column,
    );
  }
}

class SocialBar extends StatelessWidget {
  const SocialBar({super.key, required this.provider, required this.onTap, this.loading = false, this.locked = false});

  final SocialProvider provider;
  final VoidCallback onTap;
  final bool loading;

  /// فيه عملية دخول شغّالة (على الشريط ده أو التاني): مفيش ضغط
  final bool locked;

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final google = provider == SocialProvider.google;
    final label = loading ? (google ? 'جاري فتح جوجل…' : 'جاري فتح فيسبوك…') : (google ? 'المتابعة بحساب جوجل' : 'المتابعة بحساب فيسبوك');
    final stripe = google ? _googleColors : const [_facebookBlue];
    return Tap(
      onTap: locked ? null : onTap,
      label: label,
      radius: 16,
      builder: (c, s) {
        final off = s.down ? const Offset(3, 3) : (s.hover ? const Offset(-2, -3) : Offset.zero);
        return AnimatedOpacity(
          duration: const Duration(milliseconds: 200),
          opacity: locked && !loading ? .55 : 1,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 250),
            curve: kSpring,
            transform: Matrix4.translationValues(off.dx, off.dy, 0),
            height: 58,
            decoration: BoxDecoration(
              color: const Color(0xFFFFFFFF),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: pal.line, width: 3),
              boxShadow: [BoxShadow(color: pal.shadow, offset: s.down ? const Offset(1, 1) : const Offset(4, 4))],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(13),
              child: Stack(children: [
                Center(
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    SizedBox(
                      width: 26,
                      height: 26,
                      child: loading
                          ? Padding(padding: const EdgeInsets.all(3), child: CircularProgressIndicator(strokeWidth: 2.6, color: google ? _googleColors[0] : _facebookBlue))
                          : (google ? const GoogleG(size: 26) : const FacebookF(size: 26)),
                    ),
                    const SizedBox(width: 12),
                    Container(width: 1.5, height: 24, color: const Color(0x2612281F)),
                    const SizedBox(width: 12),
                    Text(label, style: bodyStyle(_barInk, 16.5, w: FontWeight.w700, height: 1.5)),
                  ]),
                ),
                PositionedDirectional(
                  end: 18,
                  top: 0,
                  bottom: 0,
                  child: Center(
                    child: AnimatedSlide(
                      offset: Offset((s.hover ? .3 : 0) * (rtl ? -1 : 1), 0),
                      duration: const Duration(milliseconds: 250),
                      curve: Curves.easeOutCubic,
                      child: AnimatedOpacity(
                        opacity: s.hover ? 1 : .4,
                        duration: const Duration(milliseconds: 250),
                        child: const Icon(Icons.arrow_forward_rounded, size: 20, color: _arrowColor), // بتتعكس لوحدها في العربي
                      ),
                    ),
                  ),
                ),
                // شريط بألوان المزوّد في الحرف السفلي
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  height: 4,
                  child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [for (final col in stripe) Expanded(child: ColoredBox(color: col))]),
                ),
              ]),
            ),
          ),
        );
      },
    );
  }
}

/// لوجو جوجل الرسمي (حرف G بأربع ألوان) مرسوم بالكود، من غير صور ولا مكتبات.
class GoogleG extends StatelessWidget {
  const GoogleG({super.key, this.size = 24});
  final double size;

  @override
  Widget build(BuildContext context) => SizedBox(width: size, height: size, child: const CustomPaint(painter: _GPainter()));
}

class _GPainter extends CustomPainter {
  const _GPainter();

  static final _parts = <(Color, Path)>[
    (
      const Color(0xFFEA4335),
      Path()
        ..moveTo(24, 9.5)
        ..cubicTo(27.54, 9.5, 30.71, 10.72, 33.21, 13.1)
        ..lineTo(40.06, 6.25)
        ..cubicTo(35.9, 2.38, 30.47, 0, 24, 0)
        ..cubicTo(14.62, 0, 6.51, 5.38, 2.56, 13.22)
        ..lineTo(10.54, 19.41)
        ..cubicTo(12.43, 13.72, 17.74, 9.5, 24, 9.5)
        ..close(),
    ),
    (
      const Color(0xFF4285F4),
      Path()
        ..moveTo(46.98, 24.55)
        ..cubicTo(46.98, 22.98, 46.83, 21.46, 46.6, 20)
        ..lineTo(24, 20)
        ..lineTo(24, 29.02)
        ..lineTo(36.94, 29.02)
        ..cubicTo(36.36, 31.98, 34.68, 34.5, 32.16, 36.2)
        ..lineTo(39.89, 42.2)
        ..cubicTo(44.4, 38.02, 46.98, 31.84, 46.98, 24.55)
        ..close(),
    ),
    (
      const Color(0xFFFBBC05),
      Path()
        ..moveTo(10.53, 28.59)
        ..cubicTo(10.05, 27.14, 9.77, 25.6, 9.77, 24)
        ..cubicTo(9.77, 22.4, 10.04, 20.86, 10.53, 19.41)
        ..lineTo(2.55, 13.22)
        ..cubicTo(0.92, 16.46, 0, 20.12, 0, 24)
        ..cubicTo(0, 27.88, 0.92, 31.54, 2.56, 34.78)
        ..lineTo(10.53, 28.59)
        ..close(),
    ),
    (
      const Color(0xFF34A853),
      Path()
        ..moveTo(24, 48)
        ..cubicTo(30.48, 48, 35.93, 45.87, 39.89, 42.19)
        ..lineTo(32.16, 36.19)
        ..cubicTo(30.01, 37.64, 27.24, 38.49, 24, 38.49)
        ..cubicTo(17.74, 38.49, 12.43, 34.27, 10.53, 28.58)
        ..lineTo(2.55, 34.77)
        ..cubicTo(6.51, 42.62, 14.62, 48, 24, 48)
        ..close(),
    ),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 48, size.height / 48);
    for (final (c, p) in _parts) {
      canvas.drawPath(p, Paint()
        ..color = c
        ..isAntiAlias = true);
    }
  }

  @override
  bool shouldRepaint(_GPainter old) => false;
}

/// لوجو فيسبوك (دايرة زرقا وحرف f أبيض) مرسوم بالكود برضه.
class FacebookF extends StatelessWidget {
  const FacebookF({super.key, this.size = 24});
  final double size;

  @override
  Widget build(BuildContext context) => SizedBox(width: size, height: size, child: const CustomPaint(painter: _FPainter()));
}

class _FPainter extends CustomPainter {
  const _FPainter();

  static final _circle = Path()..addOval(Rect.fromCircle(center: const Offset(24, 24), radius: 24));
  // الحرف f بيكمّل لتحت الدايرة، والـclip بيقصّه على حافتها
  static final _f = Path()
    ..moveTo(26.4, 48)
    ..lineTo(26.4, 26)
    ..lineTo(31.2, 26)
    ..lineTo(32.0, 20.8)
    ..lineTo(26.4, 20.8)
    ..lineTo(26.4, 17.6)
    ..cubicTo(26.4, 15.4, 27.5, 14.4, 29.6, 14.4)
    ..lineTo(32.2, 14.4)
    ..lineTo(32.2, 9.8)
    ..cubicTo(31.3, 9.65, 30.0, 9.5, 28.8, 9.5)
    ..cubicTo(24.0, 9.5, 20.4, 12.4, 20.4, 17.4)
    ..lineTo(20.4, 20.8)
    ..lineTo(15.8, 20.8)
    ..lineTo(15.8, 26)
    ..lineTo(20.4, 26)
    ..lineTo(20.4, 48)
    ..close();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 48, size.height / 48);
    canvas.drawPath(_circle, Paint()
      ..color = _facebookBlue
      ..isAntiAlias = true);
    canvas.save();
    canvas.clipPath(_circle);
    canvas.drawPath(_f, Paint()
      ..color = const Color(0xFFFFFFFF)
      ..isAntiAlias = true);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_FPainter old) => false;
}
