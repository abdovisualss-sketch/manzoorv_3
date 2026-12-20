// الألوان والخطوط (نفس متغيرات css/style.css): فاتح / داكن / تباين عالٍ
import 'package:material_ui/material_ui.dart';

const kEase = Cubic(.2, .7, .2, 1);
const kSpring = Cubic(.34, 1.56, .64, 1);

Color alpha(Color c, double o) => c.withAlpha((o * 255).round().clamp(0, 255));

/// أرقام عربية (٠١٢٣٤٥٦٧٨٩)
String arNum(num n) {
  const d = '٠١٢٣٤٥٦٧٨٩';
  return n.toString().split('').map((ch) {
    final i = int.tryParse(ch);
    return i == null ? ch : d[i];
  }).join();
}

class Pal {
  const Pal({
    required this.dark,
    required this.hc,
    required this.g,
    required this.g2,
    required this.y,
    required this.cr,
    required this.coral,
    required this.accent,
    required this.onAccent,
    required this.bg,
    required this.bgAlt,
    required this.fg,
    required this.muted,
    required this.card,
    required this.line,
    required this.link,
  });

  final bool dark, hc;
  final Color g, g2, y, cr, coral, accent, onAccent, bg, bgAlt, fg, muted, card, line, link;
  Color get shadow => coral;

  /// الوضع الفاتح العادي (من غير تباين عالٍ): الهيدر والهيرو زجاج شفاف بدل الأخضر الغامق
  bool get glass => !dark && !hc;

  factory Pal.of(bool dark, bool hc) {
    if (hc) {
      return dark
          ? const Pal(dark: true, hc: true, g: Color(0xFF000000), g2: Color(0xFF000000), y: Color(0xFFFFD400), cr: Color(0xFFFFFFFF), coral: Color(0xFFFFD400), accent: Color(0xFFFFD400), onAccent: Color(0xFF000000), bg: Color(0xFF000000), bgAlt: Color(0xFF000000), fg: Color(0xFFFFFFFF), muted: Color(0xFFFFFFFF), card: Color(0xFF000000), line: Color(0xFFFFFFFF), link: Color(0xFFFFD400))
          : const Pal(dark: false, hc: true, g: Color(0xFF000000), g2: Color(0xFF000000), y: Color(0xFFFFD400), cr: Color(0xFFFFFFFF), coral: Color(0xFFFFD400), accent: Color(0xFF000000), onAccent: Color(0xFFFFFFFF), bg: Color(0xFFFFFFFF), bgAlt: Color(0xFFFFFFFF), fg: Color(0xFF000000), muted: Color(0xFF000000), card: Color(0xFFFFFFFF), line: Color(0xFF000000), link: Color(0xFF000000));
    }
    return dark
        ? const Pal(dark: true, hc: false, g: Color(0xFF0E3B2C), g2: Color(0xFF165A42), y: Color(0xFFFFC93C), cr: Color(0xFFF6EFE0), coral: Color(0xFFFF6B4A), accent: Color(0xFFFF8A6B), onAccent: Color(0xFF0A2A1F), bg: Color(0xFF0A2A1F), bgAlt: Color(0xFF0E3B2C), fg: Color(0xFFF6EFE0), muted: Color(0xFFCFD9CF), card: Color(0xFF12402F), line: Color(0xFFF6EFE0), link: Color(0xFFFF8A6B))
        : const Pal(dark: false, hc: false, g: Color(0xFF0E3B2C), g2: Color(0xFF165A42), y: Color(0xFFFFC93C), cr: Color(0xFFF6EFE0), coral: Color(0xFFFF6B4A), accent: Color(0xFFB93A1A), onAccent: Color(0xFFFFFFFF), bg: Color(0xFFF6EFE0), bgAlt: Color(0xFFECE3CC), fg: Color(0xFF12281F), muted: Color(0xFF3D5247), card: Color(0xFFFFFAF0), line: Color(0xFF0E3B2C), link: Color(0xFFB93A1A));
  }
}

/// العناوين: Poppins للاتيني ثم بانوراما للعربي (زي --f-head)
TextStyle headStyle(Color c, double size, {double height = 1.45}) => TextStyle(
      fontFamily: 'Poppins',
      fontFamilyFallback: const ['Panorama', 'Thmanyah'],
      fontSize: size,
      fontWeight: FontWeight.w400,
      height: height,
      color: c,
    );

/// المحتوى: Poppins للاتيني ثم ثمانية للعربي (زي --f-body)
TextStyle bodyStyle(Color c, double size, {FontWeight w = FontWeight.w400, double height = 1.95}) => TextStyle(
      fontFamily: 'Poppins',
      fontFamilyFallback: const ['Thmanyah'],
      fontSize: size,
      fontWeight: w,
      height: height,
      color: c,
    );

/// «دلوقتي» / «من ٥ دقايق» / «امبارح» / تاريخ (للإشعارات)
String agoAr(DateTime t, [DateTime? now]) {
  final d = (now ?? DateTime.now()).difference(t);
  if (d.inMinutes < 1) return 'دلوقتي';
  if (d.inMinutes < 60) return 'من ${arNum(d.inMinutes)} دقيقة';
  if (d.inHours < 24) return 'من ${arNum(d.inHours)} ساعة';
  if (d.inDays == 1) return 'امبارح';
  if (d.inDays < 7) return 'من ${arNum(d.inDays)} أيام';
  return '${arNum(t.day)}/${arNum(t.month)}/${arNum(t.year)}';
}
