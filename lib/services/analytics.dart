import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../config.dart';
import '../data/content.dart';
import '../theme.dart';
import '../widgets/common.dart';

/// تسجيل مؤشرات بدون أسماء: كل جهاز بيتعدّ مرة واحدة لكل حدث
class Analytics {
  static Future<String>? _device;

  static Future<String> _load() async {
    final p = await SharedPreferences.getInstance();
    var id = p.getString('mz_device');
    if (id == null) {
      final r = Random.secure();
      id = List.generate(24, (_) => r.nextInt(16).toRadixString(16)).join();
      await p.setString('mz_device', id);
    }
    return id;
  }

  static Future<void> track(String kind, {int issue = 0, String ref = '', String? platform}) async {
    if (!kBackendOn) return;
    try {
      await Supabase.instance.client.from('app_events').insert({
        'kind': kind,
        'issue': issue,
        'ref': ref,
        'platform': platform ?? (kIsWeb ? 'web' : defaultTargetPlatform.name),
        'device': await (_device ??= _load()),
      });
    } catch (_) {} // متسجّل قبل كده أو مفيش نت
  }
}

class LikeButton extends StatefulWidget {
  const LikeButton({super.key, required this.issue});
  final int issue;
  @override
  State<LikeButton> createState() => _LikeButtonState();
}

class _LikeButtonState extends State<LikeButton> with SingleTickerProviderStateMixin {
  bool _liked = false;
  String get _key => 'mz_like_${widget.issue}';

  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 900));

  // الزرار: بينضغط، ينط، ويرجع مكانه
  late final Animation<double> _press = _seq([(1, .92, 12), (.92, 1.07, 23), (1.07, 1, 25), (1, 1, 40)]);
  // القلب: يصغر، يكبر بقوة، ويستقر
  late final Animation<double> _heart = _seq([(1, .5, 12), (.5, 1.5, 22), (1.5, .9, 18), (.9, 1, 18), (1, 1, 30)]);

  Animation<double> _seq(List<(double, double, double)> steps) => TweenSequence<double>([
        for (final (a, b, w) in steps) TweenSequenceItem(tween: Tween(begin: a, end: b).chain(CurveTween(curve: Curves.easeInOut)), weight: w),
      ]).animate(_c);

  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance().then((p) {
      if (mounted) setState(() => _liked = _liked || (p.getBool(_key) ?? false));
    });
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  Future<void> _like() async {
    // الاحتفال بيتعاد مع كل ضغطة، لكن الإعجاب بيتسجّل مرة واحدة بس
    if (!context.reduceMotion) _c.forward(from: 0);
    HapticFeedback.lightImpact();
    if (_liked) return;
    setState(() => _liked = true);
    Analytics.track('like', issue: widget.issue);
    (await SharedPreferences.getInstance()).setBool(_key, true);
  }

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    final still = context.reduceMotion;
    final label = _liked ? 'عجبك العدد' : 'عجبني';

    return Tap(
      onTap: _like,
      label: label,
      builder: (c, s) {
        final off = s.down ? const Offset(3, 3) : (s.hover ? const Offset(-2, -3) : Offset.zero);
        return ScaleTransition(
          scale: _press,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 250),
            curve: kSpring,
            transform: Matrix4.translationValues(off.dx, off.dy, 0),
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
            decoration: BoxDecoration(
              color: pal.coral,
              borderRadius: BorderRadius.circular(99),
              border: Border.all(color: pal.coral, width: 3),
              boxShadow: [BoxShadow(color: pal.y, offset: s.down ? const Offset(1, 1) : const Offset(3, 3))],
            ),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              CustomPaint(
                foregroundPainter: _BurstPainter(_c, [pal.y, pal.cr, pal.coral]),
                child: ScaleTransition(
                  scale: _heart,
                  child: Icon(_liked ? Icons.favorite : Icons.favorite_border, size: 20, color: kDeepGreen),
                ),
              ),
              const SizedBox(width: 8),
              // النص الجديد بيطلع من تحت، وعرض الزرار بيتغيّر بنعومة
              AnimatedSize(
                duration: still ? Duration.zero : const Duration(milliseconds: 300),
                curve: kEase,
                child: AnimatedSwitcher(
                  duration: still ? Duration.zero : const Duration(milliseconds: 300),
                  transitionBuilder: (child, a) => FadeTransition(
                    opacity: a,
                    child: SlideTransition(position: Tween(begin: const Offset(0, .6), end: Offset.zero).animate(a), child: child),
                  ),
                  child: Text(label, key: ValueKey(label), style: bodyStyle(kDeepGreen, 15.2, w: FontWeight.w700, height: 1.5)),
                ),
              ),
            ]),
          ),
        );
      },
    );
  }
}

/// حلقة بتتوسّع ونقط بتنفجر حوالين القلب (بتترسم برّه حدود الزرار)
class _BurstPainter extends CustomPainter {
  _BurstPainter(this.t, this.colors) : super(repaint: t);
  final Animation<double> t;
  final List<Color> colors;

  @override
  void paint(Canvas canvas, Size size) {
    final v = t.value;
    if (v <= .12 || v >= 1) return;
    final center = size.center(Offset.zero);

    final r = ((v - .12) / .4).clamp(0.0, 1.0);
    if (r < 1) {
      canvas.drawCircle(
        center,
        8 + 22 * Curves.easeOutCubic.transform(r),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4 * (1 - r)
          ..color = colors[0].withValues(alpha: 1 - r),
      );
    }

    final p = ((v - .2) / .8).clamp(0.0, 1.0);
    if (p <= 0) return;
    final move = Curves.easeOutCubic.transform(p);
    final fade = 1 - Curves.easeIn.transform(p);
    for (var i = 0; i < 12; i++) {
      final angle = i * pi / 6 - pi / 2;
      final far = i.isEven ? 38.0 : 28.0;
      canvas.drawCircle(
        center + Offset(cos(angle), sin(angle)) * (12 + far * move),
        (i.isEven ? 3.6 : 2.4) * (1 - p * .6),
        Paint()..color = colors[i % colors.length].withValues(alpha: fade),
      );
    }
  }

  @override
  bool shouldRepaint(_BurstPainter old) => old.colors != colors;
}
