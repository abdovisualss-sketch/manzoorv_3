// عناصر الفورم والكروت المشتركة بين صفحات الحساب والإعدادات والإشعارات
import 'package:material_ui/material_ui.dart';

import '../data/content.dart';
import '../theme.dart';
import 'common.dart';

final emailRe = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]{2,}$');

TextStyle fieldText(Pal pal, {bool onDark = false}) => bodyStyle(onDark ? const Color(0xFF12281F) : pal.fg, 16, w: FontWeight.w500, height: 1.5);

InputDecoration fieldDeco(Pal pal, {String? hint, bool onDark = false}) {
  final border = onDark ? pal.y : pal.line;
  OutlineInputBorder b([double w = 3]) => OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: border, width: w));
  return InputDecoration(
    isDense: true,
    filled: true,
    fillColor: onDark ? const Color(0xFFFFFAF0) : pal.card,
    hintText: hint,
    hintStyle: bodyStyle(onDark ? const Color(0xFF3D5247) : pal.muted, 15, height: 1.5),
    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
    border: b(),
    enabledBorder: b(),
    focusedBorder: b(4),
  );
}

/// كارت بعنوان (بنفس شكل الكروت في الموقع)
class NCard extends StatelessWidget {
  const NCard({super.key, required this.title, required this.child, this.icon, this.color, this.shadowColor});
  final String title;
  final Widget child;
  final IconData? icon;
  final Color? color, shadowColor;

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    return NBox(
      radius: 24,
      color: color,
      shadowColor: shadowColor ?? pal.y,
      padding: EdgeInsets.fromLTRB(context.vw <= 520 ? 18 : 28, 24, context.vw <= 520 ? 18 : 28, 26),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          if (icon != null) ...[
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(color: pal.accent, shape: BoxShape.circle),
              child: Icon(icon, size: 22, color: pal.onAccent),
            ),
            const SizedBox(width: 12),
          ],
          Expanded(child: Text(title, style: headStyle(pal.fg, 26, height: 1.45))),
        ]),
        const SizedBox(height: 14),
        child,
      ]),
    );
  }
}

/// صف بزرار تشغيل/إيقاف (switch)
class NSwitchRow extends StatelessWidget {
  const NSwitchRow({super.key, required this.title, required this.value, required this.onChanged, this.subtitle});
  final String title;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    return Tap(
      onTap: onChanged == null ? null : () => onChanged!(!value),
      label: title,
      selected: value,
      radius: 14,
      builder: (c, s) => Opacity(
        opacity: onChanged == null ? .45 : 1,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: bodyStyle(pal.fg, 17.6, w: FontWeight.w700, height: 1.5)),
                if (subtitle != null) Text(subtitle!, style: bodyStyle(pal.muted, 15, height: 1.6)),
              ]),
            ),
            const SizedBox(width: 14),
            AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              width: 54,
              height: 30,
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(color: value ? pal.accent : pal.bgAlt, borderRadius: BorderRadius.circular(99), border: Border.all(color: value ? pal.accent : pal.line, width: 2)),
              child: AnimatedAlign(
                duration: const Duration(milliseconds: 220),
                curve: kSpring,
                alignment: value ? AlignmentDirectional.centerEnd : AlignmentDirectional.centerStart,
                child: Container(width: 20, height: 20, decoration: BoxDecoration(color: value ? pal.onAccent : pal.line, shape: BoxShape.circle)),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

/// زرار اختيار (chip) للفلاتر والخيارات
class NChip extends StatelessWidget {
  const NChip({super.key, required this.label, required this.selected, required this.onTap, this.icon, this.onDark = false});
  final String label;
  final bool selected, onDark;
  final VoidCallback? onTap;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    final on = onDark ? pal.y : pal.accent;
    final onFg = onDark ? kDeepGreen : pal.onAccent;
    final off = onDark ? pal.cr : pal.fg;
    return Tap(
      onTap: onTap,
      label: label,
      selected: selected,
      builder: (c, s) => AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 5),
        decoration: BoxDecoration(color: selected ? on : (onDark ? const Color(0x00000000) : pal.card), borderRadius: BorderRadius.circular(99), border: Border.all(color: selected ? on : (onDark ? pal.cr : pal.line), width: 3)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (selected) ...[Icon(Icons.check, size: 18, color: onFg), const SizedBox(width: 6)] else if (icon != null) ...[Icon(icon, size: 18, color: off), const SizedBox(width: 6)],
          Text(label, style: bodyStyle(selected ? onFg : off, 16, w: FontWeight.w700, height: 1.7)),
        ]),
      ),
    );
  }
}

/// رسالة صغيرة تحت الفورم (خطأ أو نجاح)
class FormMsg extends StatelessWidget {
  const FormMsg(this.text, {super.key, this.ok = false, this.onDark = false});
  final String text;
  final bool ok, onDark;
  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    final c = ok ? (onDark ? pal.y : pal.link) : (onDark ? pal.coral : pal.link);
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(ok ? Icons.check_circle_outline : Icons.error_outline, size: 19, color: c),
        const SizedBox(width: 6),
        Expanded(child: Text(text, style: bodyStyle(c, 15.5, w: FontWeight.w700, height: 1.6))),
      ]),
    );
  }
}
